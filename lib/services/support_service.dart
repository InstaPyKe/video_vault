import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

/// Support and customer care service for Video Vault Studio.
/// Connects users directly to the official support contact via WhatsApp, SMS, or Phone Call.
class SupportService {
  static final SupportService instance = SupportService._internal();
  SupportService._internal();

  /// Official contact number
  static const String rawNumber = '0758716026';
  static const String internationalNumber = '+254758716026';
  static const String displayNumber = '0758716026';

  static const MethodChannel _channel = MethodChannel(
    'com.videovault.app/native',
  );

  /// Launch a URL or intent via the native platform channel.
  Future<bool> _launchIntent(String url) async {
    try {
      if (Platform.isAndroid) {
        final res = await _channel.invokeMethod<bool>('openIntentUrl', {'url': url});
        return res ?? false;
      }
    } catch (_) {
      // Ignore channel errors or handle gracefully
    }
    return false;
  }

  /// Launch an external URL in the user's default browser or target app
  Future<bool> launchExternalUrl(String url) async {
    return _launchIntent(url);
  }

  /// Launch WhatsApp chat directly to 0758716026
  Future<void> launchWhatsApp(BuildContext context, {String? customMessage}) async {
    final message = Uri.encodeComponent(
      customMessage ?? 'Hello Video Vault Studio support! I need assistance with downloading videos.',
    );
    final url = 'https://wa.me/254758716026?text=$message';
    final success = await _launchIntent(url);
    if (!success && context.mounted) {
      // Fallback: Copy to clipboard and notify
      await copyNumber(context);
    }
  }

  /// Launch default SMS app to 0758716026
  Future<void> launchSms(BuildContext context, {String? customMessage}) async {
    final message = Uri.encodeComponent(
      customMessage ?? 'Hello Video Vault Support, I need help with video downloads.',
    );
    final url = 'sms:0758716026?body=$message';
    final success = await _launchIntent(url);
    if (!success && context.mounted) {
      await copyNumber(context);
    }
  }

  /// Launch phone dialer with 0758716026
  Future<void> launchCall(BuildContext context) async {
    final url = 'tel:0758716026';
    final success = await _launchIntent(url);
    if (!success && context.mounted) {
      await copyNumber(context);
    }
  }

  /// Copy contact number to system clipboard
  Future<void> copyNumber(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: rawNumber));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: const [
              Icon(Icons.check_circle_rounded, color: AppTheme.accent, size: 20),
              SizedBox(width: 10),
              Text('Contact number 0758716026 copied to clipboard!'),
            ],
          ),
          backgroundColor: AppTheme.cardColor,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  /// Display a modern, cyber-styled Chat With Us bottom sheet modal
  void showChatBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0D1424),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: AppTheme.accentCyan.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.accentCyan.withValues(alpha: 0.15),
                blurRadius: 32,
                spreadRadius: 2,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pull handle
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),

                // Header with online pulse badge
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppTheme.accent.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.accent.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.support_agent_rounded,
                        color: AppTheme.accent,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Chat With Us',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.5),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 3,
                                      backgroundColor: Color(0xFF10B981),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'ONLINE',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF10B981),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Instant support for video downloads & app assistance',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Contact number banner card
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.accentCyan.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.phone_iphone_rounded,
                        color: AppTheme.accentCyan,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Official Support Line',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            rawNumber,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.accentCyan,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Copy Number',
                        onPressed: () => copyNumber(context),
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: AppTheme.textSecondary,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Option 1: WhatsApp Chat
                _buildActionTile(
                  icon: Icons.chat_bubble_rounded,
                  iconColor: const Color(0xFF25D366),
                  iconBgColor: const Color(0xFF25D366).withValues(alpha: 0.15),
                  title: 'Chat on WhatsApp',
                  subtitle: 'Message 0758716026 directly on WhatsApp',
                  badgeText: 'FASTEST',
                  badgeColor: const Color(0xFF25D366),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    launchWhatsApp(context);
                  },
                ),

                const SizedBox(height: 10),

                // Option 2: SMS Message
                _buildActionTile(
                  icon: Icons.sms_rounded,
                  iconColor: AppTheme.accentCyan,
                  iconBgColor: AppTheme.accentCyan.withValues(alpha: 0.15),
                  title: 'Send SMS',
                  subtitle: 'Send standard text message to 0758716026',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    launchSms(context);
                  },
                ),

                const SizedBox(height: 10),

                // Option 3: Phone Call
                _buildActionTile(
                  icon: Icons.phone_rounded,
                  iconColor: const Color(0xFF8A2BE2),
                  iconBgColor: const Color(0xFF8A2BE2).withValues(alpha: 0.15),
                  title: 'Call Support',
                  subtitle: 'Voice call 0758716026 directly',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    launchCall(context);
                  },
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String subtitle,
    String? badgeText,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppTheme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (badgeText != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: (badgeColor ?? AppTheme.accentCyan)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: badgeColor ?? AppTheme.accentCyan,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textMuted,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
