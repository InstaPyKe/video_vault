import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class StorageService {
  static final StorageService instance = StorageService._internal();
  StorageService._internal();

  static const MethodChannel _channel = MethodChannel(
    'com.videovault.app/native',
  );

  /// Directory where finalized video files are stored within the app scope.
  Future<Directory> getAppVideoDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final videoDir = Directory(p.join(appDir.path, 'videos'));
    if (!await videoDir.exists()) {
      await videoDir.create(recursive: true);
    }
    return videoDir;
  }

  /// Directory where temporary files (.tmp) are written during active download.
  Future<Directory> getTempDirectory() async {
    final cacheDir = await getTemporaryDirectory();
    final tempDir = Directory(p.join(cacheDir.path, 'vault_downloads'));
    if (!await tempDir.exists()) {
      await tempDir.create(recursive: true);
    }
    return tempDir;
  }

  /// Exports/saves a downloaded video to the user's public Downloads folder on Android.
  /// Returns the public content URI or filesystem path.
  Future<String?> saveToPublicDownloads({
    required String filePath,
    required String fileName,
    String mimeType = 'video/mp4',
  }) async {
    try {
      if (Platform.isAndroid) {
        final result = await _channel.invokeMethod<String>(
          'saveToPublicDownloads',
          {'filePath': filePath, 'fileName': fileName, 'mimeType': mimeType},
        );
        return result;
      }
    } catch (e) {
      // Platform channel error or non-Android environment: fallback to local path
    }
    return null;
  }

  /// Queries available free disk space on the device in bytes.
  Future<int> getAvailableStorage() async {
    try {
      if (Platform.isAndroid) {
        final freeBytes = await _channel.invokeMethod<int>(
          'getAvailableStorage',
        );
        if (freeBytes != null && freeBytes > 0) {
          return freeBytes;
        }
      }
    } catch (_) {}

    // Fallback estimate (e.g. 10 GB) if unable to query
    return 10 * 1024 * 1024 * 1024;
  }

  /// Calculates total size of downloaded videos in VideoVault.
  Future<int> getVaultStorageUsed() async {
    try {
      final videoDir = await getAppVideoDirectory();
      int total = 0;
      if (await videoDir.exists()) {
        final files = videoDir.listSync(recursive: false);
        for (final file in files) {
          if (file is File) {
            total += file.lengthSync();
          }
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Calculates total size of temporary cache files.
  Future<int> getTempStorageUsed() async {
    try {
      final tempDir = await getTempDirectory();
      int total = 0;
      if (await tempDir.exists()) {
        final files = tempDir.listSync(recursive: true);
        for (final file in files) {
          if (file is File) {
            total += file.lengthSync();
          }
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  /// Cleans up any orphaned .tmp files from previous downloads or failures.
  Future<int> clearTempFiles() async {
    int bytesFreed = 0;
    try {
      final tempDir = await getTempDirectory();
      if (await tempDir.exists()) {
        final files = tempDir.listSync(recursive: true);
        for (final file in files) {
          if (file is File) {
            try {
              bytesFreed += await file.length();
              await file.delete();
            } catch (_) {}
          }
        }
      }
    } catch (_) {}
    return bytesFreed;
  }

  /// Safely deletes a video file from local storage.
  Future<bool> deleteLocalFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
    } catch (_) {}
    return false;
  }
}
