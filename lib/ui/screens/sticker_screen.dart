import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/sticker_notifier.dart';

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
    if (isLoading && stickers.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(t.stickers.scanning),
            if (scannedFileCount > 0) ...[
              const SizedBox(height: 8),
              Text(t.stickers.scanned_count(count: scannedFileCount)),
            ],
          ],
        ),
      );
    }

    if (error != null && stickers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(t.stickers.load_error),
        ),
      );
    }

    final sortOrder = context.select<StickerNotifier, StickerSortOrder>(
      (notifier) => notifier.sortOrder,
    );

    return Column(
      children: [
        if (isLoading) ...[
          const LinearProgressIndicator(minHeight: 2),
          if (scannedFileCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 12),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  t.stickers.scanned_count(count: scannedFileCount),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
          child: Row(
            children: [
              Expanded(child: Text(t.stickers.sort_label)),
              DropdownButton<StickerSortOrder>(
                value: sortOrder,
                onChanged: (order) {
                  if (order != null) {
                    context.read<StickerNotifier>().setSortOrder(order);
                  }
                },
                items: [
                  DropdownMenuItem(
                    value: StickerSortOrder.newestFirst,
                    child: Text(t.stickers.newest_first),
                  ),
                  DropdownMenuItem(
                    value: StickerSortOrder.oldestFirst,
                    child: Text(t.stickers.oldest_first),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.stickers.audio_notice,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                t.stickers.load_error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => context.read<StickerNotifier>().refresh(),
            child: stickers.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.18,
                      ),
                      Icon(
                        Icons.sticky_note_2_outlined,
                        size: 56,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          t.stickers.empty_title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
                        child: Text(
                          t.stickers.empty_subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final isLandscape =
                          constraints.maxWidth > constraints.maxHeight;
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
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    StickerDetailScreen(sticker: sticker),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(sticker.fileName)),
      body: Center(
        child: InteractiveViewer(
          child: Image.file(
            File(sticker.filePath),
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) =>
                const Icon(Icons.broken_image_outlined, size: 48),
          ),
        ),
      ),
    );
  }
}
