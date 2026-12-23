import 'package:dio/dio.dart';
import '../social_resolver_service.dart';
import 'resolution_result.dart';
import 'video_source_resolver.dart';

class SocialMediaResolver implements VideoSourceResolver {
  final SocialResolverService _socialService;

  SocialMediaResolver({SocialResolverService? socialService})
      : _socialService = socialService ?? SocialResolverService.instance;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host.contains('tiktok.com') ||
        host.contains('douyin.com') ||
        host.contains('instagram.com') ||
        host.contains('facebook.com') ||
        host.contains('fb.watch');
  }

  @override
  Future<ResolutionResult> resolve(
    Uri uri, {
    CancelToken? cancelToken,
  }) async {
    final originalUrlStr = uri.toString();
    final host = uri.host.toLowerCase();

    DetectedPlatform platform = DetectedPlatform.unknown;
    if (host.contains('tiktok.com') || host.contains('douyin.com')) {
      platform = DetectedPlatform.tikTok;
    } else if (host.contains('instagram.com')) {
      platform = DetectedPlatform.instagram;
    } else if (host.contains('facebook.com') || host.contains('fb.watch')) {
      platform = DetectedPlatform.facebook;
    }

    try {
      final resolved = await _socialService.resolve(originalUrlStr);

      if (resolved != null && resolved.directDownloadUrl.isNotEmpty) {
        return ResolutionResult.directVideoFound(
          platform: platform,
          originalUrl: originalUrlStr,
          directDownloadUrl: resolved.directDownloadUrl,
          title: resolved.title,
          author: resolved.author,
          coverUrl: resolved.coverUrl,
          durationSeconds: resolved.durationSeconds,
          sizeBytes: resolved.sizeBytes,
          suggestedFileName: resolved.suggestedFileName,
          message: 'Social video stream resolved successfully.',
        );
      }

      return ResolutionResult.unsupportedOrUnavailable(
        platform: platform,
        originalUrl: originalUrlStr,
        message:
            'Unable to extract direct download stream for this ${platform.name} post.',
        instructions:
            'Please ensure the video link is public, accessible, and not set to private or deleted.',
      );
    } catch (e) {
      return ResolutionResult.networkError(
        platform: platform,
        originalUrl: originalUrlStr,
        message: 'Error resolving ${platform.name} stream: $e',
      );
    }
  }
}
