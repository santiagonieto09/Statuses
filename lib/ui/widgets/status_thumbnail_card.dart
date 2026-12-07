import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/data/services/video_thumbnail_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/utils/date_formatter.dart';
import 'package:statuses/utils/file_utils.dart';

class StatusThumbnailCard extends StatelessWidget {
  final StatusFile status;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final bool showSavedIndicator;

  const StatusThumbnailCard({
    super.key,
    required this.status,
    this.onTap,
    this.onLongPress,
    this.isSelected = false,
    this.showSavedIndicator = true,
  });

  @override
  Widget build(BuildContext context) {
    final buildSw = Stopwatch()..start();
    final isSaved = showSavedIndicator
        ? context.select<DownloadNotifier, bool>(
            (n) => n.savedFilePaths.contains(status.fileName),
          )
        : false;
    final result = RepaintBoundary(
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppShapes.smallRadius),
              child: _buildImage(context),
            ),
            if (status.mediaType != MediaType.image)
              Positioned(
                top: 4,
                right: 4,
                child: _buildBadge(context),
              ),
            if (isSaved)
              Positioned(
                bottom: 4,
                right: 4,
                child: Tooltip(
                  message: 'Ya guardado',
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: AppColors.accent(context),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.mediaText, width: 1.5),
                    ),
                    child: Icon(Icons.check_rounded,
                        color: AppColors.onAccent(context), size: 12),
                  ),
                ),
              ),
            if (isSelected) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.smallRadius),
                child: Container(
                    color: AppColors.accent(context).withValues(alpha: 0.4)),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.accent(context), width: 2.5),
                  borderRadius: BorderRadius.circular(AppShapes.smallRadius),
                ),
              ),
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.accent(context),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.mediaText, width: 1.5),
                  ),
                  child: Icon(Icons.check_rounded,
                      color: AppColors.onAccent(context), size: 14),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    buildSw.stop();
    if (buildSw.elapsedMicroseconds > 300) {
      debugPrint('[PERF] StatusThumbnailCard.build (${status.mediaType.name}): ${buildSw.elapsedMicroseconds}us');
    }
    return result;
  }

  Widget _buildImage(BuildContext context) {
    switch (status.mediaType) {
      case MediaType.video:
        return FutureBuilder<String?>(
          future: VideoThumbnailService.instance.getThumbnail(status.filePath),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                color: AppColors.mediaSurface,
                child: const Center(
                  child: Opacity(
                    opacity: 0.5,
                    child: Icon(
                      Icons.play_circle_outline,
                      color: AppColors.mediaText,
                      size: 32,
                    ),
                  ),
                ),
              );
            }
            if (snapshot.hasData && snapshot.data != null) {
              return RepaintBoundary(
                child: Image.file(
                  File(snapshot.data!),
                  fit: BoxFit.cover,
                  cacheWidth: AppConstants.thumbnailSize.toInt(),
                  cacheHeight: AppConstants.thumbnailSize.toInt(),
                  errorBuilder: (_, __, ___) => _buildPlaceholder(context),
                ),
              );
            }
            return _buildPlaceholder(context);
          },
        );
      case MediaType.unknown:
        return _buildPlaceholder(context);
      case MediaType.image:
        return RepaintBoundary(
          child: Image.file(
            File(status.filePath),
            fit: BoxFit.cover,
            cacheWidth: AppConstants.thumbnailSize.toInt(),
            cacheHeight: AppConstants.thumbnailSize.toInt(),
            errorBuilder: (_, __, ___) => _buildPlaceholder(context),
          ),
        );
    }
  }

  Widget _buildPlaceholder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark ? AppColors.surfaceDark : AppColors.placeholderLight,
      child: Icon(
        status.mediaType == MediaType.video
            ? Icons.videocam_rounded
            : Icons.image_rounded,
        color: AppColors.mutedText(context),
        size: 32,
      ),
    );
  }

  Widget _buildBadge(BuildContext context) {
    final t = Translations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.mediaScrim,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.play_arrow_rounded, color: AppColors.mediaText, size: 14),
          const SizedBox(width: 2),
          Text(
            t.detail.video_badge,
            style: const TextStyle(
              color: AppColors.mediaText,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class StatusListItem extends StatelessWidget {
  final StatusFile status;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final bool showSavedIndicator;

  const StatusListItem({
    super.key,
    required this.status,
    this.onTap,
    this.onLongPress,
    this.isSelected = false,
    this.showSavedIndicator = true,
  });

  @override
  Widget build(BuildContext context) {
    final buildSw = Stopwatch()..start();
    final isSaved = showSavedIndicator
        ? context.select<DownloadNotifier, bool>(
            (n) => n.savedFilePaths.contains(status.fileName),
          )
        : false;
    final result = ListTile(
      tileColor:
          isSelected ? AppColors.accent(context).withValues(alpha: 0.18) : null,
      onTap: onTap,
      onLongPress: onLongPress,
      leading: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppShapes.smallRadius),
            child: SizedBox(
              width: 48,
              height: 48,
              child: _buildLeadingImage(context),
            ),
          ),
          if (isSaved)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: AppColors.accent(context),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.mediaText, width: 1.5),
                ),
                child: Icon(Icons.check_rounded,
                    color: AppColors.onAccent(context), size: 10),
              ),
            ),
          if (isSelected)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.accent(context),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.mediaText, width: 1.5),
                ),
                child: Icon(
                  Icons.check_rounded,
                  color: AppColors.onAccent(context),
                  size: 11,
                ),
              ),
            ),
        ],
      ),
      title: Text(
        status.fileNameWithoutExtension,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Row(
        children: [
          Flexible(
            child: Text(
              DateFormatter.formatRelative(
                status.lastModified,
                Translations.of(context),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            FileUtils.formatFileSize(status.fileSize),
            style: TextStyle(color: AppColors.mutedText(context)),
          ),
        ],
      ),
      trailing: _buildTrailingIcon(context),
    );
    buildSw.stop();
    if (buildSw.elapsedMicroseconds > 300) {
      debugPrint('[PERF] StatusListItem.build (${status.mediaType.name}): ${buildSw.elapsedMicroseconds}us');
    }
    return result;
  }

  Widget _buildLeadingImage(BuildContext context) {
    final errorWidget = Container(
      color: Theme.of(context).brightness == Brightness.dark
          ? AppColors.surfaceDark
          : AppColors.placeholderLight,
      child: Icon(
        status.mediaType == MediaType.video
            ? Icons.videocam_rounded
            : Icons.image_rounded,
        color: AppColors.mutedText(context),
      ),
    );

    switch (status.mediaType) {
      case MediaType.video:
        return FutureBuilder<String?>(
          future: VideoThumbnailService.instance.getThumbnail(status.filePath),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                color: AppColors.mediaSurface,
                child: const Center(
                  child: Opacity(
                    opacity: 0.5,
                    child: Icon(
                      Icons.play_circle_outline,
                      color: AppColors.mediaText,
                      size: 20,
                    ),
                  ),
                ),
              );
            }
            if (snapshot.hasData && snapshot.data != null) {
              return RepaintBoundary(
                child: Image.file(
                  File(snapshot.data!),
                  fit: BoxFit.cover,
                  cacheWidth: AppConstants.listThumbnailSize.toInt(),
                  cacheHeight: AppConstants.listThumbnailSize.toInt(),
                  errorBuilder: (_, __, ___) => errorWidget,
                ),
              );
            }
            return errorWidget;
          },
        );
      case MediaType.unknown:
        return errorWidget;
      case MediaType.image:
        return RepaintBoundary(
          child: Image.file(
            File(status.filePath),
            fit: BoxFit.cover,
            cacheWidth: AppConstants.listThumbnailSize.toInt(),
            cacheHeight: AppConstants.listThumbnailSize.toInt(),
            errorBuilder: (_, __, ___) => errorWidget,
          ),
        );
    }
  }

  Widget? _buildTrailingIcon(BuildContext context) {
    if (status.mediaType == MediaType.video) {
      return Icon(Icons.play_circle_outline,
          color: AppColors.accent(context));
    }
    return null;
  }
}
