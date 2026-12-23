class VideoItem {
  final String id;
  final String originalUrl;
  final String title;
  final String fileName;
  final String localPath;
  final String? publicUri;
  final String mimeType;
  final int fileSize;
  final int? durationMs;
  final String? thumbnailPath;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String downloadStatus; // 'completed', 'failed', 'cancelled'
  final String? errorMessage;

  const VideoItem({
    required this.id,
    required this.originalUrl,
    required this.title,
    required this.fileName,
    required this.localPath,
    this.publicUri,
    required this.mimeType,
    required this.fileSize,
    this.durationMs,
    this.thumbnailPath,
    required this.createdAt,
    required this.updatedAt,
    this.downloadStatus = 'completed',
    this.errorMessage,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'originalUrl': originalUrl,
      'title': title,
      'fileName': fileName,
      'localPath': localPath,
      'publicUri': publicUri,
      'mimeType': mimeType,
      'fileSize': fileSize,
      'durationMs': durationMs,
      'thumbnailPath': thumbnailPath,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'downloadStatus': downloadStatus,
      'errorMessage': errorMessage,
    };
  }

  factory VideoItem.fromMap(Map<String, dynamic> map) {
    return VideoItem(
      id: map['id'] as String,
      originalUrl: map['originalUrl'] as String? ?? '',
      title: map['title'] as String? ?? '',
      fileName: map['fileName'] as String? ?? '',
      localPath: map['localPath'] as String? ?? '',
      publicUri: map['publicUri'] as String?,
      mimeType: map['mimeType'] as String? ?? 'video/mp4',
      fileSize: (map['fileSize'] as num?)?.toInt() ?? 0,
      durationMs: (map['durationMs'] as num?)?.toInt(),
      thumbnailPath: map['thumbnailPath'] as String?,
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      downloadStatus: map['downloadStatus'] as String? ?? 'completed',
      errorMessage: map['errorMessage'] as String?,
    );
  }

  VideoItem copyWith({
    String? id,
    String? originalUrl,
    String? title,
    String? fileName,
    String? localPath,
    String? publicUri,
    String? mimeType,
    int? fileSize,
    int? durationMs,
    String? thumbnailPath,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? downloadStatus,
    String? errorMessage,
  }) {
    return VideoItem(
      id: id ?? this.id,
      originalUrl: originalUrl ?? this.originalUrl,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      localPath: localPath ?? this.localPath,
      publicUri: publicUri ?? this.publicUri,
      mimeType: mimeType ?? this.mimeType,
      fileSize: fileSize ?? this.fileSize,
      durationMs: durationMs ?? this.durationMs,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      downloadStatus: downloadStatus ?? this.downloadStatus,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
