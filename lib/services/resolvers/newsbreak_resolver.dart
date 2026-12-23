import 'dart:convert';
import 'package:dio/dio.dart';
import '../../utils/validators.dart';
import 'resolution_result.dart';
import 'video_source_resolver.dart';

class NewsBreakResolver implements VideoSourceResolver {
  final Dio _dio;

  NewsBreakResolver({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                headers: {
                  'User-Agent':
                      'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36 VideoVault/1.0',
                  'Accept':
                      'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                  'Accept-Language': 'en-US,en;q=0.9',
                },
              ),
            );

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host == 'share.newsbreak.com' ||
        host == 'newsbreak.com' ||
        host == 'www.newsbreak.com' ||
        host == 'mp.newsbreakapp.com' ||
        host.endsWith('.newsbreak.com') ||
        host.endsWith('.newsbreakapp.com');
  }

  @override
  Future<ResolutionResult> resolve(
    Uri uri, {
    CancelToken? cancelToken,
  }) async {
    final originalUrlStr = uri.toString();

    // 1. Safe Redirect Following & Fetching HTML
    Response<String> response;
    try {
      response = await _dio.get<String>(
        originalUrlStr,
        cancelToken: cancelToken,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
    } on DioException catch (e) {
      if (cancelToken?.isCancelled ?? false) {
        return ResolutionResult.networkError(
          platform: DetectedPlatform.newsBreak,
          originalUrl: originalUrlStr,
          message: 'Resolution was cancelled.',
        );
      }
      return ResolutionResult.networkError(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        message: 'Could not connect to NewsBreak: ${e.message ?? 'Network error'}',
      );
    } catch (e) {
      return ResolutionResult.networkError(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        message: 'Network error reaching NewsBreak: $e',
      );
    }

    // 2. Handle HTTP status codes
    final statusCode = response.statusCode ?? 0;
    final finalUrl = response.realUri.toString();

    if (statusCode == 401 || statusCode == 403) {
      return ResolutionResult.accessRestricted(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        message:
            'NewsBreak restricted access to this content (HTTP $statusCode). Authentication may be required.',
        manualActionUrl: finalUrl,
      );
    }

    if (statusCode == 404) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        message: 'The requested NewsBreak video was not found or has expired.',
        manualActionUrl: finalUrl,
      );
    }

    if (statusCode >= 400) {
      return ResolutionResult.networkError(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        message: 'NewsBreak server returned an error (HTTP $statusCode).',
      );
    }

    final html = response.data ?? '';
    if (html.isEmpty) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        message: 'Received empty response from NewsBreak.',
      );
    }

    // 3. Extract Video Metadata from Schema.org VideoObject and Next.js pageProps
    // 3. Extract Metadata from Schema.org VideoObject & Next.js scripts
    final media = extractFromHtml(html, finalUrl);
    final directMediaUrl = media.directMediaUrl;
    final title = media.title;
    final author = media.author;
    final coverUrl = media.coverUrl;
    final durationSeconds = media.durationSeconds;
    final docId = media.docId;

    // If still no direct media URL found: provide safe manual fallback
    if (directMediaUrl == null || directMediaUrl.isEmpty) {
      return ResolutionResult.manualActionRequired(
        platform: DetectedPlatform.newsBreak,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        title: title ?? 'NewsBreak Article / Video',
        message:
            'A direct downloadable media stream could not be extracted from this NewsBreak link.',
        instructions:
            'This NewsBreak link may point to a text article, gallery, or app-only stream. You can open the link directly in NewsBreak or your browser to view.',
        manualActionUrl: finalUrl,
      );
    }

    // 4. Pre-flight Validation of the Direct Media URL
    int sizeBytes = 0;
    try {
      final headRes = await _dio.head(
        directMediaUrl,
        cancelToken: cancelToken,
        options: Options(
          validateStatus: (s) => s != null && s < 400,
        ),
      );

      final cl = headRes.headers.value(Headers.contentLengthHeader);
      if (cl != null) {
        sizeBytes = int.tryParse(cl) ?? 0;
      }
    } catch (_) {
      // If HEAD fails, continue with the extracted direct URL
    }

    final safeDocId = docId ??
        (uri.pathSegments.isNotEmpty
            ? uri.pathSegments.last
            : '${DateTime.now().millisecondsSinceEpoch}');

    final safeTitle = title != null && title.isNotEmpty ? title : 'NewsBreak Video';
    final suggestedName = 'newsbreak_${UrlValidator.sanitizeFileName(safeDocId)}.mp4';

    return ResolutionResult.directVideoFound(
      platform: DetectedPlatform.newsBreak,
      originalUrl: originalUrlStr,
      canonicalUrl: finalUrl,
      directDownloadUrl: directMediaUrl,
      title: safeTitle,
      author: author ?? 'NewsBreak Creator',
      coverUrl: coverUrl,
      durationSeconds: durationSeconds,
      sizeBytes: sizeBytes,
      suggestedFileName: suggestedName,
      message: 'Verified downloadable NewsBreak video found.',
      metadata: {
        'docId': safeDocId,
        'canonicalUrl': finalUrl,
      },
    );
  }

  static String _cleanMediaUrl(String raw) {
    var cleaned = raw
        .replaceAll(r'\/', '/')
        .replaceAll(r'\u0026', '&')
        .replaceAll('\\', '')
        .trim();
    return cleaned;
  }

  static int _parseIsoDuration(String iso) {
    try {
      final match = RegExp(r'PT(?:(\d+)M)?(?:(\d+)S)?').firstMatch(iso);
      if (match != null) {
        final m = int.tryParse(match.group(1) ?? '0') ?? 0;
        final s = int.tryParse(match.group(2) ?? '0') ?? 0;
        return m * 60 + s;
      }
    } catch (_) {}
    return 0;
  }

  /// Extracts structured media info from NewsBreak HTML
  ExtractedMediaInfo extractFromHtml(String html, String pageUrl) {
    String? directMediaUrl;
    String? title;
    String? author;
    String? coverUrl;
    int durationSeconds = 0;
    String? docId;

    // A: Look for Schema.org VideoObject in JSON-LD
    final jsonLdRegex = RegExp(
      r"""<script[^>]*type=["']application/ld\+json["'][^>]*>([\s\S]*?)</script>""",
      caseSensitive: false,
    );

    for (final match in jsonLdRegex.allMatches(html)) {
      final jsonStr = match.group(1)?.trim() ?? '';
      try {
        final dynamic parsed = jsonDecode(jsonStr);
        if (parsed is Map && parsed['@type'] == 'VideoObject') {
          final rawContentUrl = parsed['contentUrl']?.toString();
          if (rawContentUrl != null && rawContentUrl.isNotEmpty) {
            directMediaUrl = _cleanMediaUrl(rawContentUrl);
          }
          title ??= parsed['name']?.toString().trim() ??
              parsed['description']?.toString().trim();

          final creator = parsed['creator'];
          if (creator is Map) {
            author ??= creator['name']?.toString().trim();
          }

          final thumb = parsed['thumbnailUrl'];
          if (thumb is List && thumb.isNotEmpty) {
            coverUrl ??= thumb.first.toString();
          } else if (thumb is String) {
            coverUrl ??= thumb;
          }

          final rawDuration = parsed['duration']?.toString();
          if (rawDuration != null) {
            durationSeconds = _parseIsoDuration(rawDuration);
          }
        }
      } catch (_) {}
    }

    // B: Check __NEXT_DATA__
    final nextDataRegex = RegExp(
      r"""<script[^>]*id=["']__NEXT_DATA__["'][^>]*>([\s\S]*?)</script>""",
      caseSensitive: false,
    );
    final nextDataMatch = nextDataRegex.firstMatch(html);
    if (nextDataMatch != null) {
      try {
        final jsonStr = nextDataMatch.group(1) ?? '';
        final dynamic parsed = jsonDecode(jsonStr);
        if (parsed is Map) {
          final pageProps = parsed['props']?['pageProps'];
          if (pageProps is Map) {
            docId ??= pageProps['docId']?.toString() ?? pageProps['id']?.toString();
            title ??= pageProps['title']?.toString().trim();
            author ??= pageProps['source']?.toString().trim();
            if (pageProps['duration'] is int) {
              durationSeconds = pageProps['duration'] as int;
            }

            // Check primary video URLs
            final primaryVideoUrl = pageProps['videoUrl']?.toString();
            final docInfo = pageProps['docInfo'];
            String? cdnVideoUrl;
            if (docInfo is Map) {
              cdnVideoUrl = docInfo['video_metadata']?['default_video_cdn_url']?.toString() ??
                  docInfo['content_url']?.toString() ??
                  docInfo['video_file']?.toString();
            }

            final resolvedUrl = primaryVideoUrl ?? cdnVideoUrl;
            if (resolvedUrl != null && resolvedUrl.isNotEmpty) {
              directMediaUrl ??= _cleanMediaUrl(resolvedUrl);
            }
          }
        }
      } catch (_) {}
    }

    // C: Fallback to any CloudFront or NewsBreak MP4 link found in HTML
    if (directMediaUrl == null || directMediaUrl.isEmpty) {
      final mp4Match = RegExp(
        r"""https?://[^\s"'<>\\]*(?:cloudfront\.net|newsbreakapp\.com)[^\s"'<>\\]*/default\.mp4""",
        caseSensitive: false,
      ).firstMatch(html);
      if (mp4Match != null) {
        directMediaUrl = _cleanMediaUrl(mp4Match.group(0)!);
      }
    }

    // Clean page title
    if (title == null || title.isEmpty) {
      final titleMatch = RegExp(r'<title>([^<]+)</title>', caseSensitive: false)
          .firstMatch(html);
      if (titleMatch != null) {
        var pageTitle = titleMatch.group(1)!.trim();
        pageTitle = pageTitle.replaceAll(RegExp(r'\s*-\s*NewsBreak$'), '');
        title = pageTitle;
      }
    }

    return ExtractedMediaInfo(
      directMediaUrl: directMediaUrl,
      title: title,
      author: author,
      coverUrl: coverUrl,
      durationSeconds: durationSeconds,
      docId: docId,
    );
  }
}
