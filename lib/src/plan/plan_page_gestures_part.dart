part of 'plan_page.dart';

extension _PlanPageGestures on _PlanPageState {
  /// 原始指针位移：水平识别器只上报 dx，斜率判定必须自己累计 dy。
  void _onPointerDown(PointerDownEvent event) {
    _dragDx = 0;
    _dragDy = 0;
  }

  void _onPointerMove(PointerMoveEvent event) {
    _dragDx += event.delta.dx;
    _dragDy += event.delta.dy;
  }

  /// Windows 精确触控板的双指横滑只发 pan/zoom 事件，没有 PointerMove。
  void _onPointerPanZoomStart(PointerPanZoomStartEvent event) {
    _dragDx = 0;
    _dragDy = 0;
  }

  void _onPointerPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    _dragDx += event.panDelta.dx;
    _dragDy += event.panDelta.dy;
  }

  /// 跟手随动：页内 Listener 先累计位移，同一帧的 drag update 随后到达。
  ///
  /// 斜滑（|dx| 未超过 1.5|dy|）不跟手，避免上下滚动时页面左右晃。
  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (!_isDragging) return;
    if (_dragDx.abs() <= _dragDy.abs() * 1.5) return;
    if (!_pageController.hasClients) return;
    final ScrollPosition position = _pageController.position;
    if (!position.hasContentDimensions) return;
    _pageController.jumpTo(
      (_dragStartPixels - _dragDx)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble(),
    );
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _isDragging = true;
    _dragStartPage = _pageOf(_view);
    _dragStartPixels =
        _pageController.hasClients && _pageController.position.hasPixels
        ? _pageController.position.pixels
        : 0.0;
  }

  /// 定案门槛：水平位移 >24dp 且 |dx| > 1.5|dy| 才翻页。
  /// 斜滑、短拖、以及点按造成的微小位移都停在原页。
  void _onHorizontalDragEnd(DragEndDetails details) {
    final double dx = _dragDx;
    final double dy = _dragDy.abs();
    final int startPage = _dragStartPage;
    _isDragging = false;
    _dragDx = 0;
    _dragDy = 0;
    if (dx.abs() <= 24 || dx.abs() <= dy * 1.5) {
      _settleToPage(startPage);
      return;
    }
    final int target = (startPage + (dx < 0 ? 1 : -1)).clamp(0, 1);
    _settleToPage(target);
  }

  /// 取消未必来自一次已成立的横拖：普通点按也会走到这里（识别器还在
  /// 「可能」状态就被抬起），此时没有起点页可回，直接清位移即可。
  void _onHorizontalDragCancel() {
    final bool wasDragging = _isDragging;
    final int startPage = _dragStartPage;
    _isDragging = false;
    _dragDx = 0;
    _dragDy = 0;
    if (!wasDragging) return;
    _settleToPage(startPage);
  }

  /// 收尾吸附：先同步分段按钮，再按真实页码决定是否补吸附动画。
  void _settleToPage(int target) {
    final _PlanView next = _viewOfPage(target);
    if (_view != next) updateState(() => _view = next);
    if (!_pageController.hasClients) return;
    final double targetPage = target.toDouble();
    final double current = _pageController.page ?? targetPage;
    if ((current - targetPage).abs() > 0.001) {
      _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// 滚轮/快捷键的一步翻页：两端钳位，不循环。
  void _stepView(int step) {
    final int current = _pageOf(_view);
    final int next = (current + step).clamp(0, 1);
    if (next == current) return;
    _selectView(_viewOfPage(next));
  }

  void _selectView(_PlanView next) {
    if (_view == next) return;
    updateState(() => _view = next);
    if (!_pageController.hasClients) return;
    final int target = _pageOf(next);
    final double targetPage = target.toDouble();
    final double current = _pageController.page ?? targetPage;
    // 跟手滑到中途时页码可能已经取整到目标页，但视觉上仍在两页之间；
    // 必须按真实像素判断，否则吸附动画会被跳过。
    if ((current - targetPage).abs() < 0.001) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  /// 拖动中的中途页码不改写分段按钮：收尾统一由 [_settleToPage] 同步。
  void _onPageChanged(int page) {
    if (_isDragging) return;
    final _PlanView next = _viewOfPage(page);
    if (_view == next) return;
    updateState(() => _view = next);
  }
}
