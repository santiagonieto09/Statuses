import 'package:material_ui/material_ui.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/ui/theme/app_theme.dart';

class ShimmerLoading extends StatefulWidget {
  /// Cantidad de placeholders. Si es null se calcula para llenar la pantalla.
  final int? itemCount;

  /// Separación entre celdas. Por defecto 4, igual que la cuadrícula real.
  final double? separator;

  final bool showAppBar;

  /// true para cuadrícula (fotos/videos), false para lista.
  final bool isGrid;

  /// Columnas de la cuadrícula. 0 = automático (3 vertical, 5 horizontal).
  final int shimmerColumns;

  const ShimmerLoading({
    super.key,
    this.itemCount,
    this.separator,
    this.showAppBar = false,
    this.isGrid = true,
    this.shimmerColumns = 0,
  });

  @override
  State<ShimmerLoading> createState() => _ShimmerLoadingState();
}

class _ShimmerLoadingState extends State<ShimmerLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  int _buildCount = 0;

  @override
  void initState() {
    super.initState();
    final sw = Stopwatch()..start();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _animation = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
    sw.stop();
    if (sw.elapsedMicroseconds > 200) {
      debugPrint(
          '[PERF] ShimmerLoading initState: ${sw.elapsedMicroseconds}us');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _buildCount++;
    final buildSw = Stopwatch()..start();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? AppColors.skeletonDarkBase
        : AppColors.skeletonLightBase;
    final shimmerColor = isDark
        ? AppColors.skeletonDarkHighlight
        : AppColors.skeletonLightHighlight;

    final content = widget.showAppBar
        ? Column(
            children: [
              _buildAppBarShimmer(baseColor),
              const SizedBox(height: 8),
              Expanded(
                child: widget.isGrid
                    ? _buildGrid(baseColor)
                    : _buildList(baseColor),
              ),
            ],
          )
        : widget.isGrid
            ? _buildGrid(baseColor)
            : _buildList(baseColor);

    final shimmerWidget = AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return _ShimmerMask(
          animation: _animation,
          baseColor: baseColor,
          shimmerColor: shimmerColor,
          child: child!,
        );
      },
      child: content,
    );

    buildSw.stop();
    if (buildSw.elapsedMilliseconds > 3) {
      debugPrint(
          '[PERF] ShimmerLoading.build #$_buildCount: ${buildSw.elapsedMilliseconds}ms');
    }
    return shimmerWidget;
  }

  Widget _buildAppBarShimmer(Color baseColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildShimmerBlock(width: 120, height: 16, baseColor: baseColor),
          const SizedBox(height: 8),
          _buildShimmerBlock(
              width: double.infinity, height: 14, baseColor: baseColor),
        ],
      ),
    );
  }

  /// Cuadrícula con las mismas medidas que [StatusGridScreen]:
  /// padding de 4, separación de 4 y celdas cuadradas.
  Widget _buildGrid(Color baseColor) {
    final spacing = widget.separator ?? 4.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = widget.shimmerColumns > 0
            ? widget.shimmerColumns
            : (constraints.maxWidth > constraints.maxHeight
                ? AppConstants.gridCrossAxisCountLandscape
                : AppConstants.gridCrossAxisCount);
        const padding = 4.0;

        var count = widget.itemCount ?? 12;
        if (widget.itemCount == null && constraints.hasBoundedHeight) {
          final tileWidth =
              (constraints.maxWidth - padding * 2 - spacing * (columns - 1)) /
                  columns;
          if (tileWidth > 0) {
            final rows = ((constraints.maxHeight - padding * 2 + spacing) /
                    (tileWidth + spacing))
                .ceil();
            count = rows * columns;
          }
        }
        count = count.clamp(0, 200);

        return GridView.builder(
          padding: const EdgeInsets.all(padding),
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
          ),
          itemCount: count,
          itemBuilder: (context, index) {
            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppShapes.smallRadius),
                color: baseColor,
              ),
            );
          },
        );
      },
    );
  }

  /// Filas con la altura de un [ListTile] para la vista de lista.
  Widget _buildList(Color baseColor) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const rowExtent = 64.0;
        var count = widget.itemCount ?? 8;
        if (widget.itemCount == null && constraints.hasBoundedHeight) {
          count = (constraints.maxHeight / rowExtent).ceil();
        }
        count = count.clamp(0, 100);

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 4),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: count,
          itemBuilder: (context, index) {
            return SizedBox(
              height: rowExtent,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    _buildShimmerBlock(
                      width: 48,
                      height: 48,
                      radius: AppShapes.smallRadius,
                      baseColor: baseColor,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildShimmerBlock(
                            width: double.infinity,
                            height: 12,
                            baseColor: baseColor,
                          ),
                          const SizedBox(height: 8),
                          FractionallySizedBox(
                            widthFactor: 0.45,
                            child: _buildShimmerBlock(
                              width: double.infinity,
                              height: 10,
                              baseColor: baseColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildShimmerBlock({
    required double width,
    required double height,
    required Color baseColor,
    double radius = 4,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: baseColor,
      ),
    );
  }
}

class _ShimmerMask extends StatelessWidget {
  final Animation<double> animation;
  final Color baseColor;
  final Color shimmerColor;
  final Widget child;

  const _ShimmerMask({
    required this.animation,
    required this.baseColor,
    required this.shimmerColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) {
        return LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            baseColor,
            baseColor,
            shimmerColor,
            baseColor,
            baseColor,
          ],
          stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
          transform: _SlideTransform(animation.value),
        ).createShader(bounds);
      },
      blendMode: BlendMode.srcATop,
      child: child,
    );
  }
}

class _SlideTransform extends GradientTransform {
  final double value;

  const _SlideTransform(this.value);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * value, 0, 0);
  }
}
