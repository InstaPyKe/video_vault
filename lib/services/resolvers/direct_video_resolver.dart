import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../../utils/validators.dart';
import 'resolution_result.dart';
import 'video_source_resolver.dart';

class DirectVideoResolver implements VideoSourceResolver {
  final Dio _dio;

  DirectVideoResolver({Dio? dio}) : _dio = dio ?? _createDefaultDio();

  static Dio _createDefaultDio() {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 12),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36 VideoVault/1.0',
          'Accept': '*/*',
        },
      ),
    );
    (dio.httpClientAdapter as IOHttpClientAdapter).createHttpClient = () {
      final client = HttpClient();
      client.badCertificateCallback = (cert, host, port) => true;
      return client;
    };
    return dio;
  }

  @override
  bool canHandle(Uri uri) {
    // DirectVideoResolver acts as the default fallback for valid HTTP/HTTPS URLs
    return uri.scheme.toLowerCase() == 'https';
  }

  @override
  Future<ResolutionResult> resolve(Uri uri, {CancelToken? cancelToken}) async {
    final originalUrlStr = uri.toString();
    final fileName = UrlValidator.extractFileNameFromUrl(originalUrlStr);

    try {
      // 1. Perform HEAD pre-flight request
      final headResponse = await _dio.head(
        originalUrlStr,
        cancelToken: cancelToken,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      final contentType =
          headResponse.headers
              .value(Headers.contentTypeHeader)
              ?.toLowerCase() ??
          '';

      // 2. Reject HTML/JSON web pages
      if (contentType.contains('text/html') ||
          contentType.contains('application/json') ||
          contentType.contains('text/plain')) {
        return ResolutionResult.unsupportedOrUnavailable(
          platform: DetectedPlatform.directVideo,
          originalUrl: originalUrlStr,
          canonicalUrl: headResponse.realUri.toString(),
          message:
              'The URL returned a web page ($contentType) instead of a video stream.',
          instructions: 'Please ensure you provide a direct link to an MP4, WebM, or supported video file.',
          manualActionUrl: headResponse.realUri.toString(),
        );
      }

      int sizeBytes = 0;
      final contentLengthStr = headResponse.headers.value(
        Headers.contentLengthHeader,
      );
      if (contentLengthStr != null) {
        sizeBytes = int.tryParse(contentLengthStr) ?? 0;
      }

      // Check if contentType is video or if URL path has video extension
      final hasExt = UrlValidator.hasVideoExtension(uri.path);
      final isVideoMime =
          contentType.startsWith('video/') ||
          (contentType.contains('octet-stream') && hasExt);

      if (!isVideoMime && !hasExt) {
        return ResolutionResult.unsupportedOrUnavailable(
          platform: DetectedPlatform.directVideo,
          originalUrl: originalUrlStr,
          message:
              'The server response content-type ($contentType) is not a recognized video format.',
        );
      }

      final title = UrlValidator.sanitizeFileName(
        fileName,
        defaultExtension: '',
      );

      return ResolutionResult.directVideoFound(
        platform: DetectedPlatform.directVideo,
        originalUrl: originalUrlStr,
        canonicalUrl: headResponse.realUri.toString(),
        directDownloadUrl: headResponse.realUri.toString(),
        title: title,
        sizeBytes: sizeBytes,
        suggestedFileName: fileName,
        message: 'Direct video stream verified and ready to download.',
      );
    } on DioException catch (e) {
      if (cancelToken?.isCancelled ?? false) {
        return ResolutionResult.networkError(
          platform: DetectedPlatform.directVideo,
          originalUrl: originalUrlStr,
          message: 'Download validation was cancelled.',
        );
      }

      final statusCode = e.response?.statusCode;
      if (statusCode == 401 || statusCode == 403) {
        return ResolutionResult.accessRestricted(
          platform: DetectedPlatform.directVideo,
          originalUrl: originalUrlStr,
          message:
              'Access denied (HTTP $statusCode). The video server requires authentication or an authorized token.',
        );
      }
      if (statusCode == 404) {
        return ResolutionResult.unsupportedOrUnavailable(
          platform: DetectedPlatform.directVideo,
          originalUrl: originalUrlStr,
          message:
              'Video not found (404). The file may have been deleted or moved.',
        );
      }

      // If HEAD is not allowed (some servers reject HEAD), but URL path clearly has video extension:
      if (UrlValidator.hasVideoExtension(uri.path)) {
        return ResolutionResult.directVideoFound(
          platform: DetectedPlatform.directVideo,
          originalUrl: originalUrlStr,
          directDownloadUrl: originalUrlStr,
          title: fileName,
          suggestedFileName: fileName,
          message: 'Video file extension recognized.',
        );
      }

      return ResolutionResult.networkError(
        platform: DetectedPlatform.directVideo,
        originalUrl: originalUrlStr,
        message:
            'Could not connect to video server: ${e.message ?? 'Network error'}',
      );
    } catch (e) {
      return ResolutionResult.networkError(
        platform: DetectedPlatform.directVideo,
        originalUrl: originalUrlStr,
        message: 'Error verifying direct video: $e',
      );
    }
  }
}
