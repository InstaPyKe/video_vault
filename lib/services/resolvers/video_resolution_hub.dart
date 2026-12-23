import 'package:dio/dio.dart';
import '../../utils/validators.dart';
import 'direct_video_resolver.dart';
import 'newsbreak_resolver.dart';
import 'resolution_result.dart';
import 'scoopz_resolver.dart';
import 'social_media_resolver.dart';
import 'video_source_resolver.dart';

class VideoResolutionHub {
  static final VideoResolutionHub instance = VideoResolutionHub._internal();

  final List<VideoSourceResolver> _resolvers;

  VideoResolutionHub._internal({List<VideoSourceResolver>? resolvers})
      : _resolvers = resolvers ??
            [
              ScoopzResolver(),
              NewsBreakResolver(),
              SocialMediaResolver(),
              DirectVideoResolver(),
            ];

  /// Factory for testing with custom/mock resolvers
  factory VideoResolutionHub.custom(List<VideoSourceResolver> resolvers) {
    return VideoResolutionHub._internal(resolvers: resolvers);
  }

  /// Detects the target video platform strictly from the URL's hostname
  DetectedPlatform detectPlatform(String rawInput) {
    final cleanUrl = UrlValidator.extractVideoUrl(rawInput).trim();
    if (cleanUrl.isEmpty) return DetectedPlatform.unknown;

    Uri uri;
    try {
      uri = Uri.parse(cleanUrl);
    } catch (_) {
      return DetectedPlatform.unknown;
    }

    final host = uri.host.toLowerCase();
    if (host == 'scoopzapp.com' ||
        host == 'www.scoopzapp.com' ||
        host == 'thescoopz.com' ||
        host == 'www.thescoopz.com' ||
        host.endsWith('.scoopzapp.com') ||
        host.endsWith('.thescoopz.com')) {
      return DetectedPlatform.scoopz;
    }

    if (host == 'share.newsbreak.com' ||
        host == 'newsbreak.com' ||
        host == 'www.newsbreak.com' ||
        host == 'mp.newsbreakapp.com' ||
        host.endsWith('.newsbreak.com') ||
        host.endsWith('.newsbreakapp.com')) {
      return DetectedPlatform.newsBreak;
    }

    if (host.contains('tiktok.com') || host.contains('douyin.com')) {
      return DetectedPlatform.tikTok;
    }

    if (host.contains('instagram.com')) {
      return DetectedPlatform.instagram;
    }

    if (host.contains('facebook.com') || host.contains('fb.watch')) {
      return DetectedPlatform.facebook;
    }

    if (UrlValidator.hasVideoExtension(uri.path)) {
      return DetectedPlatform.directVideo;
    }

    return DetectedPlatform.unknown;
  }

  /// Alias for detectPlatform
  DetectedPlatform identifyPlatform(String rawInput) => detectPlatform(rawInput);

  /// Returns user-friendly name of the platform
  String getPlatformDisplayName(DetectedPlatform platform) {
    switch (platform) {
      case DetectedPlatform.scoopz:
        return 'Scoopz';
      case DetectedPlatform.newsBreak:
        return 'NewsBreak';
      case DetectedPlatform.directVideo:
        return 'Direct Video Link';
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

  /// Validates, identifies platform, and executes deep resolution
  Future<ResolutionResult> resolve(
    String rawInput, {
    CancelToken? cancelToken,
  }) async {
    final cleanUrl = UrlValidator.extractVideoUrl(rawInput).trim();

    if (cleanUrl.isEmpty) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: DetectedPlatform.unknown,
        originalUrl: rawInput,
        message: 'Please paste or enter a video link.',
      );
    }

    // 1. URL Structure and Security Validation
    final validation = UrlValidator.validateVideoUrl(cleanUrl);
    if (!validation.isValid) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: detectPlatform(cleanUrl),
        originalUrl: cleanUrl,
        message: validation.errorMessage ?? 'Invalid video URL.',
      );
    }

    Uri uri;
    try {
      uri = Uri.parse(cleanUrl);
    } catch (e) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: DetectedPlatform.unknown,
        originalUrl: cleanUrl,
        message: 'The URL format could not be parsed: $e',
      );
    }

    // 2. Locate Platform Resolver
    for (final resolver in _resolvers) {
      if (resolver.canHandle(uri)) {
        try {
          return await resolver.resolve(uri, cancelToken: cancelToken);
        } catch (e) {
          final platform = detectPlatform(cleanUrl);
          return ResolutionResult.networkError(
            platform: platform,
            originalUrl: cleanUrl,
            message: 'Resolution failed: $e',
          );
        }
      }
    }

    return ResolutionResult.unsupportedOrUnavailable(
      platform: detectPlatform(cleanUrl),
      originalUrl: cleanUrl,
      message: 'No supported resolver available for this domain.',
    );
  }
}
