import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/document_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/providers/sticker_notifier.dart';
import 'package:statuses/ui/screens/saved_statuses_screen.dart';
import 'package:statuses/ui/screens/status_grid_screen.dart';
import 'package:statuses/ui/screens/status_list_screen.dart';
import 'package:statuses/ui/screens/sticker_screen.dart';
import 'package:statuses/ui/screens/documents_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/widgets/filter_chips.dart';
import 'package:statuses/i18n/translations.g.dart';

final List<_FrameTiming> _frameTimings = [];
bool _timingCallbackRegistered = false;

class _FrameTiming {
  final int build;
  final int raster;
  final int total;
  _FrameTiming(this.build, this.raster, this.total);
}

void _registerFrameTiming() {
  if (_timingCallbackRegistered) return;
  _timingCallbackRegistered = true;
  WidgetsBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      final buildMs = t.buildDuration.inMicroseconds ~/ 1000;
      final rasterMs = t.rasterDuration.inMicroseconds ~/ 1000;
      final totalMs =
          (t.buildDuration.inMicroseconds + t.rasterDuration.inMicroseconds) ~/
              1000;
      _frameTimings.add(_FrameTiming(buildMs, rasterMs, totalMs));

      if (totalMs > 16) {
        var flag = '';
        if (totalMs > 100) {
          flag = ' <<<< CRITICO';
        } else if (totalMs > 50) {
          flag = ' <<< ALTO';
        } else if (totalMs > 33) {
          flag = ' << MEDIO';
        } else if (totalMs > 16) {
          flag = ' < LEVE';
        }
        debugPrint(
            '[FRAME] build=${buildMs}ms raster=${rasterMs}ms total=${totalMs}ms$flag');
      }
    }
  });
}

void printFrameSummary() {
  if (_frameTimings.isEmpty) return;
  _frameTimings.sort((a, b) => b.total.compareTo(a.total));
  debugPrint('===== FRAME SUMMARY =====');
  debugPrint('Total frames capturados: ${_frameTimings.length}');
  debugPrint('Top 5 frames más lentos:');
  for (var i = 0;
      i < (_frameTimings.length > 5 ? 5 : _frameTimings.length);
      i++) {
    final f = _frameTimings[i];
    debugPrint(
        '  #${i + 1}: build=${f.build}ms raster=${f.raster}ms total=${f.total}ms');
  }
  final over16 = _frameTimings.where((f) => f.total > 16).length;
  final over33 = _frameTimings.where((f) => f.total > 33).length;
  final over50 = _frameTimings.where((f) => f.total > 50).length;
  final over100 = _frameTimings.where((f) => f.total > 100).length;
  debugPrint(
      'Frames >16ms: $over16  >33ms: $over33  >50ms: $over50  >100ms: $over100');
  debugPrint('=========================');
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _registerFrameTiming();
    debugPrint('[PERF] AppShell.initState');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[PERF] AppShell postFrameCallback: ejecutando loadStatuses');
      context.read<StatusNotifier>().loadStatuses().catchError((Object error) {
        debugPrint('Failed to load statuses: $error');
      });
      unawaited(context.read<DownloadNotifier>().loadSavedStatuses());
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    printFrameSummary();
    super.dispose();
  }

  void _onDestinationSelected(int index) {
    if (index != _currentIndex) {
      setState(() => _currentIndex = index);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(index);
      }
    }
    if (index == 2) {
      final stickerNotifier = context.read<StickerNotifier>();
      if (!stickerNotifier.hasLoadedStickers && !stickerNotifier.isLoading) {
        unawaited(stickerNotifier.loadStickers());
      }
    } else if (index == 3) {
      final documentNotifier = context.read<DocumentNotifier>();
      if (!documentNotifier.hasLoadedDocuments && !documentNotifier.isLoading) {
        unawaited(documentNotifier.loadDocuments());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final buildSw = Stopwatch()..start();
    final t = Translations.of(context);
    final statusCount = context.select<StatusNotifier, int>(
      (n) => n.statusCount,
    );
    final savedCount = context.select<DownloadNotifier, int>(
      (n) => n.savedCount,
    );
    final result = Scaffold(
      appBar: AppBar(
        title: Text(
          t.app.title,
          style: const TextStyle(
            fontFamily: 'Montserrat',
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        centerTitle: false,
        actions: [
          PopupMenuButton<int>(
            tooltip: t.nav.more_options,
            position: PopupMenuPosition.under,
            offset: const Offset(0, 8),
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkPopupMenu
                : null,
            onSelected: (_) => Navigator.of(context).pushNamed('/settings'),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 0,
                child: Text(t.settings.title),
              ),
            ],
          ),
        ],
        bottom: _currentIndex >= 2
            ? null
            : const PreferredSize(
                preferredSize: Size.fromHeight(48),
                child: RepaintBoundary(
                  child: FilterChips(),
                ),
              ),
      ),
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _KeepAliveTab(
            isActive: _currentIndex == 0,
            child: const _StatusView(),
          ),
          _KeepAliveTab(
            isActive: _currentIndex == 1,
            child: const SavedStatusesScreen(loadOnInit: false),
          ),
          _KeepAliveTab(
            isActive: _currentIndex == 2,
            child: const StickerScreen(),
          ),
          _KeepAliveTab(
            isActive: _currentIndex == 3,
            child: const DocumentsScreen(),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: statusCount > 0,
              label: Text(statusCount > 99 ? '99+' : '$statusCount'),
              child: const _StatusRingIcon(isActive: false),
            ),
            selectedIcon: Badge(
              isLabelVisible: statusCount > 0,
              label: Text(statusCount > 99 ? '99+' : '$statusCount'),
              child: const _StatusRingIcon(isActive: true),
            ),
            label: t.nav.statuses,
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: savedCount > 0,
              label: Text(savedCount > 99 ? '99+' : '$savedCount'),
              child: const Icon(Icons.download_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: savedCount > 0,
              label: Text(savedCount > 99 ? '99+' : '$savedCount'),
              child: const Icon(Icons.download_rounded),
            ),
            label: t.nav.saved,
          ),
          NavigationDestination(
            icon: const Icon(Icons.sticky_note_2_outlined),
            selectedIcon: const Icon(Icons.sticky_note_2),
            label: t.nav.stickers,
          ),
          NavigationDestination(
            icon: const Icon(Icons.folder_outlined),
            selectedIcon: const Icon(Icons.folder_rounded),
            label: t.nav.documents,
          ),
        ],
      ),
    );
    buildSw.stop();
    if (buildSw.elapsedMilliseconds > 5) {
      debugPrint(
          '[PERF] AppShell.build: ${buildSw.elapsedMilliseconds}ms (statusCount=$statusCount)');
    }
    return result;
  }
}

class _StatusRingIcon extends StatelessWidget {
  final bool isActive;

  const _StatusRingIcon({required this.isActive});

  @override
  Widget build(BuildContext context) {
    final color =
        isActive ? AppColors.accent(context) : AppColors.mutedText(context);
    return Semantics(
      label: Translations.of(context).nav.statuses,
      child: SizedBox(
        width: 28,
        height: 28,
        child: CustomPaint(
          painter: _StatusRingPainter(color: color, isActive: isActive),
        ),
      ),
    );
  }
}

class _StatusRingPainter extends CustomPainter {
  final Color color;
  final bool isActive;

  _StatusRingPainter({required this.color, required this.isActive});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = size.width * 0.085;
    final outerRadius = size.width / 2 - strokeWidth / 2 - 0.5;
    final innerRadius = outerRadius * 0.6;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Dos aros concéntricos abiertos, como el logo de Estados de WhatsApp.
    const outerGap = 0.62;
    const innerGap = 0.9;
    final rotation = isActive ? 0.18 : 0.0;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      -math.pi / 4 + outerGap / 2 + rotation,
      2 * math.pi - outerGap,
      false,
      paint,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerRadius),
      3 * math.pi / 4 + innerGap / 2 + rotation,
      2 * math.pi - innerGap,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_StatusRingPainter oldDelegate) =>
      oldDelegate.isActive != isActive || oldDelegate.color != color;
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({
    required this.isActive,
    required this.child,
  });

  final bool isActive;
  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Las pestañas ocultas siguen montadas por keep-alive, por lo que deben
    // quedar fuera del árbol de foco igual que con IndexedStack.
    return ExcludeFocus(excluding: !widget.isActive, child: widget.child);
  }
}

class _StatusView extends StatelessWidget {
  const _StatusView();

  @override
  Widget build(BuildContext context) {
    final buildSw = Stopwatch()..start();
    final viewMode = context.select<StatusNotifier, ViewMode>(
      (n) => n.viewMode,
    );
    final needsSaf = context.select<StatusNotifier, bool>(
      (n) => n.needsSafFallback,
    );
    final result = RepaintBoundary(
      child: viewMode == ViewMode.grid
          ? StatusGridScreen(needsSafFallback: needsSaf)
          : StatusListScreen(needsSafFallback: needsSaf),
    );
    buildSw.stop();
    if (buildSw.elapsedMilliseconds > 2) {
      debugPrint('[PERF] _StatusView.build: ${buildSw.elapsedMilliseconds}ms');
    }
    return result;
  }
}
