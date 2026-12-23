import 'package:flutter_test/flutter_test.dart';
import 'package:video_vault/models/download_task.dart';
import 'package:video_vault/models/video_item.dart';

void main() {
  group('VideoItem Model', () {
    test('serialization and deserialization matches', () {
      final now = DateTime.now();
      final item = VideoItem(
        id: 'test-uuid-1',
        originalUrl: 'https://example.com/test.mp4',
        title: 'Test Video',
        fileName: 'test.mp4',
        localPath: '/storage/videos/test.mp4',
        publicUri: 'content://downloads/1',
        mimeType: 'video/mp4',
        fileSize: 10485760,
        createdAt: now,
        updatedAt: now,
        downloadStatus: 'completed',
      );

      final map = item.toMap();
      final reconstructed = VideoItem.fromMap(map);

      expect(reconstructed.id, item.id);
      expect(reconstructed.title, item.title);
      expect(reconstructed.fileName, item.fileName);
      expect(reconstructed.localPath, item.localPath);
      expect(reconstructed.publicUri, item.publicUri);
      expect(reconstructed.fileSize, item.fileSize);
      expect(reconstructed.mimeType, item.mimeType);
      expect(reconstructed.downloadStatus, item.downloadStatus);
    });

    test('copyWith updates properties properly', () {
      final now = DateTime.now();
      final item = VideoItem(
        id: 'test-uuid-2',
        originalUrl: 'https://example.com/test.mp4',
        title: 'Old Title',
        fileName: 'test.mp4',
        localPath: '/storage/videos/test.mp4',
        mimeType: 'video/mp4',
        fileSize: 5000,
        createdAt: now,
        updatedAt: now,
      );

      final updated = item.copyWith(title: 'New Title');
      expect(updated.title, 'New Title');
      expect(updated.id, item.id);
      expect(updated.fileSize, item.fileSize);
    });
  });

  group('DownloadTask Model', () {
    test('computes progress percentage properly', () {
      final task = DownloadTask(
        id: 'task-1',
        url: 'https://example.com/sample.mp4',
        fileName: 'sample.mp4',
        status: DownloadStatus.downloading,
        downloadedBytes: 500,
        totalBytes: 1000,
        startedAt: DateTime.now(),
      );

      expect(task.progress, 0.5);
      expect(task.isIndeterminate, isFalse);
      expect(task.isTerminal, isFalse);
      expect(task.canCancel, isTrue);
    });

    test('handles unknown total size properly', () {
      final task = DownloadTask(
        id: 'task-2',
        url: 'https://example.com/stream.mp4',
        fileName: 'stream.mp4',
        status: DownloadStatus.downloading,
        downloadedBytes: 500,
        totalBytes: -1,
        startedAt: DateTime.now(),
      );

      expect(task.progress, 0.0);
      expect(task.isIndeterminate, isTrue);
    });

    test('terminal and retry states are evaluated correctly', () {
      final failedTask = DownloadTask(
        id: 'task-3',
        url: 'https://example.com/sample.mp4',
        fileName: 'sample.mp4',
        status: DownloadStatus.failed,
        startedAt: DateTime.now(),
      );

      expect(failedTask.isTerminal, isTrue);
      expect(failedTask.canRetry, isTrue);
      expect(failedTask.canCancel, isFalse);
    });
  });
}
