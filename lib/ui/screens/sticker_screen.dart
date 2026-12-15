import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/providers/sticker_notifier.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/utils/date_formatter.dart';
import 'package:statuses/utils/file_utils.dart';

class StickerScreen extends StatelessWidget {
  const StickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final stickers = context.select<StickerNotifier, List<StickerFile>>(
      (notifier) => notifier.stickers,
    );
    final isLoading = context.select<StickerNotifier, bool>(
      (notifier) => notifier.isLoading && !notifier.hasLoadedStickers,
    );
    final scannedFileCount = context.select<StickerNotifier, int>(
      (notifier) => notifier.scannedFileCount,
    );
    final error = context.select<StickerNotifier, String?>(
      (notifier) => notifier.errorMessage,
    );
    final viewMode = context.select<StatusNotifier, ViewMode>(
      (notifier) => notifier.viewMode,
    );
    if (isLoading && stickers.isEmpty) {
      return _buildLoadingState(t, scannedFileCount);
    }
    if (error != null && stickers.isEmpty) {
      return _buildErrorState(t);
    }

    final sortOrder = context.select<StickerNotifier, StickerSortOrder>(
      (notifier) => notifier.sortOrder,
    );
    return _buildContent(
      context,
      t,
      stickers,
      sortOrder,
      viewMode,
      isLoading,
      scannedFileCount,
      error,
    );
  }

  Widget _buildLoadingState(Translations translations, int scannedFileCount) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(translations.stickers.scanning),
          if (scannedFileCount > 0) ...[
            const SizedBox(height: 8),
            Text(translations.stickers.scanned_count(count: scannedFileCount)),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorState(Translations translations) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(translations.stickers.load_error),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    Translations translations,
    List<StickerFile> stickers,
    StickerSortOrder sortOrder,
    ViewMode viewMode,
    bool isLoading,
    int scannedFileCount,
    String? error,
  ) {
    return Column(
      children: [
        if (isLoading)
          ..._buildProgressIndicator(context, scannedFileCount, translations),
        _buildSortSelector(context, sortOrder, translations),
        _buildAudioNotice(context, translations),
        if (error != null) _buildInlineError(context, translations),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<StickerNotifier>().refresh(),
            child: _buildStickerCollection(
              context,
              translations,
              stickers,
              viewMode,
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildProgressIndicator(
    BuildContext context,
    int scannedFileCount,
    Translations translations,
  ) {
    return [
      const LinearProgressIndicator(minHeight: 2),
      if (scannedFileCount > 0)
        Padding(
          padding: const EdgeInsets.only(top: 4, right: 12),
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(
              translations.stickers.scanned_count(count: scannedFileCount),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
    ];
  }

  Widget _buildSortSelector(
    BuildContext context,
    StickerSortOrder sortOrder,
    Translations translations,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
      child: Row(
        children: [
          Expanded(child: Text(translations.stickers.sort_label)),
          DropdownButton<StickerSortOrder>(
            value: sortOrder,
            dropdownColor: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkPopupMenu
                : null,
            onChanged: (order) {
              if (order != null) {
                context.read<StickerNotifier>().setSortOrder(order);
              }
            },
            items: [
              DropdownMenuItem(
                value: StickerSortOrder.newestFirst,
                child: Text(translations.stickers.newest_first),
              ),
              DropdownMenuItem(
                value: StickerSortOrder.oldestFirst,
                child: Text(translations.stickers.oldest_first),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAudioNotice(
    BuildContext context,
    Translations translations,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              translations.stickers.audio_notice,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineError(BuildContext context, Translations translations) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          translations.stickers.load_error,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }

  Widget _buildStickerCollection(
    BuildContext context,
    Translations translations,
    List<StickerFile> stickers,
    ViewMode viewMode,
  ) {
    if (stickers.isEmpty) return _buildEmptyCollection(context, translations);
    if (viewMode == ViewMode.list) {
      return _buildStickerList(context, stickers, translations);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight;
        return GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(4),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isLandscape ? 5 : 3,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: stickers.length,
          itemBuilder: (context, index) {
            final sticker = stickers[index];
            return _StickerCard(
              sticker: sticker,
              onTap: () => _openSticker(context, sticker),
            );
          },
        );
      },
    );
  }

  Widget _buildStickerList(
    BuildContext context,
    List<StickerFile> stickers,
    Translations translations,
  ) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: stickers.length,
      itemBuilder: (context, index) {
        final sticker = stickers[index];
        return ListTile(
          onTap: () => _openSticker(context, sticker),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(AppShapes.smallRadius),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Image.file(
                File(sticker.filePath),
                fit: BoxFit.contain,
                cacheWidth: AppConstants.listThumbnailSize.toInt(),
                cacheHeight: AppConstants.listThumbnailSize.toInt(),
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.surfaceDark
                      : AppColors.placeholderLight,
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ),
            ),
          ),
          title: Text(
            sticker.fileNameWithoutExtension,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          subtitle: Row(
            children: [
              Flexible(
                child: Text(
                  DateFormatter.formatRelative(
                      sticker.lastModified, translations),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                FileUtils.formatFileSize(sticker.fileSize),
                style: TextStyle(color: AppColors.mutedText(context)),
              ),
            ],
          ),
          trailing: sticker.isAnimated
              ? Icon(
                  Icons.play_circle_outline,
                  color: AppColors.accent(context),
                )
              : null,
        );
      },
    );
  }

  void _openSticker(BuildContext context, StickerFile sticker) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StickerDetailScreen(sticker: sticker),
      ),
    );
  }

  Widget _buildEmptyCollection(
    BuildContext context,
    Translations translations,
  ) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.18),
        Icon(
          Icons.sticky_note_2_outlined,
          size: 56,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(
            translations.stickers.empty_title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
          child: Text(
            translations.stickers.empty_subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _StickerCard extends StatelessWidget {
  const _StickerCard({
    required this.sticker,
    required this.onTap,
  });

  final StickerFile sticker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.file(
              File(sticker.filePath),
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Center(
                child: Icon(Icons.broken_image_outlined),
              ),
            ),
            if (sticker.isAnimated)
              const Positioned(
                right: 6,
                bottom: 6,
                child: Icon(Icons.play_circle_outline, size: 22),
              ),
          ],
        ),
      ),
    );
  }
}

class StickerDetailScreen extends StatelessWidget {
  const StickerDetailScreen({super.key, required this.sticker});

  final StickerFile sticker;

  Future<void> _share(BuildContext context) async {
    final notifier = context.read<DownloadNotifier>();
    await notifier.shareFile(sticker.filePath);
    if (!context.mounted) return;

    final error = notifier.error;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.mediaBackground,
      appBar: AppBar(
        backgroundColor: AppColors.mediaSurface,
        foregroundColor: AppColors.mediaText,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sticker.fileNameWithoutExtension,
              style: const TextStyle(fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: Image.file(
                  File(sticker.filePath),
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.mediaText,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            color: AppColors.mediaSurface,
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(context).padding.bottom + 12,
            ),
            child: Center(
              child: GestureDetector(
                key: const ValueKey('stickerShareButton'),
                onTap: () => _share(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.share_rounded,
                      color: AppColors.mediaTextSoft,
                      size: 24,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Translations.of(context).detail.share,
                      style: const TextStyle(
                        color: AppColors.mediaTextSoft,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
