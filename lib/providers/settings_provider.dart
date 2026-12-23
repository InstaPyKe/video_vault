import 'package:flutter/foundation.dart';

import '../services/storage_service.dart';

class SettingsProvider with ChangeNotifier {
  final StorageService _storage = StorageService.instance;

  int _freeStorageBytes = 0;
  int _vaultStorageBytes = 0;
  int _tempStorageBytes = 0;
  bool _isLoading = false;

  int get freeStorageBytes => _freeStorageBytes;
  int get vaultStorageBytes => _vaultStorageBytes;
  int get tempStorageBytes => _tempStorageBytes;
  bool get isLoading => _isLoading;

  SettingsProvider() {
    refreshStats();
  }

  Future<void> refreshStats() async {
    _isLoading = true;
    notifyListeners();

    try {
      final results = await Future.wait([
        _storage.getAvailableStorage(),
        _storage.getVaultStorageUsed(),
        _storage.getTempStorageUsed(),
      ]);
      _freeStorageBytes = results[0];
      _vaultStorageBytes = results[1];
      _tempStorageBytes = results[2];
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<int> clearTempFiles() async {
    final freed = await _storage.clearTempFiles();
    await refreshStats();
    return freed;
  }
}
