part of 'national_focus_shared_widgets.dart';

class NationalFocusTreeCanvasScale extends InheritedWidget {
  const NationalFocusTreeCanvasScale({
    super.key,
    required this.scale,
    required super.child,
  });

  final double scale;

  static double of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NationalFocusTreeCanvasScale>()
          ?.scale ??
      1;

  @override
  bool updateShouldNotify(NationalFocusTreeCanvasScale oldWidget) =>
      oldWidget.scale != scale;
}

/// 实时主树画布的最小视口高度；历史冻结树不参与。
const double nationalFocusTreeCanvasMinHeight = 360.0;

/// 全幅画布：单指触摸即可平移，双指捏合缩放；Windows 桌面右下角另有
/// 不抢视线的缩放簇（`- / 100% / + / 适应屏幕`）。
///
/// 画布表面只有 `surfaceContainerLow` 底色，不再带圆角与边框：主树铺满
/// 整个视口，画布边界由屏幕边缘而不是一条描边定义。
class NationalFocusTreeCanvas extends StatefulWidget {
  const NationalFocusTreeCanvas({
    super.key,
    required this.treeWidth,
    required this.treeHeight,
    required this.child,
    this.minimumFitScale = 0,
    this.fitViewportToContent = false,
    this.fillViewport = false,
    this.immersive = false,
  });

  final double treeWidth;
  final double treeHeight;
  final Widget child;

  /// 初始取景允许的最小可读比例。0 表示只按全览拟合缩小、绝不放大；
  /// 历史快照保持全览，实时树的简洁与详细视图都传入可读下限，显式
  /// 「适应屏幕」仍按全览拟合。
  final double minimumFitScale;

  /// 视口高度是否贴合初始比例下实际渲染的内容高度。历史快照据此不再按
  /// 未缩放的树高在内容上下留下整条空白带。
  final bool fitViewportToContent;

  /// 视口是否填满父级给出的剩余高度（实时主树）。
  final bool fillViewport;

  /// 是否处于沉浸画布态；沉浸态下桌面端同时收起右下缩放簇。
  final bool immersive;

  @override
  State<NationalFocusTreeCanvas> createState() =>
      NationalFocusTreeCanvasState();
}

class NationalFocusTreeCanvasState extends State<NationalFocusTreeCanvas> {
  final GlobalKey _gestureKey = GlobalKey();
  final TransformationController _transform = TransformationController();
  final ValueNotifier<double> _scaleNotifier = ValueNotifier<double>(1);
  double _scale = 1;
  double _gestureStartScale = 1;
  Offset _gestureSceneFocal = Offset.zero;
  Size? _viewport;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_syncScale);
  }

  @override
  void didUpdateWidget(covariant NationalFocusTreeCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.treeWidth != widget.treeWidth ||
        oldWidget.treeHeight != widget.treeHeight) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _viewport != null) _fit(_viewport!);
      });
    }
  }

  void _syncScale() {
    // The canvas only scales in X/Y. Matrix4's max-axis helper includes Z=1,
    // so it reports 100% for every fitted tree below 100%.
    final scale = _transform.value.entry(0, 0).abs();
    _scale = scale;
    _scaleNotifier.value = scale;
  }

  @override
  void dispose() {
    _transform.removeListener(_syncScale);
    _scaleNotifier.dispose();
    _transform.dispose();
    super.dispose();
  }

  /// 右侧工具坞的「适应屏幕」入口：回到整树全览。
  void fitViewport() {
    final viewport = _viewport;
    if (viewport != null) _fit(viewport, fitAll: true);
  }

  void _onGestureStart(ScaleStartDetails details) {
    _gestureStartScale = _scale;
    _gestureSceneFocal = _transform.toScene(details.localFocalPoint);
  }

  /// 单指触摸拖拽平移，双指同时平移与缩放：不再把单指让给外层滚动视图。
  void _onGestureUpdate(ScaleUpdateDetails details) {
    final viewport = _viewport;
    if (viewport == null) return;
    final next = (_gestureStartScale * details.scale).clamp(
      _minimumScale(viewport),
      3.0,
    );
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        details.localFocalPoint.dx - _gestureSceneFocal.dx * next,
        details.localFocalPoint.dy - _gestureSceneFocal.dy * next,
        0,
        1,
      )
      ..scaleByDouble(next, next, 1, 1);
  }

  void _zoomBy(double factor) {
    final viewport = _viewport;
    if (viewport == null) return;
    _zoomAt(Offset(viewport.width / 2, viewport.height / 2), factor);
  }

  void _zoomAt(Offset focal, double factor) {
    final viewport = _viewport;
    if (viewport == null) return;
    final next = (_scale * factor).clamp(_minimumScale(viewport), 3.0);
    final sceneFocal = _transform.toScene(focal);
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        focal.dx - sceneFocal.dx * next,
        focal.dy - sceneFocal.dy * next,
        0,
        1,
      )
      ..scaleByDouble(next, next, 1, 1);
  }

  /// 全览拟合比例：把整棵树放进视口，不套用可读下限。
  ///
  /// 「适应屏幕」按这个比例取景，保证宽兄弟与高森林都能完整看到。
  double _fitAllScale(Size viewport) => math.min(
    1.0,
    math.min(
      math.max(1, viewport.width - 24) / widget.treeWidth,
      math.max(1, viewport.height - 24) / widget.treeHeight,
    ),
  );

  /// 初始取景比例：在全览比例之上套用可读下限。
  double _initialFitScale(Size viewport) =>
      math.max(_fitAllScale(viewport), widget.minimumFitScale.clamp(0.0, 1.0));

  double _minimumScale(Size viewport) =>
      math.min(0.01, _initialFitScale(viewport));

  /// 可读初始取景在内容超出视口时使用的统一外缘留白，与全览拟合的
  /// 24dp 内缩同源（左右各 12dp）。
  static const double _readableStartInset = PactaSpacing.md;

  void _fit(Size viewport, {bool fitAll = false}) {
    _viewport = viewport;
    final fitAllScale = _fitAllScale(viewport);
    final scale = fitAll ? fitAllScale : _initialFitScale(viewport);
    // 可读下限把比例抬到大于全览比例时，内容必然在至少一个方向溢出。
    // 此时取景从第一棵根 / 左上开始，而不是落在整树几何中心；未溢出的
    // 方向仍居中，保持小森林与全览取景的既有观感。
    final readableStart = !fitAll && scale > fitAllScale + 0.0001;
    final scaledWidth = widget.treeWidth * scale;
    final scaledHeight = widget.treeHeight * scale;
    final dx = readableStart && scaledWidth > viewport.width
        ? _readableStartInset
        : (viewport.width - scaledWidth) / 2;
    final dy = readableStart && scaledHeight > viewport.height
        ? _readableStartInset
        : (viewport.height - scaledHeight) / 2;
    _transform.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    _scale = scale;
    _scaleNotifier.value = scale;
  }

  bool get _isDesktop => switch (Theme.of(context).platform) {
    TargetPlatform.windows ||
    TargetPlatform.linux ||
    TargetPlatform.macOS => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final availableHeight = (MediaQuery.sizeOf(context).height * 0.65).clamp(
        360.0,
        720.0,
      );
      // 视口高度必须按初始取景比例换算后的渲染高度计算，而不是未缩放的
      // 树高：详细视图在 2.0× 字号下初始只有 0.425×，原树高 420dp 会
      // 留下 444dp 视口，在约 179dp 的渲染内容上下各空出约 120dp。
      final widthFitScale = math.min(
        1.0,
        math.max(1.0, constraints.maxWidth - 24) / widget.treeWidth,
      );
      final initialContentScale = math.max(
        widthFitScale,
        widget.minimumFitScale.clamp(0.0, 1.0),
      );
      final viewport = Size(
        constraints.maxWidth,
        widget.fillViewport && constraints.hasBoundedHeight
            ? math.max(nationalFocusTreeCanvasMinHeight, constraints.maxHeight)
            : widget.fitViewportToContent
            ? (widget.treeHeight * initialContentScale + 24).clamp(
                200.0,
                availableHeight,
              )
            : availableHeight,
      );
      if (_viewport != viewport) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fit(viewport);
        });
      }
      final showZoomCluster = _isDesktop && !widget.immersive;
      final showFitOnly = !_isDesktop && widget.fitViewportToContent;
      return DecoratedBox(
        // 全幅画布只有底色：没有圆角、没有描边，边界就是屏幕边缘。
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
        ),
        child: SizedBox(
          height: viewport.height,
          child: Stack(
            children: [
              Listener(
                onPointerSignal: (event) {
                  if (event is! PointerScrollEvent ||
                      !HardwareKeyboard.instance.isControlPressed) {
                    return;
                  }
                  GestureBinding.instance.pointerSignalResolver.register(
                    event,
                    (resolved) {
                      final renderBox = _gestureKey.currentContext
                          ?.findRenderObject();
                      if (renderBox is! RenderBox) return;
                      final focal = renderBox.globalToLocal(resolved.position);
                      _zoomAt(focal, math.exp(-event.scrollDelta.dy / 200));
                    },
                  );
                },
                child: ClipRect(
                  child: RawGestureDetector(
                    key: _gestureKey,
                    behavior: HitTestBehavior.opaque,
                    gestures: {
                      ScaleGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                            ScaleGestureRecognizer
                          >(
                            () => ScaleGestureRecognizer(),
                            (recognizer) => recognizer
                              ..onStart = _onGestureStart
                              ..onUpdate = _onGestureUpdate,
                          ),
                    },
                    child: SizedBox.expand(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            child: ValueListenableBuilder<Matrix4>(
                              valueListenable: _transform,
                              builder: (context, matrix, _) => Transform(
                                key: const ValueKey('national-focus-canvas'),
                                transform: matrix,
                                // 平移/缩放每帧只改矩阵；缓存子树图层后，
                                // 整棵树不会跟着逐帧重绘。
                                child: RepaintBoundary(
                                  child: SizedBox(
                                    width: widget.treeWidth,
                                    height: widget.treeHeight,
                                    child: NationalFocusTreeCanvasScale(
                                      scale: _scale,
                                      child: widget.child,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (showZoomCluster)
                Positioned(
                  bottom: 8 + PactaSpacing.bottomBarInset(context),
                  right: 8,
                  child: _buildZoomCluster(context),
                ),
              if (showFitOnly)
                Positioned(
                  bottom: 8 + PactaSpacing.bottomBarInset(context),
                  right: 8,
                  child: _CanvasFitButton(onPressed: fitViewport),
                ),
            ],
          ),
        ),
      );
    },
  );

  /// Windows 桌面不把缩放藏进底部边缘：右下角一小簇 `- / 100% / + / 适应屏幕`。
  Widget _buildZoomCluster(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('national-focus-zoom-controls'),
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      clipBehavior: Clip.antiAlias,
      shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '缩小画布',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.remove, size: PactaIconSizes.sm),
            onPressed: () => _zoomBy(1 / 1.18),
          ),
          ValueListenableBuilder<double>(
            valueListenable: _scaleNotifier,
            builder: (context, scale, _) => SizedBox(
              width: 48,
              child: Text(
                '${(scale * 100).round()}%',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '放大画布',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.add, size: PactaIconSizes.sm),
            onPressed: () => _zoomBy(1.18),
          ),
          IconButton(
            tooltip: '适应屏幕',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.fit_screen, size: PactaIconSizes.sm),
            onPressed: fitViewport,
          ),
        ],
      ),
    );
  }
}

/// 历史冻结树在移动端的全览按钮：主树把同名入口收进右侧工具坞，这里只
/// 保留这一个不可省的取景恢复控件。
class _CanvasFitButton extends StatelessWidget {
  const _CanvasFitButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      elevation: 2,
      shadowColor: colors.shadow,
      clipBehavior: Clip.antiAlias,
      shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
      child: IconButton(
        tooltip: '适应屏幕',
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: const Icon(Icons.fit_screen, size: PactaIconSizes.md),
        onPressed: onPressed,
      ),
    );
  }
}
