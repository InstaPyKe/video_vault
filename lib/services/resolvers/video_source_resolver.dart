import 'package:dio/dio.dart';
import 'resolution_result.dart';

abstract class VideoSourceResolver {
  /// Checks whether this resolver can handle the specified URI
  bool canHandle(Uri uri);

  /// Resolves the URL into a structured ResolutionResult
  Future<ResolutionResult> resolve(
    Uri uri, {
    CancelToken? cancelToken,
  });
}
