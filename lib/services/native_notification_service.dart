import 'dart:io';
import 'package:flutter/services.dart';
import '../models/download_task.dart';
import '../utils/formatters.dart';

class NativeNotificationService {
  static final NativeNotificationService instance =
      NativeNotificationService._internal();
  NativeNotificationService._internal();

  static const MethodChannel _channel = MethodChannel(
    'com.videovault.app/native',
  );

  /// Requests notification permission on Android 13+ (API 33+)
  Future<bool> requestNotificationPermission() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Updates or starts the ongoing foreground notification with progress bar
  Future<void> showDownloadProgress(DownloadTask task) async {
    if (!Platform.isAndroid) return;
    try {
      final progressPercent = (task.progress * 100).clamp(0, 100).toInt();
      final speedText = task.speedBytesPerSec > 0
          ? '${Formatters.formatBytes(task.speedBytesPerSec.toInt())}/s'
          : '';

      await _channel.invokeMethod('updateDownloadProgress', {
        'taskId': task.id,
        'title': task.fileName,
        'progress': progressPercent,
        'speed': speedText,
        'downloadedBytes': task.downloadedBytes,
        'totalBytes': task.totalBytes,
      });
    } catch (_) {}
  }

  /// Shows download completed notification in the top status bar
  Future<void> showDownloadComplete(DownloadTask task) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('completeDownloadNotification', {
        'taskId': task.id,
        'title': task.fileName,
      });
    } catch (_) {}
  }

  /// Shows download failed notification
  Future<void> showDownloadFailed(DownloadTask task) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('failDownloadNotification', {
        'taskId': task.id,
        'title': task.fileName,
        'errorMessage': task.errorMessage ?? 'Download failed',
      });
    } catch (_) {}
  }

  /// Cancels notification for the given task
  Future<void> cancelDownloadNotification(String taskId) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('cancelDownloadNotification', {
        'taskId': taskId,
      });
    } catch (_) {}
  }
}
