import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/download_task.dart';
import '../utils/formatters.dart';

class DownloadProgressCard extends StatelessWidget {
  final DownloadTask task;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  const DownloadProgressCard({
    super.key,
    required this.task,
    this.onCancel,
    this.onRetry,
    this.onRemove,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDownloading = task.status == DownloadStatus.downloading;
    final isValidating = task.status == DownloadStatus.validating;
    final isCompleted = task.status == DownloadStatus.completed;
    final isFailed = task.status == DownloadStatus.failed;
    final isCancelled = task.status == DownloadStatus.cancelled;

    Color statusColor;
    String statusLabel;
    IconData statusIcon;

    if (isCompleted) {
      statusColor = AppTheme.success;
      statusLabel = 'Completed';
      statusIcon = Icons.check_circle_rounded;
    } else if (isFailed) {
      statusColor = AppTheme.error;
      statusLabel = 'Failed';
      statusIcon = Icons.error_rounded;
    } else if (isCancelled) {
      statusColor = AppTheme.warning;
      statusLabel = 'Cancelled';
      statusIcon = Icons.cancel_rounded;
    } else if (isValidating) {
      statusColor = AppTheme.primaryLight;
      statusLabel = 'Validating';
      statusIcon = Icons.sync_rounded;
    } else {
      statusColor = AppTheme.primary;
      statusLabel = 'Downloading';
      statusIcon = Icons.downloading_rounded;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDownloading
                ? AppTheme.primary.withValues(alpha: 0.35)
                : AppTheme.borderSubtle,
            width: 1,
          ),
          boxShadow: isDownloading
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Icon, Title, Status & Actions
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(statusIcon, color: statusColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ),
                          if (isDownloading && task.speedBytesPerSec > 0) ...[
                            const SizedBox(width: 8),
                            Text(
                              Formatters.formatSpeed(task.speedBytesPerSec),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                // Action Buttons
                if (isCompleted && onTap != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ElevatedButton.icon(
                      onPressed: onTap,
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Play'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentCyan,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                if (task.canCancel && onCancel != null)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: AppTheme.textSecondary,
                    tooltip: 'Cancel Download',
                    onPressed: onCancel,
                  ),
                if (task.canRetry && onRetry != null)
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    color: AppTheme.primaryLight,
                    tooltip: 'Retry Download',
                    onPressed: onRetry,
                  ),
                if (task.isTerminal && onRemove != null && !task.canRetry)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    color: AppTheme.textMuted,
                    tooltip: 'Remove',
                    onPressed: onRemove,
                  ),
              ],
            ),

            // Progress bar
            if (isDownloading || isValidating) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: isValidating || task.isIndeterminate
                    ? const LinearProgressIndicator(
                        backgroundColor: AppTheme.surface,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppTheme.primary,
                        ),
                        minHeight: 6,
                      )
                    : LinearProgressIndicator(
                        value: task.progress,
                        backgroundColor: AppTheme.surface,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppTheme.accent,
                        ),
                        minHeight: 6,
                      ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    task.totalBytes > 0
                        ? '${Formatters.formatBytes(task.downloadedBytes)} of ${Formatters.formatBytes(task.totalBytes)}'
                        : Formatters.formatBytes(task.downloadedBytes),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  if (task.totalBytes > 0)
                    Text(
                      '${(task.progress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.accent,
                      ),
                    )
                  else if (task.estimatedRemainingTime != null)
                    Text(
                      Formatters.formatEta(task.estimatedRemainingTime!),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                ],
              ),
            ],

            // Error message if failed
            if (isFailed && task.errorMessage != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.error.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  task.errorMessage!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFFF8FA3),
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
