import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';

import '../models/video_item.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';

enum SortOption {
  newest('Newest First', 'createdAt', false),
  oldest('Oldest First', 'createdAt', true),
  nameAz('Name (A-Z)', 'title', true),
  nameZa('Name (Z-A)', 'title', false),
  largest('Size (Largest)', 'fileSize', false),
  smallest('Size (Smallest)', 'fileSize', true);

  final String label;
  final String column;
  final bool ascending;
  const SortOption(this.label, this.column, this.ascending);
}

class LibraryProvider with ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final StorageService _storage = StorageService.instance;

  List<VideoItem> _videos = [];
  bool _isLoading = false;
  String _searchQuery = '';
  SortOption _sortOption = SortOption.newest;
  bool _isGridView = false;

  List<VideoItem> get videos => _videos;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  SortOption get sortOption => _sortOption;
  bool get isGridView => _isGridView;

  List<VideoItem> get filteredVideos {
    if (_searchQuery.trim().isEmpty) return _videos;
    final query = _searchQuery.trim().toLowerCase();
    return _videos.where((v) {
      return v.title.toLowerCase().contains(query) ||
          v.fileName.toLowerCase().contains(query);
    }).toList();
  }

  LibraryProvider() {
    loadVideos();
  }

  void toggleViewMode() {
    _isGridView = !_isGridView;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSortOption(SortOption option) {
    _sortOption = option;
    loadVideos();
  }

  Future<void> loadVideos() async {
    _isLoading = true;
    notifyListeners();

    try {
      final fetched = await _db.getAllVideos(
        sortBy: _sortOption.column,
        ascending: _sortOption.ascending,
      );

      // Verify file existence on disk concurrently in parallel
      final checkResults = await Future.wait(
        fetched.map((item) async {
          final file = File(item.localPath);
          final exists = await file.exists();
          return MapEntry(item, exists);
        }),
      );

      final verified = <VideoItem>[];
      for (final entry in checkResults) {
        if (entry.value) {
          verified.add(entry.key);
        } else {
          // Asynchronously purge stale entry from database
          _db.deleteVideo(entry.key.id);
        }
      }

      _videos = verified;
    } catch (_) {
      _videos = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> renameVideo(VideoItem item, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return false;

    try {
      await _db.renameVideo(item.id, trimmed);
      final index = _videos.indexWhere((v) => v.id == item.id);
      if (index != -1) {
        _videos[index] = item.copyWith(
          title: trimmed,
          updatedAt: DateTime.now(),
        );
        notifyListeners();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteVideo(VideoItem item) async {
    try {
      // 1. Delete file from local storage
      await _storage.deleteLocalFile(item.localPath);

      // 2. Delete from database
      await _db.deleteVideo(item.id);

      _videos.removeWhere((v) => v.id == item.id);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> shareVideo(VideoItem item) async {
    try {
      final file = File(item.localPath);
      if (await file.exists()) {
        await Share.shareXFiles([
          XFile(item.localPath, mimeType: item.mimeType, name: item.fileName),
        ], text: item.title);
      }
    } catch (_) {}
  }

  Future<String?> exportToPublicDownloads(VideoItem item) async {
    return await _storage.saveToPublicDownloads(
      filePath: item.localPath,
      fileName: item.fileName,
      mimeType: item.mimeType,
    );
  }
}
