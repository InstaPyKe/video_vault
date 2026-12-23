import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/download_task.dart';
import '../models/video_item.dart';
import '../utils/validators.dart';
import 'database_service.dart';
import 'native_notification_service.dart';
import 'storage_service.dart';

class DownloadService {
  static final DownloadService instance = DownloadService._internal();
  DownloadService._internal() {
    _initDio();
  }

  late final Dio _dio;
  final Map<String, DownloadTask> _tasks = {};
  final _uuid = const Uuid();

  // Stream controller to broadcast task updates
  final _taskUpdatesController = StreamController<DownloadTask>.broadcast();
  Stream<DownloadTask> get onTaskUpdated => _taskUpdatesController.stream;

  List<DownloadTask> get tasks => _tasks.values.toList();
  DownloadTask? getTask(String id) => _tasks[id];

  void _initDio() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 45),
        sendTimeout: const Duration(seconds: 20),
        followRedirects: true,
        maxRedirects: 5,
        headers: {
          'User-Agent': 'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36 VideoVault/1.0',
          'Accept': '*/*',
        },
      ),
    );
    (_dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
      final client = HttpClient();
      client.badCertificateCallback = (cert, host, port) => true;
      return client;
    };
  }

  /// Starts a new video download task.
  Future<DownloadTask> startDownload(
    String url, {
    String? customTitle,
    int? knownTotalBytes,
  }) async {
    final cleanUrl = UrlValidator.extractVideoUrl(url);

    // 1. Validation
    final validation = UrlValidator.validateVideoUrl(cleanUrl);
    if (!validation.isValid) {
      throw ArgumentError(validation.errorMessage ?? 'Invalid video URL');
    }

    // 2. Prevent duplicate active downloads for the same URL
    final existingActive = _tasks.values.firstWhere(
      (t) => t.url == cleanUrl && !t.isTerminal,
      orElse: () => DownloadTask(
        id: '',
        url: '',
        fileName: '',
        startedAt: DateTime.now(),
      ),
    );
    if (existingActive.id.isNotEmpty) {
      throw StateError('This video is already currently being downloaded.');
    }

    final taskId = _uuid.v4();
    final fileName = customTitle != null && customTitle.trim().isNotEmpty
        ? UrlValidator.sanitizeFileName(customTitle)
        : (validation.suggestedFileName ??
              'video_${DateTime.now().millisecondsSinceEpoch}.mp4');

    final cancelToken = CancelToken();
    final task = DownloadTask(
      id: taskId,
      url: cleanUrl,
      fileName: fileName,
      status: DownloadStatus.validating,
      totalBytes: knownTotalBytes != null && knownTotalBytes > 0
          ? knownTotalBytes
          : -1,
      startedAt: DateTime.now(),
      cancelToken: cancelToken,
    );

    _tasks[taskId] = task;
    _notify(task);

    // Prompt for notification permission on Android 13+ if needed
    NativeNotificationService.instance.requestNotificationPermission();

    // Asynchronously execute download pipeline
    _executeDownloadPipeline(task);

    return task;
  }

  Future<void> _executeDownloadPipeline(DownloadTask task) async {
    final tempDir = await StorageService.instance.getTempDirectory();
    final tempFile = File(p.join(tempDir.path, '${task.id}.tmp'));
    task.tempFilePath = tempFile.path;

    try {
      // Step A: Fast pre-flight check only if totalBytes is unknown
      int totalBytes = task.totalBytes;
      String mimeType = 'video/mp4';

      if (totalBytes <= 0) {
        try {
          final headResponse = await _dio.head(
            task.url,
            cancelToken: task.cancelToken,
            options: Options(
              sendTimeout: const Duration(milliseconds: 1500),
              receiveTimeout: const Duration(milliseconds: 2000),
              validateStatus: (status) => status != null && status < 400,
            ),
          );

          final contentType =
              headResponse.headers
                  .value(Headers.contentTypeHeader)
                  ?.toLowerCase() ??
              '';
          if (contentType.contains('text/html') ||
              contentType.contains('application/json') ||
              contentType.contains('text/plain')) {
            throw Exception(
              'The URL returned a web page instead of a video file. Please ensure this is a direct video link.',
            );
          }

          if (contentType.isNotEmpty && contentType.startsWith('video/')) {
            mimeType = contentType.split(';').first.trim();
          }

          final contentLengthStr = headResponse.headers.value(
            Headers.contentLengthHeader,
          );
          if (contentLengthStr != null) {
            totalBytes = int.tryParse(contentLengthStr) ?? totalBytes;
          }
        } catch (e) {
          if (task.cancelToken?.isCancelled ?? false) return;
          // If HEAD is rejected or slow on CDNs, move immediately to streaming download
        }
      }

      // Check device free storage
      if (totalBytes > 0) {
        final availableStorage = await StorageService.instance
            .getAvailableStorage();
        if (availableStorage < totalBytes + (50 * 1024 * 1024)) {
          throw Exception(
            'Insufficient storage space on device. Required: ${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
          );
        }
      }

      task.totalBytes = totalBytes;
      task.mimeType = mimeType;
      task.status = DownloadStatus.downloading;
      _notify(task);
      NativeNotificationService.instance.showDownloadProgress(task);

      // Step B: Stream download to temporary file
      int lastTimestamp = DateTime.now().millisecondsSinceEpoch;
      int lastNotificationTime = DateTime.now().millisecondsSinceEpoch;
      int lastDownloaded = 0;

      await _dio.download(
        task.url,
        task.tempFilePath,
        cancelToken: task.cancelToken,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          if (task.cancelToken?.isCancelled ?? false) return;

          task.downloadedBytes = received;
          if (total > 0) {
            task.totalBytes = total;
          }

          // Calculate speed
          final now = DateTime.now().millisecondsSinceEpoch;
          final timeDelta = (now - lastTimestamp) / 1000.0;
          if (timeDelta >= 0.5) {
            final byteDelta = received - lastDownloaded;
            task.speedBytesPerSec = byteDelta / timeDelta;
            lastTimestamp = now;
            lastDownloaded = received;
          }

          _notify(task);

          // Update top system notification bar every ~500ms
          if (now - lastNotificationTime >= 500) {
            lastNotificationTime = now;
            NativeNotificationService.instance.showDownloadProgress(task);
          }
        },
      );

      // Verify temp file existence and size
      if (!await tempFile.exists()) {
        throw Exception('Downloaded file could not be saved to disk.');
      }

      final downloadedSize = await tempFile.length();
      if (downloadedSize == 0) {
        throw Exception('Downloaded video file is empty (0 bytes).');
      }

      // Verify content is not an HTML error page or JSON payload
      final sampleLength = downloadedSize > 128 ? 128 : downloadedSize;
      final headerBytes = await tempFile.openRead(0, sampleLength).first;
      final sampleText = String.fromCharCodes(headerBytes).toLowerCase();
      if (sampleText.contains('<!doctype') ||
          sampleText.contains('<html') ||
          sampleText.contains('<head') ||
          sampleText.contains('<body') ||
          (sampleText.trim().startsWith('{') && sampleText.contains('"error"'))) {
        throw Exception(
          'Server returned an HTML/JSON error document instead of binary video content.',
        );
      }

      // Step C: Atomic move to app's dedicated videos directory
      final videoDir = await StorageService.instance.getAppVideoDirectory();
      final destinationName = _resolveUniqueFileName(
        videoDir.path,
        task.fileName,
      );
      final finalLocalPath = p.join(videoDir.path, destinationName);

      await tempFile.copy(finalLocalPath);
      await tempFile.delete().catchError((_) => tempFile);

      task.finalPath = finalLocalPath;
      task.fileName = destinationName;
      task.downloadedBytes = downloadedSize;
      task.totalBytes = downloadedSize;

      // Step D: Native Android public Downloads save
      final publicUri = await StorageService.instance.saveToPublicDownloads(
        filePath: finalLocalPath,
        fileName: destinationName,
        mimeType: mimeType,
      );
      task.publicUri = publicUri;

      // Step E: Persist to SQLite library
      final videoItem = VideoItem(
        id: task.id,
        originalUrl: task.url,
        title: p.basenameWithoutExtension(destinationName),
        fileName: destinationName,
        localPath: finalLocalPath,
        publicUri: publicUri,
        mimeType: mimeType,
        fileSize: downloadedSize,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        downloadStatus: 'completed',
      );

      await DatabaseService.instance.insertVideo(videoItem);

      task.status = DownloadStatus.completed;
      task.completedAt = DateTime.now();
      _notify(task);
      NativeNotificationService.instance.showDownloadComplete(task);
    } catch (e) {
      if (task.cancelToken?.isCancelled ?? false) {
        task.status = DownloadStatus.cancelled;
        task.errorMessage = 'Download cancelled by user.';
        NativeNotificationService.instance.cancelDownloadNotification(task.id);
      } else {
        task.status = DownloadStatus.failed;
        task.errorMessage = _sanitizeErrorMessage(e);
        NativeNotificationService.instance.showDownloadFailed(task);
      }

      // Clean up temp file on failure/cancellation
      try {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}

      task.completedAt = DateTime.now();
      _notify(task);
    }
  }

  /// Cancels an active download task.
  Future<void> cancelDownload(String taskId) async {
    final task = _tasks[taskId];
    if (task == null || !task.canCancel) return;

    task.cancelToken?.cancel('User cancelled download');
    task.status = DownloadStatus.cancelled;
    task.completedAt = DateTime.now();
    NativeNotificationService.instance.cancelDownloadNotification(taskId);

    if (task.tempFilePath != null) {
      final tempFile = File(task.tempFilePath!);
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }

    _notify(task);
  }

  /// Retries a failed or cancelled download task.
  Future<void> retryDownload(String taskId) async {
    final task = _tasks[taskId];
    if (task == null || !task.canRetry) return;

    task.status = DownloadStatus.pending;
    task.downloadedBytes = 0;
    task.errorMessage = null;
    task.cancelToken = CancelToken();
    task.completedAt = null;

    _notify(task);
    _executeDownloadPipeline(task);
  }

  /// Removes a task from the in-memory download list.
  void removeTask(String taskId) {
    final task = _tasks[taskId];
    if (task != null && task.canCancel) {
      cancelDownload(taskId);
    }
    NativeNotificationService.instance.cancelDownloadNotification(taskId);
    _tasks.remove(taskId);
  }

  String _resolveUniqueFileName(String dirPath, String originalName) {
    var name = originalName;
    final extension = p.extension(name);
    final base = p.basenameWithoutExtension(name);

    int counter = 1;
    while (File(p.join(dirPath, name)).existsSync()) {
      name = '${base}_$counter$extension';
      counter++;
    }
    return name;
  }

  String _sanitizeErrorMessage(dynamic error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          return 'Connection timed out. The server took too long to respond.';
        case DioExceptionType.sendTimeout:
          return 'Network request timed out while sending data.';
        case DioExceptionType.receiveTimeout:
          return 'Download timed out. Connection was too slow or interrupted.';
        case DioExceptionType.badResponse:
          final code = error.response?.statusCode;
          if (code == 403) {
            return 'Access denied (403 Forbidden). Direct link expired or forbidden.';
          }
          if (code == 404) {
            return 'Video not found (404). The file may have been moved or removed.';
          }
          if (code == 500 || code == 502 || code == 503) {
            return 'Server error ($code). The video host is experiencing issues.';
          }
          return 'Server returned error HTTP $code.';
        case DioExceptionType.cancel:
          return 'Download was cancelled.';
        case DioExceptionType.connectionError:
          return 'Network connection error. Please check your internet connection.';
        default:
          return 'Network error occurred during download.';
      }
    }
    return error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
  }

  void _notify(DownloadTask task) {
    if (!_taskUpdatesController.isClosed) {
      _taskUpdatesController.add(task);
    }
  }

  void dispose() {
    _taskUpdatesController.close();
  }
}
