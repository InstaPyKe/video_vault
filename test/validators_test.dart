import 'package:flutter_test/flutter_test.dart';
import 'package:video_vault/utils/validators.dart';

void main() {
  group('UrlValidator.validateVideoUrl', () {
    test('accepts valid HTTPS video URL', () {
      final res = UrlValidator.validateVideoUrl(
        'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
      );
      expect(res.isValid, isTrue);
      expect(res.errorMessage, isNull);
      expect(res.suggestedFileName, 'BigBuckBunny.mp4');
    });

    test('accepts valid HTTPS WebM video URL', () {
      final res = UrlValidator.validateVideoUrl(
        'https://filesamples.com/samples/video/webm/sample_640x360.webm',
      );
      expect(res.isValid, isTrue);
      expect(res.suggestedFileName, 'sample_640x360.webm');
    });

    test('rejects insecure HTTP URLs', () {
      final res = UrlValidator.validateVideoUrl('http://example.com/video.mp4');
      expect(res.isValid, isFalse);
      expect(
        res.errorMessage,
        contains('Only secure HTTPS URLs are supported'),
      );
    });

    test('rejects empty or whitespace URLs', () {
      final res = UrlValidator.validateVideoUrl('   ');
      expect(res.isValid, isFalse);
      expect(res.errorMessage, contains('Please enter or paste a video URL'));
    });

    test('rejects private network IPs and localhost (SSRF protection)', () {
      final localhostRes = UrlValidator.validateVideoUrl(
        'https://localhost/video.mp4',
      );
      expect(localhostRes.isValid, isFalse);
      expect(localhostRes.errorMessage, contains('local or private network'));

      final ipLoopback = UrlValidator.validateVideoUrl(
        'https://127.0.0.1/video.mp4',
      );
      expect(ipLoopback.isValid, isFalse);

      final ipPrivate10 = UrlValidator.validateVideoUrl(
        'https://10.0.1.5/video.mp4',
      );
      expect(ipPrivate10.isValid, isFalse);

      final ipPrivate192 = UrlValidator.validateVideoUrl(
        'https://192.168.1.100/video.mp4',
      );
      expect(ipPrivate192.isValid, isFalse);
    });

    test('rejects prohibited platforms like YouTube and Netflix', () {
      final ytRes = UrlValidator.validateVideoUrl(
        'https://www.youtube.com/watch?v=12345',
      );
      expect(ytRes.isValid, isFalse);
      expect(
        ytRes.errorMessage,
        contains('Streaming platforms like YouTube and Netflix'),
      );

      final youtuBeRes = UrlValidator.validateVideoUrl(
        'https://youtu.be/12345',
      );
      expect(youtuBeRes.isValid, isFalse);

      final netflixRes = UrlValidator.validateVideoUrl(
        'https://netflix.com/watch/12345',
      );
      expect(netflixRes.isValid, isFalse);
    });

    test('extracts TikTok video URL from TikTok Lite share snippet', () {
      const shareText =
          'https://vm.tiktok.com/ZSbwuBGtw/ This post is shared via TikTok Lite. Download TikTok Lite to enjoy more posts: https://www.tiktok.com/tiktoklite';
      final extracted = UrlValidator.extractVideoUrl(shareText);
      expect(extracted, 'https://vm.tiktok.com/ZSbwuBGtw/');
      expect(UrlValidator.isSocialVideoUrl(extracted), isTrue);

      final validation = UrlValidator.validateVideoUrl(shareText);
      expect(validation.isValid, isTrue);
    });

    test('extracts and validates Instagram reel URL from share text', () {
      const shareText =
          'Watch this reel on Instagram: https://www.instagram.com/reel/C7-q7G5vdP1/?igsh=MWQ0YnZ3eQ==';
      final extracted = UrlValidator.extractVideoUrl(shareText);
      expect(
        extracted,
        'https://www.instagram.com/reel/C7-q7G5vdP1/?igsh=MWQ0YnZ3eQ==',
      );
      expect(UrlValidator.isSocialVideoUrl(extracted), isTrue);

      final validation = UrlValidator.validateVideoUrl(shareText);
      expect(validation.isValid, isTrue);
    });

    test('extracts and validates Facebook video URL from share text', () {
      const shareText =
          'Watch this video on Facebook: https://www.facebook.com/watch/?v=10153231379946729';
      final extracted = UrlValidator.extractVideoUrl(shareText);
      expect(
        extracted,
        'https://www.facebook.com/watch/?v=10153231379946729',
      );
      expect(UrlValidator.isSocialVideoUrl(extracted), isTrue);

      final validation = UrlValidator.validateVideoUrl(shareText);
      expect(validation.isValid, isTrue);
      expect(validation.suggestedFileName, 'facebook_video.mp4');
    });

    test('validates and extracts Scoopz video share URL', () {
      const scoopzUrl =
          'https://scoopzapp.com/n/171Dbtxn?ctype=native_video&nid=4377851853466&s=a7&pd=0LGuLEHj&hl=en_US&send_time=1792913934&actBtn=videos';
      expect(UrlValidator.isScoopzUrl(scoopzUrl), isTrue);
      expect(UrlValidator.isPlatformVideoUrl(scoopzUrl), isTrue);

      final validation = UrlValidator.validateVideoUrl(scoopzUrl);
      expect(validation.isValid, isTrue);
      expect(validation.suggestedFileName, 'scoopz_video.mp4');

      const shareText = 'Check out this video on Scoopz: $scoopzUrl';
      final extracted = UrlValidator.extractVideoUrl(shareText);
      expect(extracted, scoopzUrl);
    });

    test('validates and extracts NewsBreak video share URL', () {
      const newsbreakUrl = 'https://share.newsbreak.com/jycn2msx';
      expect(UrlValidator.isNewsBreakUrl(newsbreakUrl), isTrue);
      expect(UrlValidator.isPlatformVideoUrl(newsbreakUrl), isTrue);

      final validation = UrlValidator.validateVideoUrl(newsbreakUrl);
      expect(validation.isValid, isTrue);
      expect(validation.suggestedFileName, 'newsbreak_video.mp4');

      const shareText = 'Shared via NewsBreak: $newsbreakUrl';
      final extracted = UrlValidator.extractVideoUrl(shareText);
      expect(extracted, newsbreakUrl);
    });
  });

  group('UrlValidator.sanitizeFileName', () {
    test('removes directory traversal sequences', () {
      final sanitized = UrlValidator.sanitizeFileName(
        '../../../secret_video.mp4',
      );
      expect(sanitized, isNot(contains('..')));
      expect(sanitized, isNot(contains('/')));
      expect(sanitized, isNot(contains('\\')));
      expect(sanitized.endsWith('.mp4'), isTrue);
    });

    test('removes illegal filesystem characters', () {
      final sanitized = UrlValidator.sanitizeFileName(
        'video:test*file?name<1>.mp4',
      );
      expect(sanitized, isNot(contains(':')));
      expect(sanitized, isNot(contains('*')));
      expect(sanitized, isNot(contains('?')));
      expect(sanitized, isNot(contains('<')));
      expect(sanitized, isNot(contains('>')));
      expect(sanitized.endsWith('.mp4'), isTrue);
    });

    test('appends default extension if missing', () {
      final sanitized = UrlValidator.sanitizeFileName('my_vacation_clip');
      expect(sanitized.endsWith('.mp4'), isTrue);
    });
  });
}
