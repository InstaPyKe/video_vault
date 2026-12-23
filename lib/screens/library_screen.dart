import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/theme.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/empty_state.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/video_card.dart';
import '../utils/formatters.dart';
import 'player_screen.dart';

class LibraryScreen extends StatefulWidget {
  final VoidCallback onNavigateToHome;

  const LibraryScreen({super.key, required this.onNavigateToHome});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchOpen = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showRenameDialog(VideoItem video) {
    final titleController = TextEditingController(text: video.title);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rename Video'),
          content: TextField(
            controller: titleController,
            autofocus: true,
            style: const TextStyle(color: AppTheme.textPrimary),
            decoration: const InputDecoration(
              labelText: 'Video Title',
              hintText: 'Enter new title',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textMuted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final newTitle = titleController.text.trim();
                if (newTitle.isNotEmpty) {
                  final provider = Provider.of<LibraryProvider>(
                    context,
                    listen: false,
                  );
                  final success = await provider.renameVideo(video, newTitle);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? 'Video renamed successfully.'
                              : 'Failed to rename video.',
                        ),
                      ),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _showDeleteDialog(VideoItem video) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Video'),
          content: Text(
            'Are you sure you want to delete "${video.title}"?\n\nThis will permanently remove the video file from your device storage.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
              onPressed: () async {
                final provider = Provider.of<LibraryProvider>(
                  context,
                  listen: false,
                );
                final success = await provider.deleteVideo(video);
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Video deleted from device.'
                            : 'Could not delete video file.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _handleSaveToPublicDownloads(VideoItem video) async {
    final provider = Provider.of<LibraryProvider>(context, listen: false);
    final result = await provider.exportToPublicDownloads(video);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result != null
                ? 'Exported to public Downloads folder.'
                : 'Video is already saved in app storage.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final libraryProvider = Provider.of<LibraryProvider>(context);
    final videos = libraryProvider.filteredVideos;

    return Scaffold(
      appBar: AppBar(
        title: _isSearchOpen
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 16,
                ),
                decoration: const InputDecoration(
                  hintText: 'Search videos...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (val) => libraryProvider.setSearchQuery(val),
              )
            : const Text('Offline Library'),
        actions: [
          IconButton(
            icon: Icon(
              _isSearchOpen ? Icons.close_rounded : Icons.search_rounded,
              color: AppTheme.textSecondary,
            ),
            tooltip: _isSearchOpen ? 'Close Search' : 'Search Videos',
            onPressed: () {
              setState(() {
                _isSearchOpen = !_isSearchOpen;
                if (!_isSearchOpen) {
                  _searchController.clear();
                  libraryProvider.setSearchQuery('');
                }
              });
            },
          ),
          // Sort Menu
          PopupMenuButton<SortOption>(
            icon: const Icon(Icons.sort_rounded, color: AppTheme.textSecondary),
            tooltip: 'Sort By',
            color: AppTheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppTheme.borderSubtle),
            ),
            initialValue: libraryProvider.sortOption,
            onSelected: (option) => libraryProvider.setSortOption(option),
            itemBuilder: (context) => SortOption.values.map((option) {
              final isSelected = option == libraryProvider.sortOption;
              return PopupMenuItem<SortOption>(
                value: option,
                child: Row(
                  children: [
                    Text(
                      option.label,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: isSelected
                            ? AppTheme.primaryLight
                            : AppTheme.textPrimary,
                      ),
                    ),
                    if (isSelected) ...[
                      const Spacer(),
                      const Icon(
                        Icons.check_rounded,
                        color: AppTheme.primaryLight,
                        size: 18,
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
          // View Mode (Grid vs List)
          IconButton(
            icon: Icon(
              libraryProvider.isGridView
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
              color: AppTheme.textSecondary,
            ),
            tooltip: libraryProvider.isGridView ? 'List View' : 'Grid View',
            onPressed: () => libraryProvider.toggleViewMode(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Library Overview Stats Ribbon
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
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.video_library_rounded,
                      color: AppTheme.primaryLight,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${videos.length} ${videos.length == 1 ? 'Video' : 'Videos'} in Vault',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    Formatters.formatBytes(
                      videos.fold(0, (acc, item) => acc + item.fileSize),
                    ),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              color: AppTheme.primary,
              backgroundColor: AppTheme.surface,
              onRefresh: () => libraryProvider.loadVideos(),
              child: libraryProvider.isLoading
                  ? const VaultLoadingIndicator(message: 'Loading Library...')
                  : videos.isEmpty
                  ? EmptyStateWidget(
                      icon: Icons.video_library_rounded,
                      title: libraryProvider.searchQuery.isNotEmpty
                          ? 'No Matching Videos'
                          : 'No Saved Videos',
                      message: libraryProvider.searchQuery.isNotEmpty
                          ? 'No videos found matching "${libraryProvider.searchQuery}". Try another keyword.'
                          : 'Your offline library is empty. Save direct video links from the Home screen to watch them offline anytime.',
                      actionLabel: libraryProvider.searchQuery.isNotEmpty
                          ? null
                          : 'Download Video',
                      onAction: libraryProvider.searchQuery.isNotEmpty
                          ? null
                          : widget.onNavigateToHome,
                    )
                  : libraryProvider.isGridView
                  ? GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.85,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                      itemCount: videos.length,
                      itemBuilder: (context, index) {
                        final video = videos[index];
                        return VideoCard(
                          video: video,
                          isGrid: true,
                          onPlay: () => _openPlayer(video),
                          onShare: () => libraryProvider.shareVideo(video),
                          onRename: () => _showRenameDialog(video),
                          onDelete: () => _showDeleteDialog(video),
                          onSaveToPublic: () =>
                              _handleSaveToPublicDownloads(video),
                        );
                      },
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: videos.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final video = videos[index];
                        return VideoCard(
                          video: video,
                          isGrid: false,
                          onPlay: () => _openPlayer(video),
                          onShare: () => libraryProvider.shareVideo(video),
                          onRename: () => _showRenameDialog(video),
                          onDelete: () => _showDeleteDialog(video),
                          onSaveToPublic: () =>
                              _handleSaveToPublicDownloads(video),
                        );
                      },
                    ),
            ),
          ),

          // Bottom AdMob Banner
          const AdBannerWidget(),
        ],
      ),
    );
  }

  void _openPlayer(VideoItem video) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => PlayerScreen(video: video)));
  }
}
