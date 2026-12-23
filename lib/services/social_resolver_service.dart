import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import '../utils/validators.dart';

class ResolvedSocialVideo {
  final String directDownloadUrl;
  final String title;
  final String? author;
  final String? coverUrl;
  final int durationSeconds;
  final int sizeBytes;
  final String suggestedFileName;

  const ResolvedSocialVideo({
    required this.directDownloadUrl,
    required this.title,
    this.author,
    this.coverUrl,
    this.durationSeconds = 0,
    this.sizeBytes = 0,
    required this.suggestedFileName,
  });

  ResolvedSocialVideo copyWith({
    String? directDownloadUrl,
    String? title,
    String? author,
    String? coverUrl,
    int? durationSeconds,
    int? sizeBytes,
    String? suggestedFileName,
  }) {
    return ResolvedSocialVideo(
      directDownloadUrl: directDownloadUrl ?? this.directDownloadUrl,
      title: title ?? this.title,
      author: author ?? this.author,
      coverUrl: coverUrl ?? this.coverUrl,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      suggestedFileName: suggestedFileName ?? this.suggestedFileName,
    );
  }
}

class SocialResolverService {
  SocialResolverService._() {
    (_dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
      final client = HttpClient();
      client.badCertificateCallback = (cert, host, port) => true;
      return client;
    };
  }
  static final SocialResolverService instance = SocialResolverService._();

  static const String _defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';

  // Fast connection options with connection reuse and keep-alive
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 6),
      sendTimeout: const Duration(seconds: 4),
      followRedirects: true,
      maxRedirects: 6,
      headers: {
        'User-Agent': _defaultUserAgent,
        'Accept': 'application/json, text/plain, */*',
      },
    ),
  );

  /// Helper that races multiple resolver futures concurrently, returning the first non-null success
  Future<ResolvedSocialVideo?> _raceFirstSuccess(
    List<Future<ResolvedSocialVideo?>> futures,
  ) async {
    if (futures.isEmpty) return null;
    final completer = Completer<ResolvedSocialVideo?>();
    int pending = futures.length;

    for (final future in futures) {
      future.then((result) {
        if (result != null && !completer.isCompleted) {
          completer.complete(result);
        } else {
          pending--;
          if (pending <= 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        }
      }).catchError((_) {
        pending--;
        if (pending <= 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      });
    }

    return completer.future;
  }

  /// Resolves a social video URL (TikTok, Instagram, Facebook) into a direct downloadable MP4 URL.
  Future<ResolvedSocialVideo?> resolve(String rawInput) async {
    final cleanUrl = UrlValidator.extractVideoUrl(rawInput).trim();
    if (cleanUrl.isEmpty) return null;

    if (!UrlValidator.isSocialVideoUrl(cleanUrl)) {
      return ResolvedSocialVideo(
        directDownloadUrl: cleanUrl,
        title: 'Direct Video',
        suggestedFileName: UrlValidator.extractFileNameFromUrl(cleanUrl),
      );
    }

    final lower = cleanUrl.toLowerCase();

    // 1. TikTok & Douyin High-Speed Concurrent Resolution Pipeline
    if (lower.contains('tiktok.com') ||
        lower.contains('douyin.com') ||
        lower.contains('vm.tiktok.com') ||
        lower.contains('vt.tiktok.com')) {
      return await _resolveTikTokVideo(cleanUrl);
    }

    // 2. Instagram Reels / Posts High-Speed Concurrent Pipeline
    if (lower.contains('instagram.com')) {
      return await _resolveInstagramVideo(cleanUrl);
    }

    // 3. Facebook Videos Resolution Pipeline
    if (lower.contains('facebook.com') || lower.contains('fb.watch')) {
      return await _resolveFacebookVideo(cleanUrl);
    }

    return null;
  }

  /// Fast redirect expansion without downloading HTML response body
  Future<String> _expandRedirectsFast(String url) async {
    try {
      final response = await _dio.get(
        url,
        options: Options(
          followRedirects: true,
          maxRedirects: 4,
          validateStatus: (status) => status != null && status < 400,
          sendTimeout: const Duration(milliseconds: 2000),
          receiveTimeout: const Duration(milliseconds: 2500),
          headers: {
            'User-Agent': _defaultUserAgent,
            'Range': 'bytes=0-0', // Don't download entire webpage body
          },
        ),
      );
      final finalUrl = response.realUri.toString();
      if (finalUrl.isNotEmpty && !finalUrl.contains('error')) {
        return finalUrl;
      }
    } catch (_) {}
    return url;
  }

  // ===========================================================================
  // TIKTOK HIGH-SPEED CONCURRENT RESOLVER
  // ===========================================================================
  Future<ResolvedSocialVideo?> _resolveTikTokVideo(String originalUrl) async {
    // Launch background oEmbed metadata fetch concurrently (never blocks stream resolution)
    Future<Map<String, String?>?> oEmbedFuture = Future.microtask(() async {
      try {
        final oembedUrl =
            'https://www.tiktok.com/oembed?url=${Uri.encodeComponent(originalUrl)}';
        final oRes = await _dio.get(
          oembedUrl,
          options: Options(
            sendTimeout: const Duration(seconds: 3),
            receiveTimeout: const Duration(seconds: 4),
          ),
        );
        if (oRes.statusCode == 200 && oRes.data is Map) {
          return {
            'title': (oRes.data['title'] as String?)?.trim(),
            'author': (oRes.data['author_name'] as String?)?.trim(),
            'cover': oRes.data['thumbnail_url']?.toString(),
          };
        }
      } catch (_) {}
      return null;
    });

    // Step 1: Concurrently race Tier 1 (TikWM GET), Tier 1B (TikWM POST), Tier 2 (Tikmate) and Tier 3 (LoveTik)
    // All 3 APIs resolve short links (vm.tiktok.com, vt.tiktok.com) server-side in ~300ms!
    final fastTiers = <Future<ResolvedSocialVideo?>>[
      _queryTikWmGet(originalUrl),
      _queryTikmate(originalUrl),
      _queryLoveTik(originalUrl),
    ];

    ResolvedSocialVideo? fastResult = await _raceFirstSuccess(fastTiers);

    // If fast tiers didn't respond in time, try redirect expansion + SSSTik / Scraper
    if (fastResult == null) {
      final expandedUrl = await _expandRedirectsFast(originalUrl);
      final fallbackTiers = <Future<ResolvedSocialVideo?>>[
        _queryTikWmPost(expandedUrl),
        _querySssTik(expandedUrl),
        _queryPageScraper(expandedUrl),
      ];
      fastResult = await _raceFirstSuccess(fallbackTiers);
    }

    if (fastResult != null) {
      // Enhance metadata from oEmbed if needed
      final meta = await oEmbedFuture.timeout(
        const Duration(milliseconds: 600),
        onTimeout: () => null,
      );
      if (meta != null) {
        final oTitle = meta['title'];
        final oAuthor = meta['author'];
        final oCover = meta['cover'];

        return fastResult.copyWith(
          title: (fastResult.title == 'TikTok Video' || fastResult.title.isEmpty)
              ? (oTitle ?? fastResult.title)
              : fastResult.title,
          author: fastResult.author ?? oAuthor,
          coverUrl: fastResult.coverUrl ?? oCover,
        );
      }
      return fastResult;
    }

    return null;
  }

  // --- Sub-resolvers (each executes with tight 3.5s timeout) ---

  Future<ResolvedSocialVideo?> _queryTikWmGet(String targetUrl) async {
    try {
      final res = await _dio.get(
        'https://www.tikwm.com/api/?url=${Uri.encodeComponent(targetUrl)}&hd=1',
        options: Options(
          headers: {
            'User-Agent': _defaultUserAgent,
            'Referer': 'https://www.tikwm.com/',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );
      return _parseTikWmResponse(res.data);
    } catch (_) {
      return null;
    }
  }

  Future<ResolvedSocialVideo?> _queryTikWmPost(String targetUrl) async {
    try {
      final formData = FormData.fromMap({'url': targetUrl, 'hd': 1});
      final res = await _dio.post(
        'https://www.tikwm.com/api/',
        data: formData,
        options: Options(
          headers: {
            'User-Agent': _defaultUserAgent,
            'Referer': 'https://www.tikwm.com/',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );
      return _parseTikWmResponse(res.data);
    } catch (_) {
      return null;
    }
  }

  Future<ResolvedSocialVideo?> _queryTikmate(String targetUrl) async {
    try {
      final res = await _dio.post(
        'https://api.tikmate.app/api/lookup',
        data: 'url=${Uri.encodeQueryComponent(targetUrl)}',
        options: Options(
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'User-Agent': _defaultUserAgent,
            'Referer': 'https://tikmate.app/',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );

      if (res.statusCode == 200 && res.data != null) {
        final dynamic raw = res.data is String ? jsonDecode(res.data as String) : res.data;
        if (raw is Map && raw['id'] != null && raw['token'] != null) {
          final id = raw['id'].toString();
          final token = raw['token'].toString();
          final directUrl = 'https://tikmate.app/download/$token/$id.mp4?hd=1';
          final author = raw['author_name']?.toString();
          final title = author != null ? 'TikTok by $author' : 'TikTok Video';

          return ResolvedSocialVideo(
            directDownloadUrl: directUrl,
            title: title,
            author: author,
            suggestedFileName: 'tiktok_$id.mp4',
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<ResolvedSocialVideo?> _queryLoveTik(String targetUrl) async {
    try {
      final res = await _dio.post(
        'https://lovetik.com/api/ajax/search',
        data: 'query=${Uri.encodeQueryComponent(targetUrl)}',
        options: Options(
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'User-Agent': _defaultUserAgent,
            'Referer': 'https://lovetik.com/',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );

      if (res.statusCode == 200 && res.data != null) {
        final dynamic raw = res.data is String ? jsonDecode(res.data as String) : res.data;
        if (raw is Map && raw['status'] == 'ok' && raw['links'] is List) {
          final links = raw['links'] as List;
          String? directUrl;
          for (final item in links) {
            if (item is Map && item['d'] != null) {
              final d = item['d'].toString();
              if (d.isNotEmpty && (item['b'] == 'NOWATERMARK' || item['t']?.toString().contains('No Watermark') == true)) {
                directUrl = d;
                break;
              }
            }
          }
          if (directUrl == null && links.isNotEmpty && links.first is Map) {
            directUrl = links.first['d']?.toString();
          }

          if (directUrl != null && directUrl.isNotEmpty) {
            final id = raw['vid']?.toString() ?? '${DateTime.now().millisecondsSinceEpoch}';
            final desc = (raw['desc'] as String?)?.trim();
            final author = raw['author']?.toString();
            final title = (desc != null && desc.isNotEmpty) ? desc : 'TikTok Video';

            return ResolvedSocialVideo(
              directDownloadUrl: directUrl,
              title: title,
              author: author,
              coverUrl: raw['cover']?.toString(),
              suggestedFileName: 'tiktok_$id.mp4',
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<ResolvedSocialVideo?> _querySssTik(String targetUrl) async {
    try {
      final res = await _dio.post(
        'https://ssstik.io/abc?url=dl',
        data: 'id=${Uri.encodeQueryComponent(targetUrl)}&locale=en&tt=0',
        options: Options(
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'User-Agent': _defaultUserAgent,
            'HX-Request': 'true',
            'HX-Trigger': '_as Puppy',
            'HX-Target': 'target',
            'HX-Current-URL': 'https://ssstik.io/en',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );

      if (res.statusCode == 200 && res.data != null) {
        final html = res.data.toString();
        final match = RegExp(r'href="([^"]+)"[^>]*class="[^"]*download_link[^"]*"').firstMatch(html) ??
            RegExp(r'class="[^"]*download_link[^"]*"[^>]*href="([^"]+)"').firstMatch(html);

        if (match != null && match.group(1) != null) {
          final directUrl = match.group(1)!;
          if (directUrl.startsWith('http')) {
            final id = '${DateTime.now().millisecondsSinceEpoch}';
            return ResolvedSocialVideo(
              directDownloadUrl: directUrl,
              title: 'TikTok Video',
              suggestedFileName: 'tiktok_$id.mp4',
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<ResolvedSocialVideo?> _queryPageScraper(String targetUrl) async {
    try {
      final pageRes = await _dio.get(
        targetUrl,
        options: Options(
          headers: {
            'User-Agent':
                'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );

      if (pageRes.statusCode == 200 && pageRes.data != null) {
        final html = pageRes.data.toString();
        final playMatch = RegExp(r'"playAddr"\s*:\s*"([^"]+)"').firstMatch(html) ??
            RegExp(r'"downloadAddr"\s*:\s*"([^"]+)"').firstMatch(html);

        if (playMatch != null && playMatch.group(1) != null) {
          final rawStream = playMatch.group(1)!;
          final cleanStream = rawStream.replaceAll(r'\u0026', '&').replaceAll(r'\/', '/');
          if (cleanStream.startsWith('http')) {
            final id = '${DateTime.now().millisecondsSinceEpoch}';
            return ResolvedSocialVideo(
              directDownloadUrl: cleanStream,
              title: 'TikTok Video',
              suggestedFileName: 'tiktok_$id.mp4',
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }

  ResolvedSocialVideo? _parseTikWmResponse(dynamic rawData) {
    if (rawData == null) return null;
    final dynamic raw = rawData is String ? jsonDecode(rawData) : rawData;
    if (raw is Map && raw['code'] == 0 && raw['data'] != null) {
      final data = raw['data'] as Map;
      final directUrl = data['hdplay'] ?? data['play'] ?? data['wmplay'];

      if (directUrl != null && directUrl.toString().isNotEmpty) {
        final id = data['id'] ?? DateTime.now().millisecondsSinceEpoch;
        final rawTitle = (data['title'] as String?)?.trim();
        final author = data['author'] is Map
            ? (data['author']['nickname'] ?? data['author']['unique_id'])
            : null;

        final title = (rawTitle != null && rawTitle.isNotEmpty)
            ? rawTitle
            : (author != null ? 'TikTok by $author' : 'TikTok Video');

        return ResolvedSocialVideo(
          directDownloadUrl: directUrl.toString(),
          title: title,
          author: author?.toString(),
          coverUrl: data['cover']?.toString(),
          durationSeconds: data['duration'] is int ? data['duration'] : 0,
          sizeBytes: data['size'] is int ? data['size'] : 0,
          suggestedFileName: 'tiktok_$id.mp4',
        );
      }
    }
    return null;
  }

  // ===========================================================================
  // INSTAGRAM HIGH-SPEED CONCURRENT RESOLVER
  // ===========================================================================
  Future<ResolvedSocialVideo?> _resolveInstagramVideo(String cleanUrl) async {
    final shortcode = _extractInstagramShortcode(cleanUrl);
    final targetUrl = shortcode != null
        ? 'https://www.instagram.com/reel/$shortcode/'
        : cleanUrl;

    final tasks = <Future<ResolvedSocialVideo?>>[
      _queryInstagramFastDl(targetUrl, shortcode),
      if (shortcode != null) _queryInstagramEmbed(shortcode),
    ];

    return await _raceFirstSuccess(tasks);
  }

  Future<ResolvedSocialVideo?> _queryInstagramFastDl(String targetUrl, String? shortcode) async {
    try {
      final res = await _dio.post(
        'https://fastdl.app/c/',
        data: 'url=${Uri.encodeQueryComponent(targetUrl)}',
        options: Options(
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'User-Agent': _defaultUserAgent,
            'Referer': 'https://fastdl.app/',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );
      if (res.statusCode == 200 && res.data != null) {
        final html = res.data.toString();
        final match = RegExp(r'href="([^"]+)"[^>]*class="[^"]*button--filled[^"]*"').firstMatch(html) ??
            RegExp(r'href="([^"]+)"[^>]*download').firstMatch(html);
        if (match != null && match.group(1) != null) {
          final directUrl = match.group(1)!;
          final code = shortcode ?? '${DateTime.now().millisecondsSinceEpoch}';
          return ResolvedSocialVideo(
            directDownloadUrl: directUrl,
            title: 'Instagram Reel ($code)',
            author: 'Instagram Creator',
            suggestedFileName: 'instagram_$code.mp4',
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<ResolvedSocialVideo?> _queryInstagramEmbed(String shortcode) async {
    try {
      final embedUrl = 'https://www.instagram.com/p/$shortcode/embed/captioned/';
      final embedRes = await _dio.get(
        embedUrl,
        options: Options(
          headers: {
            'User-Agent': _defaultUserAgent,
            'Accept': 'text/html,application/xhtml+xml,application/xml',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );

      if (embedRes.statusCode == 200 && embedRes.data != null) {
        final html = embedRes.data.toString();
        final match = RegExp(r'"video_url"\s*:\s*"([^"]+)"').firstMatch(html);
        if (match != null && match.group(1) != null) {
          final rawVideoUrl = match.group(1)!;
          final cleanVideoUrl = rawVideoUrl
              .replaceAll(r'\u0026', '&')
              .replaceAll(r'\/', '/');

          return ResolvedSocialVideo(
            directDownloadUrl: cleanVideoUrl,
            title: 'Instagram Reel ($shortcode)',
            author: 'Instagram Creator',
            suggestedFileName: 'instagram_reel_$shortcode.mp4',
          );
        }
      }
    } catch (_) {}
    return null;
  }

  // ===========================================================================
  // FACEBOOK RESOLVER
  // ===========================================================================
  Future<ResolvedSocialVideo?> _resolveFacebookVideo(String cleanUrl) async {
    try {
      final res = await _dio.get(
        cleanUrl,
        options: Options(
          headers: {
            'User-Agent':
                'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1',
          },
          sendTimeout: const Duration(milliseconds: 3000),
          receiveTimeout: const Duration(milliseconds: 4000),
        ),
      );

      if (res.statusCode == 200 && res.data != null) {
        final html = res.data.toString();
        final hdMatch = RegExp(r'"playable_url_quality_hd"\s*:\s*"([^"]+)"').firstMatch(html) ??
            RegExp(r'"browser_native_hd_url"\s*:\s*"([^"]+)"').firstMatch(html);
        final sdMatch = RegExp(r'"playable_url"\s*:\s*"([^"]+)"').firstMatch(html) ??
            RegExp(r'"browser_native_sd_url"\s*:\s*"([^"]+)"').firstMatch(html);

        final match = hdMatch ?? sdMatch;
        if (match != null && match.group(1) != null) {
          final rawUrl = match.group(1)!;
          final cleanDirectUrl = rawUrl.replaceAll(r'\u0026', '&').replaceAll(r'\/', '/');
          final id = DateTime.now().millisecondsSinceEpoch;
          return ResolvedSocialVideo(
            directDownloadUrl: cleanDirectUrl,
            title: 'Facebook Video ($id)',
            author: 'Facebook Creator',
            suggestedFileName: 'facebook_$id.mp4',
          );
        }
      }
    } catch (_) {}

    return null;
  }

  static String? _extractInstagramShortcode(String url) {
    final regex = RegExp(
      r'instagram\.com\/(?:[a-zA-Z0-9_\.]+\/)?(?:p|reel|tv|share\/reel)\/([a-zA-Z0-9_-]+)',
      caseSensitive: false,
    );
    final match = regex.firstMatch(url);
    return match?.group(1);
  }
}
