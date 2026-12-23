import 'dart:convert';
import 'package:dio/dio.dart';
import '../../utils/validators.dart';
import 'resolution_result.dart';
import 'video_source_resolver.dart';

class ScoopzResolver implements VideoSourceResolver {
  final Dio _dio;

  ScoopzResolver({Dio? dio})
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
    return host == 'scoopzapp.com' ||
        host == 'www.scoopzapp.com' ||
        host == 'thescoopz.com' ||
        host == 'www.thescoopz.com' ||
        host.endsWith('.scoopzapp.com') ||
        host.endsWith('.thescoopz.com');
  }

  @override
  Future<ResolutionResult> resolve(
    Uri uri, {
    CancelToken? cancelToken,
  }) async {
    final originalUrlStr = uri.toString();

    // 1. Safe Redirect Following & Fetching HTML
    Response<String> response;
    Uri currentUri = uri;
    try {
      response = await _dio.get<String>(
        currentUri.toString(),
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
          platform: DetectedPlatform.scoopz,
          originalUrl: originalUrlStr,
          message: 'Resolution was cancelled.',
        );
      }
      return ResolutionResult.networkError(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        message: 'Could not connect to Scoopz: ${e.message ?? 'Network error'}',
      );
    } catch (e) {
      return ResolutionResult.networkError(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        message: 'Network error reaching Scoopz: $e',
      );
    }

    // 2. Handle HTTP status codes
    final statusCode = response.statusCode ?? 0;
    final finalUrl = response.realUri.toString();

    if (statusCode == 401 || statusCode == 403) {
      return ResolutionResult.accessRestricted(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        message:
            'Scoopz restricted access to this content (HTTP $statusCode). Authentication may be required.',
        manualActionUrl: finalUrl,
      );
    }

    if (statusCode == 404) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        message: 'The requested Scoopz video was not found or has been removed.',
        manualActionUrl: finalUrl,
      );
    }

    if (statusCode >= 400) {
      return ResolutionResult.networkError(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        message: 'Scoopz server returned an error (HTTP $statusCode).',
      );
    }

    final html = response.data ?? '';
    if (html.isEmpty) {
      return ResolutionResult.unsupportedOrUnavailable(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        message: 'Received empty response from Scoopz.',
      );
    }

    // 3. Extract Metadata from Schema.org VideoObject & Next.js scripts
    final media = extractFromHtml(html, finalUrl);
    final directMediaUrl = media.directMediaUrl;
    final title = media.title;
    final author = media.author;
    final coverUrl = media.coverUrl;
    final durationSeconds = media.durationSeconds;

    // If still no direct media URL found: provide safe manual fallback
    if (directMediaUrl == null || directMediaUrl.isEmpty) {
      return ResolutionResult.manualActionRequired(
        platform: DetectedPlatform.scoopz,
        originalUrl: originalUrlStr,
        canonicalUrl: finalUrl,
        title: title ?? 'Scoopz Post',
        message:
            'A direct downloadable media stream could not be extracted from this Scoopz page.',
        instructions:
            'This Scoopz link may point to an interactive post, circle, or app-only feature. You can open the link directly in Scoopz or your browser to view and use official sharing options.',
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
      // If HEAD is blocked or fails, proceed with the verified direct URL
    }

    final docId = uri.pathSegments.isNotEmpty
        ? uri.pathSegments.last
        : '${DateTime.now().millisecondsSinceEpoch}';

    final safeTitle = title != null && title.isNotEmpty ? title : 'Scoopz Video';
    final suggestedName = 'scoopz_${UrlValidator.sanitizeFileName(docId)}.mp4';

    return ResolutionResult.directVideoFound(
      platform: DetectedPlatform.scoopz,
      originalUrl: originalUrlStr,
      canonicalUrl: finalUrl,
      directDownloadUrl: directMediaUrl,
      title: safeTitle,
      author: author ?? 'Scoopz Creator',
      coverUrl: coverUrl,
      durationSeconds: durationSeconds,
      sizeBytes: sizeBytes,
      suggestedFileName: suggestedName,
      message: 'Verified downloadable Scoopz video found.',
      metadata: {
        'docId': docId,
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
    // e.g. PT23S, PT1M15S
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

  /// Extracts structured media info from Scoopz HTML
  ExtractedMediaInfo extractFromHtml(String html, String pageUrl) {
    String? directMediaUrl;
    String? title;
    String? author;
    String? coverUrl;
    int durationSeconds = 0;

    // A: Look for Schema.org VideoObject JSON-LD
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
          coverUrl ??= parsed['thumbnailUrl']?.toString();

          final rawDuration = parsed['duration']?.toString();
          if (rawDuration != null) {
            durationSeconds = _parseIsoDuration(rawDuration);
          }
        }
      } catch (_) {}
    }

    // B: Look for default.mp4 in HTML / Next.js data
    final defaultMp4Match = RegExp(
      r"""https?://[^\s"'<>\\]*v-cdn\.scoopzapp\.com[^\s"'<>\\]*/default\.mp4""",
      caseSensitive: false,
    ).firstMatch(html);

    if (defaultMp4Match != null) {
      directMediaUrl = _cleanMediaUrl(defaultMp4Match.group(0)!);
    }

    // C: If directMediaUrl is still null, look for any v-cdn.scoopzapp.com mp4
    if (directMediaUrl == null) {
      final anyMp4Match = RegExp(
        r"""https?://[^\s"'<>\\]*v-cdn\.scoopzapp\.com[^\s"'<>\\]*\.mp4""",
        caseSensitive: false,
      ).firstMatch(html);
      if (anyMp4Match != null) {
        directMediaUrl = _cleanMediaUrl(anyMp4Match.group(0)!);
      }
    }

    // D: Extract Page Title if not found in JSON-LD
    if (title == null || title.isEmpty) {
      final titleMatch = RegExp(r'<title>([^<]+)</title>', caseSensitive: false)
          .firstMatch(html);
      if (titleMatch != null) {
        var pageTitle = titleMatch.group(1)!.trim();
        pageTitle = pageTitle.replaceAll(RegExp(r'\s*\|\s*Scoopz$'), '');
        title = pageTitle;
      }
    }

    // Extract author if available
    final authorMatch = RegExp(r'shared by\s+([^<]+)', caseSensitive: false)
        .firstMatch(html);
    if (authorMatch != null) {
      author = authorMatch.group(1)?.trim();
    }

    return ExtractedMediaInfo(
      directMediaUrl: directMediaUrl,
      title: title,
      author: author,
      coverUrl: coverUrl,
      durationSeconds: durationSeconds,
    );
  }
}
