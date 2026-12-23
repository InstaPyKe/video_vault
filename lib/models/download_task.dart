import 'package:dio/dio.dart';

enum DownloadStatus {
  pending,
  validating,
  downloading,
  completed,
  failed,
  cancelled,
}

class DownloadTask {
  final String id;
  final String url;
  String fileName;
  DownloadStatus status;
  int downloadedBytes;
  int totalBytes; // -1 if unknown length
  double speedBytesPerSec;
  String? tempFilePath;
  String? finalPath;
  String? publicUri;
  String? mimeType;
  String? errorMessage;
  final DateTime startedAt;
  DateTime? completedAt;
  CancelToken? cancelToken;

  DownloadTask({
    required this.id,
    required this.url,
    required this.fileName,
    this.status = DownloadStatus.pending,
    this.downloadedBytes = 0,
    this.totalBytes = -1,
    this.speedBytesPerSec = 0,
    this.tempFilePath,
    this.finalPath,
    this.publicUri,
    this.mimeType,
    this.errorMessage,
    required this.startedAt,
    this.completedAt,
    this.cancelToken,
  });

  double get progress {
    if (totalBytes <= 0) return 0.0;
    final ratio = downloadedBytes / totalBytes;
    return ratio.clamp(0.0, 1.0);
  }

  bool get isIndeterminate =>
      totalBytes <= 0 && status == DownloadStatus.downloading;

  bool get isTerminal =>
      status == DownloadStatus.completed ||
      status == DownloadStatus.failed ||
      status == DownloadStatus.cancelled;

  bool get canCancel =>
      status == DownloadStatus.pending ||
      status == DownloadStatus.validating ||
      status == DownloadStatus.downloading;

  bool get canRetry =>
      status == DownloadStatus.failed || status == DownloadStatus.cancelled;

  Duration? get estimatedRemainingTime {
    if (totalBytes <= 0 || speedBytesPerSec <= 0) return null;
    final remainingBytes = totalBytes - downloadedBytes;
    if (remainingBytes <= 0) return Duration.zero;
    final seconds = (remainingBytes / speedBytesPerSec).round();
    return Duration(seconds: seconds);
  }

  DownloadTask copyWith({
    String? id,
    String? url,
    String? fileName,
    DownloadStatus? status,
    int? downloadedBytes,
    int? totalBytes,
    double? speedBytesPerSec,
    String? tempFilePath,
    String? finalPath,
    String? publicUri,
    String? mimeType,
    String? errorMessage,
    DateTime? startedAt,
    DateTime? completedAt,
    CancelToken? cancelToken,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      url: url ?? this.url,
      fileName: fileName ?? this.fileName,
      status: status ?? this.status,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      tempFilePath: tempFilePath ?? this.tempFilePath,
      finalPath: finalPath ?? this.finalPath,
      publicUri: publicUri ?? this.publicUri,
      mimeType: mimeType ?? this.mimeType,
      errorMessage: errorMessage ?? this.errorMessage,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      cancelToken: cancelToken ?? this.cancelToken,
    );
  }
}
