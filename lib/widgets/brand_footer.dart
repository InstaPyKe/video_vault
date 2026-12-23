import 'package:flutter/material.dart';

import '../app/theme.dart';

class BrandFooterSection extends StatelessWidget {
  final VoidCallback? onOpenPrivacyPolicy;
  final VoidCallback? onOpenLicenses;
  final VoidCallback? onClearCache;

  const BrandFooterSection({
    super.key,
    this.onOpenPrivacyPolicy,
    this.onOpenLicenses,
    this.onClearCache,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 20),
      child: Column(
        children: [
          // Glowing Divider with center Shield Badge
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 1,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        AppTheme.borderMedium,
                        AppTheme.primary,
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 14),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceLight,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.25),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: AppTheme.primaryLight,
                  size: 16,
                ),
              ),
              Expanded(
                child: Container(
                  height: 1,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary,
                        AppTheme.borderMedium,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Brand Logo & Title
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'VideoVault',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'v1.0.0',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 6),
          const Text(
            'High-performance offline video library for Android',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),

          const SizedBox(height: 16),

          // 3 Feature Badges
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: const [
              _FooterPill(
                icon: Icons.lock_outline_rounded,
                label: 'Zero Cloud Tracking',
              ),
              _FooterPill(
                icon: Icons.flash_on_rounded,
                label: 'Direct Stream Engine',
              ),
              _FooterPill(
                icon: Icons.wifi_off_rounded,
                label: '100% Offline Vault',
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Compliance Notice
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceLight.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(
                  Icons.verified_user_outlined,
                  size: 15,
                  color: AppTheme.accent,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Authorized downloads only • Respect platform copyright rules',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Footer Action Links
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (onOpenPrivacyPolicy != null) ...[
                TextButton(
                  onPressed: onOpenPrivacyPolicy,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.textMuted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text(
                    'Privacy Policy',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const Text('•', style: TextStyle(color: AppTheme.textMuted)),
              ],
              if (onOpenLicenses != null) ...[
                TextButton(
                  onPressed: onOpenLicenses,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.textMuted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Licenses', style: TextStyle(fontSize: 12)),
                ),
                const Text('•', style: TextStyle(color: AppTheme.textMuted)),
              ],
              if (onClearCache != null) ...[
                TextButton(
                  onPressed: onClearCache,
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.textMuted,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text(
                    'Clear Temp',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 4),
          const Text(
            '© 2026 VideoVault Studio. All rights reserved.',
            style: TextStyle(fontSize: 10, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _FooterPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FooterPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.primaryLight),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
