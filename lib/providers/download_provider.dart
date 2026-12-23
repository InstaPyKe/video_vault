import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/download_task.dart';
import '../services/download_service.dart';

class DownloadProvider with ChangeNotifier {
  final DownloadService _service = DownloadService.instance;
  StreamSubscription<DownloadTask>? _subscription;

  final List<DownloadTask> _tasks = [];
  List<DownloadTask> get tasks => List.unmodifiable(_tasks);

  List<DownloadTask> get activeTasks =>
      _tasks.where((t) => !t.isTerminal).toList();

  List<DownloadTask> get completedTasks =>
      _tasks.where((t) => t.status == DownloadStatus.completed).toList();

  List<DownloadTask> get failedTasks => _tasks
      .where(
        (t) =>
            t.status == DownloadStatus.failed ||
            t.status == DownloadStatus.cancelled,
      )
      .toList();

  DownloadTask? get mostRecentActiveTask =>
      activeTasks.isNotEmpty ? activeTasks.first : null;

  DownloadProvider() {
    _initListener();
  }

  void _initListener() {
    _subscription = _service.onTaskUpdated.listen((updatedTask) {
      final index = _tasks.indexWhere((t) => t.id == updatedTask.id);
      if (index != -1) {
        _tasks[index] = updatedTask;
      } else {
        _tasks.insert(0, updatedTask);
      }
      notifyListeners();
    });
  }

  Future<DownloadTask> startDownload(
    String url, {
    String? customTitle,
    int? knownTotalBytes,
  }) async {
    final task = await _service.startDownload(
      url,
      customTitle: customTitle,
      knownTotalBytes: knownTotalBytes,
    );
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index == -1) {
      _tasks.insert(0, task);
      notifyListeners();
    }
    return task;
  }

  Future<void> cancelDownload(String taskId) async {
    await _service.cancelDownload(taskId);
  }

  Future<void> retryDownload(String taskId) async {
    await _service.retryDownload(taskId);
  }

  void removeTask(String taskId) {
    _service.removeTask(taskId);
    _tasks.removeWhere((t) => t.id == taskId);
    notifyListeners();
  }

  void clearFinishedTasks() {
    final toRemove = _tasks
        .where((t) => t.isTerminal)
        .map((t) => t.id)
        .toList();
    for (final id in toRemove) {
      _service.removeTask(id);
    }
    _tasks.removeWhere((t) => t.isTerminal);
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
