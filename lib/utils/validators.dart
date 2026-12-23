class ValidationResult {
  final bool isValid;
  final String? errorMessage;
  final String? suggestedFileName;

  const ValidationResult({
    required this.isValid,
    this.errorMessage,
    this.suggestedFileName,
  });

  factory ValidationResult.valid([String? suggestedFileName]) {
    return ValidationResult(
      isValid: true,
      suggestedFileName: suggestedFileName,
    );
  }

  factory ValidationResult.invalid(String message) {
    return ValidationResult(isValid: false, errorMessage: message);
  }
}

class UrlValidator {
  static const List<String> supportedExtensions = [
    '.mp4',
    '.webm',
    '.mov',
    '.mkv',
    '.m4v',
    '.3gp',
  ];

  static const List<String> restrictedHosts = [
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'youtu.be',
    'netflix.com',
    'www.netflix.com',
    'vimeo.com',
    'hulu.com',
    'disneyplus.com',
    'twitch.tv',
  ];

  /// Extracts the target video URL from shared clipboard text containing marketing copy.
  /// e.g. "https://vm.tiktok.com/ZSbwuBGtw/ This post is shared via TikTok Lite..." -> "https://vm.tiktok.com/ZSbwuBGtw/"
  static String extractVideoUrl(String rawText) {
    var text = rawText.trim();
    if (text.isEmpty) return '';

    // Clean zero-width chars and trailing punctuation
    text = text.replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '');

    final urlRegex = RegExp(r'https?://[^\s]+');
    final matches = urlRegex
        .allMatches(text)
        .map((m) => m.group(0)!.replaceAll(RegExp(r'[\.,!?;:\)\]\}\>"\s]+$'), ''))
        .toList();

    String selectedUrl = '';

    if (matches.isNotEmpty) {
      if (matches.length == 1) {
        selectedUrl = matches.first;
      } else {
        // Prioritize video paths over secondary app store or landing pages
        for (final match in matches) {
          final lower = match.toLowerCase();
          if (lower.contains('vm.tiktok.com') ||
              lower.contains('vt.tiktok.com') ||
              lower.contains('tiktok.com') ||
              lower.contains('v.douyin.com') ||
              lower.contains('douyin.com') ||
              lower.contains('instagram.com') ||
              lower.contains('facebook.com') ||
              lower.contains('fb.watch') ||
              lower.contains('scoopzapp.com') ||
              lower.contains('thescoopz.com') ||
              lower.contains('newsbreak.com') ||
              lower.contains('newsbreakapp.com') ||
              lower.contains('/video/') ||
              lower.contains('/reel/') ||
              lower.contains('/p/')) {
            selectedUrl = match;
            break;
          }
        }
        if (selectedUrl.isEmpty) {
          selectedUrl = matches.first;
        }
      }
    } else {
      // Check if user pasted a bare domain link without http/https (e.g. "vm.tiktok.com/abc")
      final bareRegex = RegExp(
        r'(?:(?:vm|vt)\.tiktok\.com|tiktok\.com|v\.douyin\.com|instagram\.com|facebook\.com|fb\.watch|scoopzapp\.com|share\.newsbreak\.com)[^\s]*',
        caseSensitive: false,
      );
      final bareMatch = bareRegex.firstMatch(text);
      if (bareMatch != null) {
        selectedUrl = 'https://${bareMatch.group(0)!.replaceAll(RegExp(r'[\.,!?;:\)\]\}\>"\s]+$'), '')}';
      } else {
        selectedUrl = text;
      }
    }

    if (!selectedUrl.contains('://') &&
        !selectedUrl.startsWith('javascript:') &&
        !selectedUrl.startsWith('data:') &&
        !selectedUrl.startsWith('file:') &&
        !selectedUrl.startsWith('about:') &&
        !selectedUrl.startsWith('/')) {
      if (selectedUrl.contains('.')) {
        selectedUrl = 'https://$selectedUrl';
      }
    }

    return selectedUrl;
  }

  /// Checks if a URL is from the Scoopz platform
  static bool isScoopzUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('scoopzapp.com') || lower.contains('thescoopz.com');
  }

  /// Checks if a URL is from the NewsBreak platform
  static bool isNewsBreakUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('newsbreak.com') || lower.contains('newsbreakapp.com');
  }

  /// Checks if a URL is a social link that requires stream resolution (e.g. TikTok, Instagram)
  static bool isSocialVideoUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('tiktok.com') ||
        lower.contains('vm.tiktok.com') ||
        lower.contains('vt.tiktok.com') ||
        lower.contains('douyin.com') ||
        lower.contains('v.douyin.com') ||
        lower.contains('instagram.com') ||
        lower.contains('facebook.com') ||
        lower.contains('fb.watch');
  }

  /// Checks if a URL belongs to any supported specialized video platform
  static bool isPlatformVideoUrl(String url) {
    return isScoopzUrl(url) || isNewsBreakUrl(url) || isSocialVideoUrl(url);
  }

  /// Validates a video download URL according to security, scheme, and format requirements.
  static ValidationResult validateVideoUrl(String rawUrl) {
    final cleaned = extractVideoUrl(rawUrl).trim();
    if (cleaned.isEmpty) {
      return ValidationResult.invalid('Please enter or paste a video URL.');
    }

    Uri uri;
    try {
      uri = Uri.parse(cleaned);
    } catch (_) {
      return ValidationResult.invalid('The URL format is invalid.');
    }

    // Require HTTPS scheme - reject file://, javascript:, http://, etc.
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https') {
      if (scheme == 'http') {
        return ValidationResult.invalid(
          'Only secure HTTPS URLs are supported. Please ensure the link starts with https://',
        );
      }
      return ValidationResult.invalid(
        'The URL scheme "$scheme" is unsupported. Only secure HTTPS URLs are permitted.',
      );
    }

    final host = uri.host.toLowerCase();
    if (host.isEmpty) {
      return ValidationResult.invalid(
        'The URL does not contain a valid server domain.',
      );
    }

    // SSRF / Local network prevention
    if (isPrivateOrLocalHost(host)) {
      return ValidationResult.invalid(
        'Downloading from local or private network addresses is not permitted.',
      );
    }

    // Check restricted streaming platforms (YouTube / Netflix)
    for (final restricted in restrictedHosts) {
      if (host == restricted || host.endsWith('.$restricted')) {
        return ValidationResult.invalid(
          'Streaming platforms like YouTube and Netflix prohibit third-party downloading and are not supported.',
        );
      }
    }

    // Scoopz platform links
    if (isScoopzUrl(cleaned)) {
      return ValidationResult.valid('scoopz_video.mp4');
    }

    // NewsBreak platform links
    if (isNewsBreakUrl(cleaned)) {
      return ValidationResult.valid('newsbreak_video.mp4');
    }

    // If it's a social video (TikTok, Instagram, Facebook), validate as supported social video link
    if (isSocialVideoUrl(cleaned)) {
      final defaultName = cleaned.contains('instagram.com')
          ? 'instagram_reel.mp4'
          : (cleaned.contains('facebook.com') || cleaned.contains('fb.watch'))
          ? 'facebook_video.mp4'
          : 'tiktok_video.mp4';
      return ValidationResult.valid(defaultName);
    }

    // Extract potential filename from path
    final extractedName = extractFileNameFromUrl(cleaned);

    return ValidationResult.valid(extractedName);
  }

  /// Checks if a host is localhost or a private IP range (SSRF guard).
  static bool isPrivateOrLocalHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1') {
      return true;
    }

    // Check IPv4 private subnets
    final ipV4Regex = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');
    final match = ipV4Regex.firstMatch(host);
    if (match != null) {
      final a = int.tryParse(match.group(1)!) ?? 0;
      final b = int.tryParse(match.group(2)!) ?? 0;

      // 10.0.0.0/8
      if (a == 10) return true;
      // 172.16.0.0/12
      if (a == 172 && (b >= 16 && b <= 31)) return true;
      // 192.168.0.0/16
      if (a == 192 && b == 168) return true;
      // 169.254.0.0/16 (link local)
      if (a == 169 && b == 254) return true;
      // 127.0.0.0/8
      if (a == 127) return true;
      // 0.0.0.0
      if (a == 0) return true;
    }

    // IPv6 private ranges (fc00::/7, fe80::/10)
    if (host.startsWith('fc') ||
        host.startsWith('fd') ||
        host.startsWith('fe80:')) {
      return true;
    }

    return false;
  }

  /// Extracts and sanitizes the filename from a URL.
  static String extractFileNameFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.isNotEmpty) {
        final last = segments.last;
        // Decode URI component (e.g. %20 -> space)
        final decoded = Uri.decodeComponent(last);
        final sanitized = sanitizeFileName(decoded);
        if (sanitized.isNotEmpty && hasVideoExtension(sanitized)) {
          return sanitized;
        }
      }
    } catch (_) {}

    // Fallback default filename with timestamp
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return 'video_$timestamp.mp4';
  }

  /// Checks if the filename has a known video extension.
  static bool hasVideoExtension(String fileName) {
    final lower = fileName.toLowerCase();
    return supportedExtensions.any((ext) => lower.endsWith(ext));
  }

  /// Sanitizes a user or URL-provided filename to prevent path traversal and filesystem issues.
  static String sanitizeFileName(
    String input, {
    String defaultExtension = '.mp4',
  }) {
    var cleaned = input.trim();

    // Remove any path separators / directory traversal
    cleaned = cleaned.replaceAll(RegExp(r'[\\/]'), '_');
    cleaned = cleaned.replaceAll('..', '_');

    // Remove illegal filesystem characters: < > : " / \ | ? *
    cleaned = cleaned.replaceAll(RegExp(r'[\<\>\:"/\\\|\?\*]'), '_');

    // Remove non-printable / control characters
    cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');

    // Collapse multiple underscores or spaces
    cleaned = cleaned.replaceAll(RegExp(r'[\s_]+'), '_');

    // Trim dots and underscores from both ends
    cleaned = cleaned.replaceAll(RegExp(r'^[\._]+|[\._]+$'), '');

    if (cleaned.isEmpty) {
      cleaned = 'video_${DateTime.now().millisecondsSinceEpoch}';
    }

    // Limit length to 80 chars before extension
    final dotIndex = cleaned.lastIndexOf('.');
    if (dotIndex != -1 && dotIndex > 0) {
      final namePart = cleaned.substring(0, dotIndex);
      final extPart = cleaned.substring(dotIndex);
      final truncatedName = namePart.length > 70
          ? namePart.substring(0, 70)
          : namePart;
      cleaned = '$truncatedName$extPart';
    } else {
      if (cleaned.length > 70) {
        cleaned = cleaned.substring(0, 70);
      }
      cleaned = '$cleaned$defaultExtension';
    }

    return cleaned;
  }
}
