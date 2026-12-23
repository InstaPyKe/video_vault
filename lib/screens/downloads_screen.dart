import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/theme.dart';
import '../models/download_task.dart';
import '../models/video_item.dart';
import '../providers/download_provider.dart';
import '../providers/library_provider.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/download_progress_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/pulsing_status_beacon.dart';
import 'player_screen.dart';

class DownloadsScreen extends StatefulWidget {
  final VoidCallback onNavigateToHome;

  const DownloadsScreen({super.key, required this.onNavigateToHome});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  int _selectedFilterIndex = 0; // 0: All, 1: Active, 2: Completed, 3: Failed

  @override
  Widget build(BuildContext context) {
    final downloadProvider = Provider.of<DownloadProvider>(context);
    final allTasks = downloadProvider.tasks;
    final activeCount = downloadProvider.activeTasks.length;

    List<DownloadTask> displayedTasks;
    switch (_selectedFilterIndex) {
      case 1:
        displayedTasks = downloadProvider.activeTasks;
        break;
      case 2:
        displayedTasks = downloadProvider.completedTasks;
        break;
      case 3:
        displayedTasks = downloadProvider.failedTasks;
        break;
      default:
        displayedTasks = allTasks;
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.accentCyan.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.accentCyan.withValues(alpha: 0.3),
                ),
              ),
              child: const Icon(
                Icons.download_rounded,
                color: AppTheme.accentCyan,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Download Queue',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          if (allTasks.any((t) => t.isTerminal))
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceLight,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: const Icon(
                  Icons.cleaning_services_rounded,
                  color: AppTheme.textSecondary,
                  size: 16,
                ),
              ),
              tooltip: 'Clear Completed & Failed',
              onPressed: () {
                downloadProvider.clearFinishedTasks();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cleared finished downloads from queue.'),
                  ),
                );
              },
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // Top Queue Status Banner
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLight.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  PulsingStatusBeacon(
                    label: activeCount > 0
                        ? '$activeCount DOWNLOADING'
                        : 'ENGINE IDLE',
                    dotColor: activeCount > 0
                        ? AppTheme.accentCyan
                        : AppTheme.accent,
                  ),
                  const Spacer(),
                  Text(
                    '${allTasks.length} total tasks',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Filter Chips Ribbon
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip(0, 'All (${allTasks.length})'),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    1,
                    'Active (${downloadProvider.activeTasks.length})',
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    2,
                    'Completed (${downloadProvider.completedTasks.length})',
                  ),
                  const SizedBox(width: 8),
                  _buildFilterChip(
                    3,
                    'Failed (${downloadProvider.failedTasks.length})',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),
          const Divider(height: 1, color: AppTheme.borderSubtle),

          // Task List or Empty State
          Expanded(
            child: displayedTasks.isEmpty
                ? EmptyStateWidget(
                    icon: Icons.download_done_rounded,
                    title: _getEmptyStateTitle(),
                    message: _getEmptyStateMessage(),
                    actionLabel: _selectedFilterIndex == 0
                        ? 'Start a Download'
                        : null,
                    onAction: _selectedFilterIndex == 0
                        ? widget.onNavigateToHome
                        : null,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: displayedTasks.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final task = displayedTasks[index];
                      return DownloadProgressCard(
                        task: task,
                        onCancel: () =>
                            downloadProvider.cancelDownload(task.id),
                        onRetry: () => downloadProvider.retryDownload(task.id),
                        onRemove: () => downloadProvider.removeTask(task.id),
                        onTap: task.status == DownloadStatus.completed
                            ? () => _handlePlayCompletedTask(task)
                            : null,
                      );
                    },
                  ),
          ),

          // Bottom AdMob Banner
          const AdBannerWidget(),
        ],
      ),
    );
  }

  void _handlePlayCompletedTask(DownloadTask task) {
    if (task.finalPath == null) return;

    final libraryProvider = Provider.of<LibraryProvider>(
      context,
      listen: false,
    );

    VideoItem match;
    try {
      match = libraryProvider.videos.firstWhere(
        (v) =>
            v.id == task.id ||
            v.fileName == task.fileName ||
            v.localPath == task.finalPath,
      );
    } catch (_) {
      // Build VideoItem directly from task metadata
      final now = DateTime.now();
      match = VideoItem(
        id: task.id,
        originalUrl: task.url,
        title: task.fileName.replaceAll('.mp4', ''),
        fileName: task.fileName,
        localPath: task.finalPath!,
        mimeType: task.mimeType ?? 'video/mp4',
        fileSize: task.downloadedBytes,
        createdAt: task.completedAt ?? now,
        updatedAt: task.completedAt ?? now,
      );
    }

    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => PlayerScreen(video: match)));
  }

  Widget _buildFilterChip(int index, String label) {
    final isSelected = _selectedFilterIndex == index;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _selectedFilterIndex = index;
          });
        }
      },
      selectedColor: AppTheme.primary,
      backgroundColor: AppTheme.surface,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? Colors.white : AppTheme.textSecondary,
      ),
      side: BorderSide(
        color: isSelected ? AppTheme.primary : AppTheme.borderSubtle,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  String _getEmptyStateTitle() {
    switch (_selectedFilterIndex) {
      case 1:
        return 'No Active Downloads';
      case 2:
        return 'No Completed Downloads';
      case 3:
        return 'No Failed Downloads';
      default:
        return 'Download Queue is Empty';
    }
  }

  String _getEmptyStateMessage() {
    switch (_selectedFilterIndex) {
      case 1:
        return 'There are currently no videos downloading in the background.';
      case 2:
        return 'Finished downloads will show up here and in your Offline Library.';
      case 3:
        return 'All your recent downloads completed cleanly without errors.';
      default:
        return 'Add a direct video URL from the Home tab to begin downloading.';
    }
  }
}
