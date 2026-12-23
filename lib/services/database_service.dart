import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/video_item.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  DatabaseService._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'videovault.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE videos (
            id TEXT PRIMARY KEY,
            originalUrl TEXT NOT NULL,
            title TEXT NOT NULL,
            fileName TEXT NOT NULL,
            localPath TEXT NOT NULL,
            publicUri TEXT,
            mimeType TEXT NOT NULL,
            fileSize INTEGER NOT NULL,
            durationMs INTEGER,
            thumbnailPath TEXT,
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL,
            downloadStatus TEXT NOT NULL,
            errorMessage TEXT
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_videos_created_at ON videos(createdAt DESC)',
        );
        await db.execute(
          'CREATE INDEX idx_videos_title ON videos(title COLLATE NOCASE)',
        );
      },
    );
  }

  Future<int> insertVideo(VideoItem item) async {
    final db = await database;
    return await db.insert(
      'videos',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<VideoItem>> getAllVideos({
    String? search,
    String sortBy = 'createdAt', // 'createdAt', 'title', 'fileSize'
    bool ascending = false,
  }) async {
    final db = await database;

    String? whereClause;
    List<dynamic>? whereArgs;

    if (search != null && search.trim().isNotEmpty) {
      whereClause = 'title LIKE ? OR fileName LIKE ?';
      final query = '%${search.trim()}%';
      whereArgs = [query, query];
    }

    // Sanitize sort column
    final validColumns = {'createdAt', 'title', 'fileSize'};
    final column = validColumns.contains(sortBy) ? sortBy : 'createdAt';
    final order = ascending ? 'ASC' : 'DESC';
    final orderBy = '$column $order';

    final result = await db.query(
      'videos',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );

    return result.map((m) => VideoItem.fromMap(m)).toList();
  }

  Future<VideoItem?> getVideoById(String id) async {
    final db = await database;
    final maps = await db.query(
      'videos',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return VideoItem.fromMap(maps.first);
    }
    return null;
  }

  Future<int> updateVideo(VideoItem item) async {
    final db = await database;
    return await db.update(
      'videos',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> renameVideo(String id, String newTitle) async {
    final db = await database;
    return await db.update(
      'videos',
      {'title': newTitle, 'updatedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteVideo(String id) async {
    final db = await database;
    return await db.delete('videos', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> clearAll() async {
    final db = await database;
    return await db.delete('videos');
  }
}
