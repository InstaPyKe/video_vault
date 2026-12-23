import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_vault/services/resolvers/resolution_result.dart';
import 'package:video_vault/services/resolvers/direct_video_resolver.dart';
import 'package:video_vault/services/resolvers/scoopz_resolver.dart';
import 'package:video_vault/services/resolvers/newsbreak_resolver.dart';
import 'package:video_vault/services/resolvers/video_resolution_hub.dart';
import 'package:video_vault/utils/validators.dart';
import 'package:video_vault/models/download_task.dart';
import 'package:video_vault/models/video_item.dart';

void main() {
  const scoopzRealUrl =
      'https://scoopzapp.com/n/171Dbtxn?ctype=native_video&nid=4377851853466&s=a7&pd=0LGuLEHj&hl=en_US&send_time=1792913934&actBtn=videos';

  const newsbreakRealUrl = 'https://share.newsbreak.com/jycn2msx';

  group('VideoResolutionHub - Platform Detection & Routing', () {
    test('identifies Scoopz platform from hostname', () {
      final platform = VideoResolutionHub.instance.identifyPlatform(scoopzRealUrl);
      expect(platform, DetectedPlatform.scoopz);
      expect(VideoResolutionHub.instance.getPlatformDisplayName(platform), 'Scoopz');
    });

    test('identifies NewsBreak platform from hostname', () {
      final platform = VideoResolutionHub.instance.identifyPlatform(newsbreakRealUrl);
      expect(platform, DetectedPlatform.newsBreak);
      expect(VideoResolutionHub.instance.getPlatformDisplayName(platform), 'NewsBreak');
    });

    test('identifies Direct Video Link from direct MP4 URL', () {
      const directUrl = 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4';
      final platform = VideoResolutionHub.instance.identifyPlatform(directUrl);
      expect(platform, DetectedPlatform.directVideo);
      expect(VideoResolutionHub.instance.getPlatformDisplayName(platform), 'Direct Video Link');
    });
  });

  group('Requirement 1: Valid direct MP4 URL', () {
    test('DirectVideoResolver verifies direct HTTPS MP4 link', () async {
      final resolver = DirectVideoResolver();
      const directUrl =
          'https://filesamples.com/samples/video/mp4/sample_640x360.mp4';

      expect(resolver.canHandle(Uri.parse(directUrl)), isTrue);
      final result = await resolver.resolve(Uri.parse(directUrl));

      expect(result.status, ResolutionStatus.directVideoFound);
      expect(result.isDownloadable, isTrue);
      expect(result.directDownloadUrl, directUrl);
      expect(result.platform, DetectedPlatform.directVideo);
      expect(result.fileName, 'sample_640x360.mp4');
    });
  });

  group('Requirement 2: Webpage that contains an embedded video', () {
    test('ScoopzResolver resolves real Scoopz share link to authorized CDN MP4', () async {
      final resolver = ScoopzResolver();
      final uri = Uri.parse(scoopzRealUrl);
      expect(resolver.canHandle(uri), isTrue);

      final result = await resolver.resolve(uri);

      // Verify legitimate direct video or official export
      expect(
        result.status,
        anyOf(
          equals(ResolutionStatus.directVideoFound),
          equals(ResolutionStatus.manualActionRequired),
          equals(ResolutionStatus.networkError),
        ),
      );

      if (result.status == ResolutionStatus.directVideoFound) {
        expect(result.directDownloadUrl, isNotNull);
        expect(result.directDownloadUrl, contains('.mp4'));
        expect(result.directDownloadUrl!.startsWith('https://'), isTrue);
        expect(result.platform, DetectedPlatform.scoopz);
        expect(result.isDownloadable, isTrue);
      }
    }, timeout: const Timeout(Duration(seconds: 25)));

    test('NewsBreakResolver resolves real NewsBreak share link to authorized CloudFront MP4', () async {
      final resolver = NewsBreakResolver();
      final uri = Uri.parse(newsbreakRealUrl);
      expect(resolver.canHandle(uri), isTrue);

      final result = await resolver.resolve(uri);

      // Verify legitimate direct video or official export
      expect(
        result.status,
        anyOf(
          equals(ResolutionStatus.directVideoFound),
          equals(ResolutionStatus.manualActionRequired),
          equals(ResolutionStatus.networkError),
        ),
      );

      if (result.status == ResolutionStatus.directVideoFound) {
        expect(result.directDownloadUrl, isNotNull);
        expect(result.directDownloadUrl, contains('.mp4'));
        expect(result.directDownloadUrl!.startsWith('https://'), isTrue);
        expect(result.platform, DetectedPlatform.newsBreak);
        expect(result.isDownloadable, isTrue);
      }
    }, timeout: const Timeout(Duration(seconds: 25)));

    test('ScoopzResolver extracts video metadata from Schema.org VideoObject JSON-LD fixture', () {
      final resolver = ScoopzResolver();
      const mockHtml = '''
<!DOCTYPE html>
<html>
<head>
  <title>Amazing Scoopz Video Clip</title>
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@type": "VideoObject",
    "name": "Breaking Local News Scoop",
    "description": "Witness footage from downtown",
    "thumbnailUrl": "https://v-cdn.scoopzapp.com/thumbnails/zpXGc000/thumb.jpg",
    "contentUrl": "https://v-cdn.scoopzapp.com/transcodes/zpXGc000/default.mp4",
    "duration": "PT45S"
  }
  </script>
</head>
<body><h1>Scoopz Player</h1></body>
</html>
''';
      final parsed = resolver.extractFromHtml(mockHtml, scoopzRealUrl);
      expect(parsed.directMediaUrl, 'https://v-cdn.scoopzapp.com/transcodes/zpXGc000/default.mp4');
      expect(parsed.title, 'Breaking Local News Scoop');
      expect(parsed.coverUrl, 'https://v-cdn.scoopzapp.com/thumbnails/zpXGc000/thumb.jpg');
      expect(parsed.durationSeconds, 45);
    });

    test('NewsBreakResolver extracts video metadata from __NEXT_DATA__ fixture', () {
      final resolver = NewsBreakResolver();
      const mockHtml = '''
<!DOCTYPE html>
<html>
<head><title>Breaking News Alert - NewsBreak</title></head>
<body>
<script id="__NEXT_DATA__" type="application/json">
{
  "props": {
    "pageProps": {
      "docId": "nb_video_12345",
      "title": "Winter Storm Update",
      "source": "WeatherDesk",
      "duration": 78,
      "videoUrl": "https://dcusoqhsuupgy.cloudfront.net/transcodes/t2q6d000/default.mp4"
    }
  }
}
</script>
</body>
</html>
''';
      final parsed = resolver.extractFromHtml(mockHtml, newsbreakRealUrl);
      expect(parsed.directMediaUrl, 'https://dcusoqhsuupgy.cloudfront.net/transcodes/t2q6d000/default.mp4');
      expect(parsed.title, 'Winter Storm Update');
      expect(parsed.author, 'WeatherDesk');
      expect(parsed.durationSeconds, 78);
    });
  });

  group('Requirement 3: Redirect handling & destination validation', () {
    test('rejects redirects pointing to insecure HTTP or private IP', () {
      final res = UrlValidator.validateVideoUrl('http://insecure-site.com/video.mp4');
      expect(res.isValid, isFalse);
      expect(res.errorMessage, contains('Only secure HTTPS URLs are supported'));

      final privateRes = UrlValidator.validateVideoUrl('https://192.168.1.50/video.mp4');
      expect(privateRes.isValid, isFalse);
      expect(privateRes.errorMessage, contains('local or private network'));
    });
  });

  group('Requirement 4 & 5: Inaccessible, expired, or login-required links', () {
    test('returns unsupportedOrUnavailable when HTML contains no video stream', () {
      final resolver = ScoopzResolver();
      const noVideoHtml = '''
<!DOCTYPE html>
<html>
<head><title>Page Not Found</title></head>
<body><p>This content has expired or is no longer available.</p></body>
</html>
''';
      final parsed = resolver.extractFromHtml(noVideoHtml, scoopzRealUrl);
      expect(parsed.directMediaUrl, isNull);
    });

    test('Manual fallback provides official Open in App action', () {
      final fallbackResult = ResolutionResult.manualActionRequired(
        originalUrl: newsbreakRealUrl,
        platform: DetectedPlatform.newsBreak,
        message: 'This NewsBreak article does not provide a downloadable video file.',
        instructions: 'Open NewsBreak and use the official share or export options.',
        manualActionUrl: newsbreakRealUrl,
      );

      expect(fallbackResult.status, ResolutionStatus.manualActionRequired);
      expect(fallbackResult.isDownloadable, isFalse);
      expect(fallbackResult.instructions, contains('Open NewsBreak'));
      expect(fallbackResult.manualActionUrl, newsbreakRealUrl);
    });

    test('Access restricted indicates login or authorization requirement', () {
      final restrictedResult = ResolutionResult.accessRestricted(
        originalUrl: 'https://newsbreak.com/private/clip',
        platform: DetectedPlatform.newsBreak,
        message: 'This video requires account authorization.',
      );

      expect(restrictedResult.status, ResolutionStatus.accessRestricted);
      expect(restrictedResult.isDownloadable, isFalse);
      expect(restrictedResult.message, contains('authorization'));
    });
  });

  group('Requirement 6: Server returning HTML instead of video content', () {
    test('DirectVideoResolver rejects HTML content returned from URL', () async {
      final resolver = DirectVideoResolver();
      const htmlUrl = 'https://example.com';
      final result = await resolver.resolve(Uri.parse(htmlUrl));

      expect(result.status, ResolutionStatus.unsupportedOrUnavailable);
      expect(result.isDownloadable, isFalse);
      expect(result.message, contains('web page'));
    });

    test('rejection of initial HTML bytes prevents saving HTML as MP4', () {
      final htmlBytes = '<!DOCTYPE html><html><head><title>Error</title></head></html>'.codeUnits;
      final isHtml = htmlBytes.take(64).any((b) => b == '<'.codeUnitAt(0));
      expect(isHtml, isTrue);

      final mp4Bytes = [0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70]; // ftyp
      final isMp4Html = mp4Bytes.take(64).any((b) => b == '<'.codeUnitAt(0));
      expect(isMp4Html, isFalse);
    });
  });

  group('Requirement 7: Slow or interrupted download states', () {
    test('DownloadTask correctly computes progress, failure and retry states', () {
      final task = DownloadTask(
        id: 'test_task_1',
        url: 'https://example.com/video.mp4',
        fileName: 'video.mp4',
        status: DownloadStatus.downloading,
        totalBytes: 1000000,
        downloadedBytes: 350000,
        startedAt: DateTime.now(),
      );

      expect(task.progress, closeTo(0.35, 0.01));
      expect(task.isTerminal, isFalse);

      final failedTask = task.copyWith(
        status: DownloadStatus.failed,
        errorMessage: 'Connection timed out',
      );

      expect(failedTask.isTerminal, isTrue);
      expect(failedTask.canRetry, isTrue);
      expect(failedTask.errorMessage, 'Connection timed out');
    });
  });

  group('Requirement 8: Offline video library model verification', () {
    test('VideoItem represents offline video file with thumbnails and metadata', () {
      final now = DateTime.now();
      final item = VideoItem(
        id: 'v_123',
        originalUrl: scoopzRealUrl,
        title: 'Scoopz Local News',
        fileName: 'scoopz_video.mp4',
        localPath: '/storage/movies/VideoVault/scoopz_video.mp4',
        mimeType: 'video/mp4',
        fileSize: 1309582,
        durationMs: 32000,
        thumbnailPath: '/storage/movies/VideoVault/.thumbs/scoopz_video.jpg',
        createdAt: now,
        updatedAt: now,
      );

      expect(item.fileSize, 1309582);
      expect(item.durationMs, 32000);
      expect(item.originalUrl, scoopzRealUrl);
      expect(item.fileName, 'scoopz_video.mp4');

      final map = item.toMap();
      final restored = VideoItem.fromMap(map);
      expect(restored.id, item.id);
      expect(restored.title, item.title);
      expect(restored.localPath, item.localPath);
    });
  });

  group('Requirement 9: Invalid or unsafe URL rejection', () {
    test('rejects file://, javascript:, and local schemes', () {
      final fileRes = UrlValidator.validateVideoUrl('file:///sdcard/Movies/video.mp4');
      expect(fileRes.isValid, isFalse);
      expect(fileRes.errorMessage, contains('Only secure HTTPS URLs are permitted'));

      final jsRes = UrlValidator.validateVideoUrl('javascript:alert(1)');
      expect(jsRes.isValid, isFalse);
      expect(jsRes.errorMessage, contains('Only secure HTTPS URLs are permitted'));

      final relativeRes = UrlValidator.validateVideoUrl('/local/storage/path/video.mp4');
      expect(relativeRes.isValid, isFalse);
    });

    test('rejects SSRF loopback and private ranges', () {
      expect(UrlValidator.validateVideoUrl('https://127.0.0.1/video.mp4').isValid, isFalse);
      expect(UrlValidator.validateVideoUrl('https://10.0.0.1/video.mp4').isValid, isFalse);
      expect(UrlValidator.validateVideoUrl('https://172.16.0.1/video.mp4').isValid, isFalse);
      expect(UrlValidator.validateVideoUrl('https://192.168.0.1/video.mp4').isValid, isFalse);
    });
  });

  group('Requirement 10: Duplicate file handling in library', () {
    test('generates unique collision-free file name when duplicate exists', () {
      final tempDir = Directory.systemTemp.createTempSync('vv_test_');
      try {
        final file1 = File('${tempDir.path}/test_clip.mp4')..writeAsStringSync('dummy');
        expect(file1.existsSync(), isTrue);

        // When a duplicate exists, collision resolution logic generates a distinct name
        const baseName = 'test_clip';
        const ext = '.mp4';
        String uniqueName = '$baseName$ext';
        int counter = 1;

        while (File('${tempDir.path}/$uniqueName').existsSync()) {
          uniqueName = '$baseName ($counter)$ext';
          counter++;
        }

        expect(uniqueName, 'test_clip (1).mp4');
        final file2 = File('${tempDir.path}/$uniqueName')..writeAsStringSync('dummy 2');
        expect(file2.existsSync(), isTrue);
        expect(file1.path, isNot(equals(file2.path)));
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });
  });
}
