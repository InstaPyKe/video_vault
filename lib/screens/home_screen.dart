import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/theme.dart';
import '../models/download_task.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../services/resolvers/resolution_result.dart';
import '../services/resolvers/video_resolution_hub.dart';
import '../services/support_service.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/download_progress_card.dart';
import '../widgets/pulsing_status_beacon.dart';
import 'animated_splash_screen.dart';
import 'player_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onNavigateToDownloads;
  final VoidCallback onNavigateToLibrary;

  const HomeScreen({
    super.key,
    required this.onNavigateToDownloads,
    required this.onNavigateToLibrary,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  bool _isCustomTitleVisible = false;
  bool _isSubmitting = false;
  bool _isDetecting = false;
  String? _inlineError;
  String? _resolvingStatus;
  String _selectedFormatTag = 'MP4';
  DetectedPlatform _detectedPlatform = DetectedPlatform.unknown;
  ResolutionResult? _resolutionResult;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  // Curated test sample videos, including real-world Scoopz & NewsBreak test links
  final List<Map<String, String>> _sampleVideos = [
    {
      'title': 'Scoopz Viral Video',
      'url':
          'https://scoopzapp.com/n/171Dbtxn?ctype=native_video&nid=4377851853466&s=a7&pd=0LGuLEHj&hl=en_US&send_time=1792913934&actBtn=videos',
      'format': 'MP4',
      'size': '~1.3 MB',
      'tag': 'Scoopz',
    },
    {
      'title': 'NewsBreak Trending Clip',
      'url': 'https://share.newsbreak.com/jycn2msx',
      'format': 'MP4',
      'size': '~1.7 MB',
      'tag': 'NewsBreak',
    },
    {
      'title': 'Big Buck Bunny (1080p)',
      'url':
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
      'format': 'MP4',
      'size': '~15.8 MB',
      'tag': 'Animation',
    },
    {
      'title': 'Sintel Movie Trailer',
      'url':
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
      'format': 'MP4',
      'size': '~5.2 MB',
      'tag': 'Cinema',
    },
    {
      'title': 'For Bigger Blazes',
      'url':
          'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
      'format': 'MP4',
      'size': '~10.4 MB',
      'tag': 'Nature',
    },
    {
      'title': 'Sample WebM Stream',
      'url': 'https://filesamples.com/samples/video/webm/sample_640x360.webm',
      'format': 'WEBM',
      'size': '~2.1 MB',
      'tag': 'Demo',
    },
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.98, end: 1.02).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _urlController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      final rawText = data.text!.trim();
      final extracted = UrlValidator.extractVideoUrl(rawText);
      final clean = extracted.isNotEmpty ? extracted : rawText;
      setState(() {
        _urlController.text = clean;
        _inlineError = null;
        _resolutionResult = null;
      });
      _validateInput(clean);
      // Immediately trigger high-speed inspection on paste
      _handleDetectVideo();
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Clipboard is empty or contains no valid text.'),
          ),
        );
      }
    }
  }

  void _validateInput(String text) {
    if (text.trim().isEmpty) {
      setState(() {
        _inlineError = null;
        _detectedPlatform = DetectedPlatform.unknown;
        _resolutionResult = null;
      });
      return;
    }

    final targetUrl = UrlValidator.extractVideoUrl(text);
    final result = UrlValidator.validateVideoUrl(targetUrl);
    final platform = VideoResolutionHub.instance.detectPlatform(targetUrl);

    setState(() {
      _inlineError = result.isValid ? null : result.errorMessage;
      _detectedPlatform = platform;
      if (_resolutionResult != null &&
          _resolutionResult!.originalUrl != targetUrl) {
        _resolutionResult = null;
      }
    });
  }

  void _applySampleVideo(Map<String, String> sample) {
    final sampleUrl = sample['url']!;
    final platform = VideoResolutionHub.instance.detectPlatform(sampleUrl);

    setState(() {
      _urlController.text = sampleUrl;
      _titleController.text = sample['title']!;
      _isCustomTitleVisible = true;
      _selectedFormatTag = sample['format']!;
      _inlineError = null;
      _detectedPlatform = platform;
      _resolutionResult = null;
    });

    _handleDetectVideo();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppTheme.accent,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text('Loaded sample: "${sample['title']}"'),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleDetectVideo({bool forceRefresh = false}) async {
    final rawInput = _urlController.text.trim();
    if (rawInput.isEmpty) {
      setState(() {
        _inlineError = 'Please enter or paste a video link first.';
      });
      return;
    }

    final targetUrl = UrlValidator.extractVideoUrl(rawInput);
    if (!forceRefresh &&
        _resolutionResult != null &&
        _resolutionResult!.originalUrl == targetUrl &&
        _resolutionResult!.isDownloadable) {
      return;
    }

    final validation = UrlValidator.validateVideoUrl(targetUrl);
    if (!validation.isValid) {
      setState(() {
        _inlineError = validation.errorMessage;
      });
      return;
    }

    final detected = VideoResolutionHub.instance.detectPlatform(targetUrl);
    setState(() {
      _isDetecting = true;
      _inlineError = null;
      _detectedPlatform = detected;
      _resolvingStatus = 'Inspecting ${detected.name.toUpperCase()} video source...';
    });

    try {
      final result = await VideoResolutionHub.instance.resolve(targetUrl);
      if (mounted) {
        setState(() {
          _resolutionResult = result;
          _detectedPlatform = result.platform;
          if (result.isDownloadable &&
              result.title != null &&
              _titleController.text.trim().isEmpty) {
            _titleController.text = result.title!;
            _isCustomTitleVisible = true;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _inlineError = 'Error during detection: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDetecting = false;
          _resolvingStatus = null;
        });
      }
    }
  }

  Future<void> _handleStartDownload() async {
    final rawInput = _urlController.text.trim();
    if (rawInput.isEmpty) {
      setState(() {
        _inlineError = 'Please enter or paste a video link.';
      });
      return;
    }

    final targetUrl = UrlValidator.extractVideoUrl(rawInput);
    final validation = UrlValidator.validateVideoUrl(targetUrl);
    if (!validation.isValid) {
      setState(() {
        _inlineError = validation.errorMessage;
      });
      return;
    }

    // Step 1: If not yet detected or URL changed, resolve first
    if (_resolutionResult == null ||
        _resolutionResult!.originalUrl != targetUrl) {
      await _handleDetectVideo();
    }

    final currentResult = _resolutionResult;
    if (currentResult == null) return;

    // Step 2: If the video was not downloadable on first check, attempt resolution again
    if (!currentResult.isDownloadable) {
      await _handleDetectVideo();
      if (_resolutionResult == null || !_resolutionResult!.isDownloadable) {
        setState(() {
          _inlineError = _resolutionResult?.message ??
              'Unable to extract downloadable video stream. Please verify the link is public.';
        });
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
      _inlineError = null;
      _resolvingStatus = 'Starting download...';
    });

    if (!mounted) return;

    try {
      final downloadProvider = Provider.of<DownloadProvider>(
        context,
        listen: false,
      );
      final downloadUrl = currentResult.directDownloadUrl!;
      final customTitle = _titleController.text.trim().isNotEmpty
          ? _titleController.text.trim()
          : currentResult.title;

      await downloadProvider.startDownload(
        downloadUrl,
        customTitle: customTitle,
        knownTotalBytes: currentResult.sizeBytes > 0
            ? currentResult.sizeBytes
            : null,
      );

      if (mounted) {
        _urlController.clear();
        _titleController.clear();
        setState(() {
          _isCustomTitleVisible = false;
          _resolutionResult = null;
          _detectedPlatform = DetectedPlatform.unknown;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.surfaceLight,
            content: const Row(
              children: [
                Icon(
                  Icons.downloading_rounded,
                  color: AppTheme.accent,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Download initiated! Check progress below.',
                    style: TextStyle(color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: 'VIEW QUEUE',
              textColor: AppTheme.accentCyan,
              onPressed: widget.onNavigateToDownloads,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _inlineError = e.toString().replaceFirst(
            RegExp(r'^Exception:\s*'),
            '',
          );
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _resolvingStatus = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloadProvider = Provider.of<DownloadProvider>(context);
    final libraryProvider = Provider.of<LibraryProvider>(context);
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final activeTask = downloadProvider.mostRecentActiveTask;
    final recentVideos = libraryProvider.videos.take(3).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentCyan.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/app_logo.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'VIDEO VAULT STUDIO',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.4),
                ),
              ),
              child: const Icon(
                Icons.chat_bubble_rounded,
                color: Color(0xFF10B981),
                size: 18,
              ),
            ),
            tooltip: 'Chat With Us: 0758716026',
            onPressed: () => SupportService.instance.showChatBottomSheet(context),
          ),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLight,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: const Icon(
                Icons.wallpaper_rounded,
                color: AppTheme.accentCyan,
                size: 18,
              ),
            ),
            tooltip: 'Live Wallpaper Start Screen',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const AnimatedSplashScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLight,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: const Icon(
                Icons.folder_special_rounded,
                color: AppTheme.primaryLight,
                size: 18,
              ),
            ),
            tooltip: 'View Library',
            onPressed: widget.onNavigateToLibrary,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),

                  // Section 1: Hero Presentation Header (Clean, bold, large typography)
                  _buildHeroPresentationCard(),

                  const SizedBox(height: 20),

                  // Section 2: Interactive Video Source Input Section
                  _buildInputCard(),

                  // Section 3: Active Download in Progress (if any)
                  if (activeTask != null) ...[
                    const SizedBox(height: 22),
                    _buildActiveDownloadSection(activeTask, downloadProvider),
                  ],

                  const SizedBox(height: 24),

                  // Section 4: One-Tap Quick Test Sample Videos
                  _buildQuickSamplesSection(),

                  const SizedBox(height: 24),

                  // Section 5: Live Device Storage & Vault Insight Meter
                  _buildStorageInsightCard(settingsProvider),

                  // Section 6: Recent Library Videos (if any)
                  if (recentVideos.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _buildRecentDownloadsSection(recentVideos),
                  ],

                  // Section 7: Clean, Simple Footer without Banners or Word Clutter
                  _buildSimpleFooter(context, settingsProvider),
                ],
              ),
            ),
          ),

          // Bottom AdMob Banner
          const AdBannerWidget(),
        ],
      ),
    );
  }

  Widget _buildHeroPresentationCard() {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'Download Any Video',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: AppTheme.textPrimary,
              letterSpacing: -0.6,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Scoopz, NewsBreak, TikTok, Instagram & Direct Streams',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.accentCyan,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformBadge(DetectedPlatform platform) {
    Color badgeColor;
    IconData badgeIcon;
    String badgeText;

    switch (platform) {
      case DetectedPlatform.scoopz:
        badgeColor = const Color(0xFFFF6B00);
        badgeIcon = Icons.bolt_rounded;
        badgeText = 'SCOOPZ';
        break;
      case DetectedPlatform.newsBreak:
        badgeColor = const Color(0xFFE50914);
        badgeIcon = Icons.newspaper_rounded;
        badgeText = 'NEWSBREAK';
        break;
      case DetectedPlatform.directVideo:
        badgeColor = AppTheme.accentCyan;
        badgeIcon = Icons.videocam_rounded;
        badgeText = 'DIRECT STREAM';
        break;
      case DetectedPlatform.tikTok:
        badgeColor = const Color(0xFF00F2FE);
        badgeIcon = Icons.music_note_rounded;
        badgeText = 'TIKTOK';
        break;
      case DetectedPlatform.instagram:
        badgeColor = const Color(0xFFE1306C);
        badgeIcon = Icons.camera_alt_rounded;
        badgeText = 'INSTAGRAM';
        break;
      case DetectedPlatform.facebook:
        badgeColor = const Color(0xFF1877F2);
        badgeIcon = Icons.thumb_up_rounded;
        badgeText = 'FACEBOOK';
        break;
      case DetectedPlatform.unknown:
        badgeColor = AppTheme.textMuted;
        badgeIcon = Icons.link_rounded;
        badgeText = 'VIDEO LINK';
        break;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(badgeIcon, size: 14, color: badgeColor),
          const SizedBox(width: 6),
          Text(
            badgeText,
            style: TextStyle(
              color: badgeColor,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputCard() {
    final result = _resolutionResult;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderMedium, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Title and Platform Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: const [
                  Icon(Icons.link_rounded, color: AppTheme.primary, size: 24),
                  SizedBox(width: 10),
                  Text(
                    'Video Source',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              _buildPlatformBadge(_detectedPlatform),
            ],
          ),
          const SizedBox(height: 14),

          // URL TextField with integrated clear button
          TextField(
            controller: _urlController,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onChanged: _validateInput,
            decoration: InputDecoration(
              hintText:
                  'Paste Scoopz, NewsBreak, TikTok, Instagram or direct link...',
              hintStyle: const TextStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 18,
              ),
              prefixIcon: const Icon(
                Icons.travel_explore_rounded,
                color: AppTheme.textSecondary,
                size: 22,
              ),
              suffixIcon: _urlController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 20),
                      color: AppTheme.textMuted,
                      onPressed: () {
                        setState(() {
                          _urlController.clear();
                          _inlineError = null;
                          _resolutionResult = null;
                          _detectedPlatform = DetectedPlatform.unknown;
                        });
                      },
                    )
                  : null,
            ),
          ),

          const SizedBox(height: 12),

          // Action Buttons: Paste Link & Detect Video
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_rounded, size: 16),
                  label: const Text('Paste Link'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    backgroundColor: AppTheme.surfaceLight,
                    side: const BorderSide(color: AppTheme.borderSubtle),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_isDetecting || _isSubmitting)
                      ? null
                      : _handleDetectVideo,
                  icon: _isDetecting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Icon(Icons.radar_rounded, size: 18),
                  label: Text(_isDetecting ? 'Detecting...' : 'Detect Video'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.surfaceLight,
                    foregroundColor: AppTheme.accentCyan,
                    side: const BorderSide(
                      color: AppTheme.accentCyan,
                      width: 1.2,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Detecting Status Banner
          if (_isDetecting) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.accentCyan.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.accentCyan.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.accentCyan,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _resolvingStatus ?? 'Detecting video stream...',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.accentCyan,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Validating source, following redirects, and inspecting headers...',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Resolution Result Cards (Verified Video, Manual Action, or Error)
          if (result != null && !_isDetecting) ...[
            const SizedBox(height: 16),
            _buildResolutionResultCard(result),
          ],

          // Custom Title option toggle
          const SizedBox(height: 12),
          InkWell(
            onTap: () {
              setState(() {
                _isCustomTitleVisible = !_isCustomTitleVisible;
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _isCustomTitleVisible
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isCustomTitleVisible
                        ? 'Hide custom title'
                        : 'Set custom title (optional)',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_isCustomTitleVisible) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: 'e.g. My Saved Video',
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textMuted,
                ),
                prefixIcon: Icon(
                  Icons.edit_note_rounded,
                  color: AppTheme.textSecondary,
                  size: 22,
                ),
              ),
            ),
          ],

          // Inline Error Message if invalid
          if (_inlineError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppTheme.error,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _inlineError!,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFFFF9BB0),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Supported Format Selector Chips
          Row(
            children: [
              const Text(
                'Format:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ['MP4', 'WEBM', 'MOV', 'MKV'].map((format) {
                    final isSelected = _selectedFormatTag == format;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedFormatTag = format;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppTheme.primary.withValues(alpha: 0.2)
                              : AppTheme.surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? AppTheme.primary
                                : AppTheme.borderSubtle,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Text(
                          format,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: isSelected
                                ? AppTheme.primaryLight
                                : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          // Primary Action Button: "Download Video Now"
          ScaleTransition(
            scale: _isSubmitting
                ? _pulseAnimation
                : const AlwaysStoppedAnimation(1.0),
            child: Container(
              width: double.infinity,
              height: 58,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: AppTheme.primaryGradient,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.45),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: (_isSubmitting || _isDetecting)
                    ? null
                    : _handleStartDownload,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 24),
                label: Text(
                  _isSubmitting
                      ? (_resolvingStatus ?? 'Starting Download...')
                      : (result != null && result.isDownloadable
                          ? 'Download Video Now'
                          : 'Download Video Now'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
          ),
          if (result != null && !result.isDownloadable && result.manualActionUrl != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                final target = result.manualActionUrl ?? result.originalUrl;
                SupportService.instance.launchExternalUrl(target);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.accentCyan,
                side: const BorderSide(color: AppTheme.borderMedium),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.open_in_browser_rounded, size: 18),
              label: Text('Open in ${result.platformDisplayName}'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResolutionResultCard(ResolutionResult result) {
    if (result.isDownloadable) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0F291E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF10B981), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10B981).withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF10B981),
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'VERIFIED DIRECT VIDEO FOUND',
                      style: TextStyle(
                        color: Color(0xFF10B981),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    result.platformDisplayName.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (result.coverUrl != null &&
                    result.coverUrl!.startsWith('http'))
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 58,
                      height: 58,
                      color: Colors.black45,
                      child: Image.network(
                        result.coverUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const Icon(
                          Icons.play_circle_fill_rounded,
                          color: AppTheme.accentCyan,
                          size: 32,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.videocam_rounded,
                      color: AppTheme.accentCyan,
                      size: 30,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.title ?? 'Video Available',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          if (result.author != null &&
                              result.author!.isNotEmpty)
                            Text(
                              'By ${result.author}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (result.sizeBytes > 0)
                            Text(
                              Formatters.formatBytes(result.sizeBytes),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.accentCyan,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (result.durationSeconds > 0)
                            Text(
                              Formatters.formatDuration(
                                Duration(seconds: result.durationSeconds),
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.white60,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (result.requiresManualAction) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF2E2008),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF59E0B), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFF59E0B),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '${result.platformDisplayName.toUpperCase()} • MANUAL ACTION REQUIRED',
                  style: const TextStyle(
                    color: Color(0xFFF59E0B),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              result.message ??
                  'No direct downloadable media stream could be extracted.',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            if (result.instructions != null) ...[
              const SizedBox(height: 6),
              Text(
                result.instructions!,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFFE2D6C0),
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () {
                final target =
                    result.manualActionUrl ?? result.originalUrl;
                SupportService.instance.launchExternalUrl(target);
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: Text('Open in ${result.platformDisplayName}'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFF59E0B),
                side: const BorderSide(color: Color(0xFFF59E0B)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Fallback: Error or Unavailable
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.error.withValues(alpha: 0.4),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppTheme.error,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                result.statusBadgeLabel,
                style: const TextStyle(
                  color: AppTheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            result.message ?? 'Video could not be resolved.',
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFFFF9BB0),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _handleDetectVideo,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry Detection'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppTheme.borderMedium),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (result.manualActionUrl != null ||
                  result.originalUrl.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    final target =
                        result.manualActionUrl ?? result.originalUrl;
                    SupportService.instance.launchExternalUrl(target);
                  },
                  icon: const Icon(Icons.open_in_browser_rounded, size: 16),
                  label: const Text('Open Link'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.accentCyan,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActiveDownloadSection(
    DownloadTask activeTask,
    DownloadProvider provider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: const [
                PulsingStatusBeacon(
                  label: 'DOWNLOADING NOW',
                  dotColor: AppTheme.accentCyan,
                ),
              ],
            ),
            TextButton(
              onPressed: widget.onNavigateToDownloads,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.accentCyan,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text(
                'View Queue',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        DownloadProgressCard(
          task: activeTask,
          onCancel: () => provider.cancelDownload(activeTask.id),
          onTap: widget.onNavigateToDownloads,
        ),
      ],
    );
  }

  Widget _buildQuickSamplesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accentCyan.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.play_circle_outline_rounded,
                color: AppTheme.accentCyan,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Quick Test Samples',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Tap a sample to test:',
          style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 115,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _sampleVideos.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final sample = _sampleVideos[index];
              return InkWell(
                onTap: () => _applySampleVideo(sample),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 235,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderSubtle),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              sample['format']!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.accent,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            sample['size']!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        sample['title']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Row(
                        children: const [
                          Icon(
                            Icons.touch_app_rounded,
                            size: 14,
                            color: AppTheme.primaryLight,
                          ),
                          SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Tap to load link',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStorageInsightCard(SettingsProvider settingsProvider) {
    final freeBytes = settingsProvider.freeStorageBytes;
    final vaultBytes = settingsProvider.vaultStorageBytes;
    final totalAssumed = freeBytes + vaultBytes;
    final vaultRatio = totalAssumed > 0 ? (vaultBytes / totalAssumed) : 0.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.pie_chart_rounded,
                  color: AppTheme.primaryLight,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Device Storage',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20),
                color: AppTheme.textMuted,
                tooltip: 'Refresh Storage',
                onPressed: () => settingsProvider.refreshStats(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Storage Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: LinearProgressIndicator(
                value: (vaultRatio + 0.05).clamp(0.05, 1.0),
                backgroundColor: AppTheme.surfaceLight,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Free Space',
                    style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    Formatters.formatBytes(freeBytes),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.accent,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Vault Videos',
                    style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    Formatters.formatBytes(vaultBytes),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryLight,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentDownloadsSection(List<dynamic> videos) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recent Saved Videos',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            TextButton(
              onPressed: widget.onNavigateToLibrary,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryLight,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text(
                'View Library',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: videos.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final video = videos[index];
            return InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => PlayerScreen(video: video),
                  ),
                );
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            video.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${Formatters.formatBytes(video.fileSize)} • ${Formatters.formatDateTime(video.createdAt)}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.textSecondary,
                      size: 22,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSimpleFooter(BuildContext context, SettingsProvider settings) {
    return Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 20),
      child: Center(
        child: Column(
          children: [
            const Text(
              'VIDEO VAULT STUDIO',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 12),

            // Prominent "Chat With Us" support pill
            InkWell(
              onTap: () => SupportService.instance.showChatBottomSheet(context),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.chat_rounded,
                      size: 16,
                      color: Color(0xFF10B981),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Chat With Us • 0758716026',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10B981),
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () async {
                    await settings.clearTempFiles();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Cache cleared successfully.'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  icon: const Icon(
                    Icons.cleaning_services_rounded,
                    size: 16,
                    color: AppTheme.textMuted,
                  ),
                  label: const Text(
                    'Clear Cache',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _showPrivacyDialog(context),
                  icon: const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: AppTheme.textMuted,
                  ),
                  label: const Text(
                    'Privacy',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Privacy & Security'),
        content: const Text(
          'VideoVault Studio stores your videos and library 100% on your local device. No external servers or telemetry are used.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}
