enum ResolutionStatus {
  directVideoFound,
  officialExportAvailable,
  manualActionRequired,
  unsupportedOrUnavailable,
  networkError,
  accessRestricted,
}

enum DetectedPlatform {
  scoopz,
  newsBreak,
  directVideo,
  tikTok,
  instagram,
  facebook,
  unknown,
}

class ResolutionResult {
  final ResolutionStatus status;
  final DetectedPlatform platform;
  final String originalUrl;
  final String? canonicalUrl;
  final String? directDownloadUrl;
  final String? title;
  final String? author;
  final String? coverUrl;
  final int durationSeconds;
  final int sizeBytes;
  final String? suggestedFileName;
  final String? message;
  final String? instructions;
  final String? manualActionUrl;
  final Map<String, dynamic>? metadata;

  const ResolutionResult({
    required this.status,
    required this.platform,
    required this.originalUrl,
    this.canonicalUrl,
    this.directDownloadUrl,
    this.title,
    this.author,
    this.coverUrl,
    this.durationSeconds = 0,
    this.sizeBytes = 0,
    this.suggestedFileName,
    this.message,
    this.instructions,
    this.manualActionUrl,
    this.metadata,
  });

  bool get isDownloadable =>
      status == ResolutionStatus.directVideoFound &&
      directDownloadUrl != null &&
      directDownloadUrl!.isNotEmpty;

  bool get requiresManualAction =>
      status == ResolutionStatus.manualActionRequired ||
      status == ResolutionStatus.officialExportAvailable;

  bool get isError =>
      status == ResolutionStatus.networkError ||
      status == ResolutionStatus.accessRestricted ||
      status == ResolutionStatus.unsupportedOrUnavailable;

  String get platformDisplayName {
    switch (platform) {
      case DetectedPlatform.scoopz:
        return 'Scoopz';
      case DetectedPlatform.newsBreak:
        return 'NewsBreak';
      case DetectedPlatform.directVideo:
        return 'Direct Video';
      case DetectedPlatform.tikTok:
        return 'TikTok';
      case DetectedPlatform.instagram:
        return 'Instagram';
      case DetectedPlatform.facebook:
        return 'Facebook';
      case DetectedPlatform.unknown:
        return 'Web Video';
    }
  }

  String get statusBadgeLabel {
    switch (status) {
      case ResolutionStatus.directVideoFound:
        return 'READY TO DOWNLOAD';
      case ResolutionStatus.officialExportAvailable:
        return 'EXPORT AVAILABLE';
      case ResolutionStatus.manualActionRequired:
        return 'MANUAL ACTION REQUIRED';
      case ResolutionStatus.unsupportedOrUnavailable:
        return 'UNAVAILABLE';
      case ResolutionStatus.networkError:
        return 'CONNECTION ERROR';
      case ResolutionStatus.accessRestricted:
        return 'ACCESS RESTRICTED';
    }
  }

  factory ResolutionResult.directVideoFound({
    required DetectedPlatform platform,
    required String originalUrl,
    String? canonicalUrl,
    required String directDownloadUrl,
    required String title,
    String? author,
    String? coverUrl,
    int durationSeconds = 0,
    int sizeBytes = 0,
    required String suggestedFileName,
    String? message,
    Map<String, dynamic>? metadata,
  }) {
    return ResolutionResult(
      status: ResolutionStatus.directVideoFound,
      platform: platform,
      originalUrl: originalUrl,
      canonicalUrl: canonicalUrl,
      directDownloadUrl: directDownloadUrl,
      title: title,
      author: author,
      coverUrl: coverUrl,
      durationSeconds: durationSeconds,
      sizeBytes: sizeBytes,
      suggestedFileName: suggestedFileName,
      message: message ?? 'Verified downloadable video source found.',
      metadata: metadata,
    );
  }

  factory ResolutionResult.manualActionRequired({
    required DetectedPlatform platform,
    required String originalUrl,
    String? canonicalUrl,
    String? title,
    required String message,
    required String instructions,
    required String manualActionUrl,
  }) {
    return ResolutionResult(
      status: ResolutionStatus.manualActionRequired,
      platform: platform,
      originalUrl: originalUrl,
      canonicalUrl: canonicalUrl,
      title: title,
      message: message,
      instructions: instructions,
      manualActionUrl: manualActionUrl,
    );
  }

  factory ResolutionResult.officialExportAvailable({
    required DetectedPlatform platform,
    required String originalUrl,
    String? canonicalUrl,
    String? title,
    required String message,
    required String instructions,
    required String manualActionUrl,
  }) {
    return ResolutionResult(
      status: ResolutionStatus.officialExportAvailable,
      platform: platform,
      originalUrl: originalUrl,
      canonicalUrl: canonicalUrl,
      title: title,
      message: message,
      instructions: instructions,
      manualActionUrl: manualActionUrl,
    );
  }

  factory ResolutionResult.unsupportedOrUnavailable({
    required DetectedPlatform platform,
    required String originalUrl,
    String? canonicalUrl,
    required String message,
    String? instructions,
    String? manualActionUrl,
  }) {
    return ResolutionResult(
      status: ResolutionStatus.unsupportedOrUnavailable,
      platform: platform,
      originalUrl: originalUrl,
      canonicalUrl: canonicalUrl,
      message: message,
      instructions: instructions,
      manualActionUrl: manualActionUrl,
    );
  }

  factory ResolutionResult.networkError({
    required DetectedPlatform platform,
    required String originalUrl,
    required String message,
  }) {
    return ResolutionResult(
      status: ResolutionStatus.networkError,
      platform: platform,
      originalUrl: originalUrl,
      message: message,
    );
  }

  factory ResolutionResult.accessRestricted({
    required DetectedPlatform platform,
    required String originalUrl,
    String? canonicalUrl,
    required String message,
    String? manualActionUrl,
  }) {
    return ResolutionResult(
      status: ResolutionStatus.accessRestricted,
      platform: platform,
      originalUrl: originalUrl,
      canonicalUrl: canonicalUrl,
      message: message,
      manualActionUrl: manualActionUrl,
    );
  }

  /// Convenience alias for suggestedFileName
  String? get fileName => suggestedFileName;
}

class ExtractedMediaInfo {
  final String? directMediaUrl;
  final String? title;
  final String? author;
  final String? coverUrl;
  final int durationSeconds;
  final String? docId;

  const ExtractedMediaInfo({
    this.directMediaUrl,
    this.title,
    this.author,
    this.coverUrl,
    this.durationSeconds = 0,
    this.docId,
  });
}
