import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/data/services/video_thumbnail_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/utils/date_formatter.dart';
import 'package:statuses/utils/file_utils.dart';
import 'package:statuses/utils/video_utils.dart';

class StatusDetailScreen extends StatefulWidget {
  final List<StatusFile> statuses;
  final int initialIndex;

  const StatusDetailScreen({
    super.key,
    required this.statuses,
    required this.initialIndex,
  });

  @override
  State<StatusDetailScreen> createState() => _StatusDetailScreenState();
}

class _StatusDetailScreenState extends State<StatusDetailScreen> {
  late final PageController _pageController;
  late int _currentIndex;
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  /// Se calcula una sola vez al inicializar el controlador para que la caja
  /// del video no cambie de tamaño si el reproductor notifica más valores.
  double _videoAspectRatio = 16 / 9;

  StatusFile get _current => widget.statuses[_currentIndex];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _tryInitVideo(_currentIndex);
  }

  Future<void> _tryInitVideo(int index) async {
    final status = widget.statuses[index];
    if (status.mediaType != MediaType.video) return;
    final file = File(status.filePath);
    if (!await file.exists()) return;
    // La miniatura la genera `MediaMetadataRetriever`, que sí respeta la
    // rotación del contenedor. Es la única referencia fiable del aspecto que
    // debe ocupar el video en pantalla: el plugin puede reportar el tamaño
    // crudo del frame aunque la textura ya venga rotada.
    final thumbnailAspectFuture = VideoThumbnailService.instance
        .getThumbnailAspectRatio(status.filePath);
    final controller = VideoPlayerController.file(file);
    await controller.initialize();
    if (!mounted) {
      controller.dispose();
      return;
    }
    final thumbnailAspectRatio = await thumbnailAspectFuture;
    if (!mounted) {
      controller.dispose();
      return;
    }
    final aspectRatio = VideoUtils.resolveAspectRatio(
      thumbnailAspectRatio: thumbnailAspectRatio,
      width: controller.value.size.width,
      height: controller.value.size.height,
      rotationCorrection: controller.value.rotationCorrection,
    );
    final old = _videoController;
    setState(() {
      _videoController = controller;
      _videoAspectRatio = aspectRatio;
      _isVideoInitialized = true;
    });
    controller.play();
    old?.dispose();
    _prefetchAdjacentVideos(index);
  }

  void _prefetchAdjacentVideos(int index) {
    for (final offset in [-1, 1]) {
      final adjIdx = index + offset;
      if (adjIdx < 0 || adjIdx >= widget.statuses.length) continue;
      final adjStatus = widget.statuses[adjIdx];
      if (adjStatus.mediaType != MediaType.video) continue;
      File(adjStatus.filePath).lastModified().then((_) {});
    }
  }

  void _onPageChanged(int index) {
    _videoController?.pause();
    final old = _videoController;
    setState(() {
      _currentIndex = index;
      _videoController = null;
      _videoAspectRatio = 16 / 9;
      _isVideoInitialized = false;
    });
    old?.dispose();
    _tryInitVideo(index);
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final showSubtitle = widget.statuses.length > 1;
    return Scaffold(
      backgroundColor: AppColors.mediaBackground,
      appBar: AppBar(
        backgroundColor: AppColors.mediaSurface,
        foregroundColor: AppColors.mediaText,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _current.fileNameWithoutExtension,
              style: const TextStyle(fontSize: 14),
              overflow: TextOverflow.ellipsis,
            ),
            if (showSubtitle)
              Text(
                '${_currentIndex + 1} / ${widget.statuses.length}',
                style: const TextStyle(fontSize: 11, color: AppColors.mediaTextMuted),
              ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.mediaText),
            onSelected: (value) => _handleMenuAction(value, context),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'download', child: Text(t.detail.download)),
              PopupMenuItem(value: 'share', child: Text(t.detail.share)),
              PopupMenuItem(value: 'info', child: Text(t.detail.info)),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: _onPageChanged,
              itemCount: widget.statuses.length,
              itemBuilder: (context, index) => _buildPage(
                context,
                widget.statuses[index],
                index == _currentIndex,
              ),
            ),
          ),
          _buildBottomBar(context),
        ],
      ),
    );
  }

  Widget _buildPage(BuildContext context, StatusFile status, bool isActive) {
    final t = Translations.of(context);
    final file = File(status.filePath);
    if (!file.existsSync()) {
      return Center(
        child: Text(t.detail.file_not_found,
            style: const TextStyle(color: AppColors.mediaText)),
      );
    }

    switch (status.mediaType) {
      case MediaType.image:
        return InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Center(
            child: Image.file(
              file,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Center(
                child: Text(t.detail.unable_to_load_image,
                    style: const TextStyle(color: AppColors.mediaText)),
              ),
            ),
          ),
        );
      case MediaType.video:
        if (!isActive || !_isVideoInitialized || _videoController == null) {
          return FutureBuilder<String?>(
            future: VideoThumbnailService.instance.getThumbnail(status.filePath),
            builder: (context, snapshot) {
              final thumbPath = snapshot.data;
              if (thumbPath != null) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      File(thumbPath),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                    const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.mediaTextMuted,
                        ),
                      ),
                    ),
                  ],
                );
              }
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: AppColors.mediaTextMuted),
                    const SizedBox(height: 16),
                    Text(t.detail.loading_video,
                        style: const TextStyle(color: AppColors.mediaTextSoft)),
                  ],
                ),
              );
            },
          );
        }
        return Center(
          child: GestureDetector(
            onTap: () {
              if (_videoController!.value.isPlaying) {
                _videoController!.pause();
              } else {
                _videoController!.play();
              }
              setState(() {});
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                AspectRatio(
                  aspectRatio: _videoAspectRatio,
                  child: VideoPlayer(_videoController!),
                ),
                if (!_videoController!.value.isPlaying)
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: AppColors.mediaScrim,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: AppColors.mediaText,
                      size: 40,
                    ),
                  ),
              ],
            ),
          ),
        );
      default:
        return Center(
          child: Text(t.detail.unsupported_file_type,
              style: const TextStyle(color: AppColors.mediaText)),
        );
    }
  }

  Widget _buildBottomBar(BuildContext context) {
    final t = Translations.of(context);
    final saved = context.select<DownloadNotifier, bool>(
      (n) => n.savedFilePaths.contains(_current.fileName),
    );
    return Container(
      color: AppColors.mediaSurface,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildActionButton(
            icon: saved
                ? Icons.check_circle_rounded
                : Icons.download_rounded,
            label: saved ? t.detail.saved_badge : t.detail.download,
            color: saved ? AppColors.accent(context) : AppColors.mediaTextMuted,
            onTap: saved ? null : () => _handleMenuAction('download', context),
          ),
          _buildActionButton(
            icon: Icons.share_rounded,
            label: t.detail.share,
            onTap: () => _handleMenuAction('share', context),
          ),
          _buildActionButton(
            icon: Icons.info_outline_rounded,
            label: t.detail.info,
            onTap: () => _handleMenuAction('info', context),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    Color color = AppColors.mediaTextSoft,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1.0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: color, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Future<void> _handleMenuAction(String value, BuildContext context) async {
    switch (value) {
      case 'download':
        return _handleDownload(context);
      case 'share':
        return _handleShare(context);
      case 'info':
        return _showFileInfo(context);
    }
  }

  Future<void> _handleDownload(BuildContext context) async {
    final t = Translations.of(context);
    final notifier = context.read<DownloadNotifier>();
    if (notifier.savedFilePaths.contains(_current.fileName)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: AppColors.onSuccess, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.detail.saved_badge,
                    style: const TextStyle(color: AppColors.onSuccess),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    await notifier.downloadStatus(_current);
    if (context.mounted) {
      final success = notifier.error == null;
      final foreground = success ? AppColors.onSuccess : AppColors.onError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                success
                    ? Icons.check_circle_rounded
                    : Icons.error_rounded,
                color: foreground,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  success
                      ? t.detail.saved_successfully
                      : notifier.error!,
                  style: TextStyle(color: foreground),
                ),
              ),
            ],
          ),
          backgroundColor: success ? AppColors.success : AppColors.error,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _handleShare(BuildContext context) async {
    final notifier = context.read<DownloadNotifier>();
    await notifier.shareStatus(_current);
  }

  Future<void> _showFileInfo(BuildContext context) async {
    final t = Translations.of(context);
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(t.detail.file_info),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${t.detail.name}: ${_current.fileName}'),
            const SizedBox(height: 4),
            Text('${t.detail.size}: ${FileUtils.formatFileSize(_current.fileSize)}'),
            const SizedBox(height: 4),
            Text('${t.detail.type}: ${_current.mediaType.name}'),
            const SizedBox(height: 4),
            Text(
                '${t.detail.date}: ${DateFormatter.formatDateTime(_current.lastModified, t)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.detail.close),
          ),
        ],
      ),
    );
  }
}
