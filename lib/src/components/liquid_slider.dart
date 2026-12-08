import 'package:flutter/material.dart';

import '../backdrop/glass_effects.dart';
import '../backdrop/glass_highlight.dart';
import '../backdrop/glass_shadow.dart';
import '../backdrop/liquid_glass.dart';
import 'damped_drag_animation.dart';

/// 液态玻璃滑动条组件。
///
/// 采用零死区滑块指针追踪、轨道点击平滑跳转与五通道阻尼弹簧，
/// 按压时滑块放大为透明折射透镜并随拖拽速度产生液态拉伸形变。
class LiquidSlider extends StatefulWidget {
  /// 创建液态玻璃滑动条。
  ///
  /// [value] 为当前值，[onChanged] 为值变更回调，[min] 与 [max] 定义有效值域，
  /// [visibilityThreshold] 为数值弹簧收敛阈值（默认 `0.001`）。
  const LiquidSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.visibilityThreshold = 0.001,
    this.backdropKey,
  })  : assert(max > min),
        assert(visibilityThreshold > 0.0);

  /// 当前值。
  final double value;

  /// 值变更回调。
  final ValueChanged<double> onChanged;

  /// 最小值。
  final double min;

  /// 最大值。
  final double max;

  /// 数值弹簧收敛阈值（默认 `0.001`）。
  final double visibilityThreshold;

  /// 可选背景共享标识。
  final BackdropKey? backdropKey;

  @override
  State<LiquidSlider> createState() => _LiquidSliderState();
}

class _LiquidSliderState extends State<LiquidSlider>
    with TickerProviderStateMixin {
  static const double _trackHeight = 6.0;
  static const double _thumbWidth = 40.0;
  static const double _thumbHeight = 24.0;

  late final DampedDragAnimation _dragAnimation;
  int? _activePointerId;
  bool _didDrag = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.value.clamp(widget.min, widget.max);
    _dragAnimation = DampedDragAnimation(
      vsync: this,
      initialValue: initial,
      minValue: widget.min,
      maxValue: widget.max,
      visibilityThreshold: widget.visibilityThreshold,
      initialScale: 1.0,
      pressedScale: 1.5,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final clamped = widget.value.clamp(widget.min, widget.max);
    if (_activePointerId == null &&
        (_dragAnimation.targetValue - clamped).abs() > 1e-6) {
      _dragAnimation.updateValue(clamped);
    }
  }

  @override
  void dispose() {
    _dragAnimation.dispose();
    super.dispose();
  }

  double _valueFromLocalX(double localX, double trackWidth, bool isLtr) {
    final fraction = (localX / trackWidth).clamp(0.0, 1.0);
    return isLtr
        ? widget.min + (widget.max - widget.min) * fraction
        : widget.max - (widget.max - widget.min) * fraction;
  }

  void _handleThumbPointerDown(PointerDownEvent event) {
    if (_activePointerId != null) return;
    _activePointerId = event.pointer;
    _didDrag = false;
    _dragAnimation.press();
  }

  void _handleThumbPointerMove(
    PointerMoveEvent event,
    double trackWidth,
    bool isLtr,
  ) {
    if (event.pointer != _activePointerId) return;
    final dx = event.delta.dx;
    if (dx == 0.0) return;

    if (!_didDrag) {
      _didDrag = true;
    }

    final delta = (widget.max - widget.min) * (dx / trackWidth);
    final nextValue = (isLtr
            ? _dragAnimation.targetValue + delta
            : _dragAnimation.targetValue - delta)
        .clamp(widget.min, widget.max);
    _dragAnimation.updateValue(nextValue);
    widget.onChanged(nextValue);
  }

  void _handleThumbPointerEnd(int pointerId) {
    if (pointerId != _activePointerId) return;
    _activePointerId = null;
    if (_didDrag) {
      widget.onChanged(_dragAnimation.targetValue);
    }
    _dragAnimation.release();
  }

  void _handleTrackTapUp(
    TapUpDetails details,
    double trackWidth,
    bool isLtr,
  ) {
    if (_activePointerId != null) return;
    final targetValue =
        _valueFromLocalX(details.localPosition.dx, trackWidth, isLtr);
    _dragAnimation.animateToValue(targetValue);
    widget.onChanged(targetValue);
  }

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final accentColor =
        isLightTheme ? const Color(0xFF0088FF) : const Color(0xFF0091FF);
    final trackColor = isLightTheme
        ? const Color(0xFF787878).withValues(alpha: 0.2)
        : const Color(0xFF787880).withValues(alpha: 0.36);
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final range = widget.max - widget.min;
    final step = range * 0.1;
    final currentPercent =
        (((widget.value - widget.min) / range).clamp(0.0, 1.0) * 100).round();
    final increasedPercent =
        (((widget.value + step - widget.min) / range).clamp(0.0, 1.0) * 100)
            .round();
    final decreasedPercent =
        (((widget.value - step - widget.min) / range).clamp(0.0, 1.0) * 100)
            .round();

    return Semantics(
      slider: true,
      value: '$currentPercent%',
      increasedValue: '$increasedPercent%',
      decreasedValue: '$decreasedPercent%',
      onIncrease: () {
        final next = (widget.value + step).clamp(widget.min, widget.max);
        _dragAnimation.animateToValue(next);
        widget.onChanged(next);
      },
      onDecrease: () {
        final next = (widget.value - step).clamp(widget.min, widget.max);
        _dragAnimation.animateToValue(next);
        widget.onChanged(next);
      },
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final trackWidth =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 280.0;

          return AnimatedBuilder(
            animation: _dragAnimation,
            builder: (BuildContext context, _) {
              final progress = _dragAnimation.pressProgress;
              final fraction = _dragAnimation.progress;
              final activeTrackWidth = (trackWidth * fraction).roundToDouble();

              final thumbStart = (-_thumbWidth * 0.5 + trackWidth * fraction)
                  .clamp(-_thumbWidth * 0.25, trackWidth - _thumbWidth * 0.75);

              final v = _dragAnimation.velocity / 10.0;
              final scaleX =
                  _dragAnimation.scaleX / (1.0 - (v * 0.75).clamp(-0.2, 0.2));
              final scaleY =
                  _dragAnimation.scaleY * (1.0 - (v * 0.25).clamp(-0.2, 0.2));

              final transform = Matrix4.identity()
                ..scaleByDouble(scaleX, scaleY, 1.0, 1.0);

              // 静止纯白态表面完全不透明，跳过不可见的离屏高斯模糊以降低 GPU 开销
              final blurEffect = progress <= 0.001
                  ? GlassBlur.none
                  : GlassBlur(radius: 8.0 * (1.0 - progress));

              return SizedBox(
                width: trackWidth,
                height: _thumbHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: AlignmentDirectional.centerStart,
                  children: <Widget>[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (TapUpDetails details) =>
                          _handleTrackTapUp(details, trackWidth, isLtr),
                      child: SizedBox(
                        width: trackWidth,
                        height: _thumbHeight,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SizedBox(
                            width: trackWidth,
                            height: _trackHeight,
                            child: Stack(
                              alignment: AlignmentDirectional.centerStart,
                              children: <Widget>[
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: trackColor,
                                    borderRadius: BorderRadius.circular(
                                      _trackHeight * 0.5,
                                    ),
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                                if (activeTrackWidth > 0.0)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: accentColor,
                                      borderRadius: BorderRadius.circular(
                                        _trackHeight * 0.5,
                                      ),
                                    ),
                                    child: SizedBox(
                                      width: activeTrackWidth,
                                      height: _trackHeight,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      start: thumbStart,
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: _handleThumbPointerDown,
                        onPointerMove: (PointerMoveEvent event) =>
                            _handleThumbPointerMove(event, trackWidth, isLtr),
                        onPointerUp: (PointerUpEvent event) =>
                            _handleThumbPointerEnd(event.pointer),
                        onPointerCancel: (PointerCancelEvent event) =>
                            _handleThumbPointerEnd(event.pointer),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          // 占位消费点击与水平拖拽竞技场，防止穿透轨道点击或被滚动容器抢占
                          onTap: () {},
                          onHorizontalDragStart: (_) {},
                          onHorizontalDragUpdate: (_) {},
                          onHorizontalDragEnd: (_) {},
                          child: Transform(
                            alignment: Alignment.center,
                            transform: transform,
                            child: LiquidGlass(
                              borderRadius:
                                  BorderRadius.circular(_thumbHeight * 0.5),
                              effects: GlassEffects(
                                blur: blurEffect,
                                lens: GlassLens(
                                  refractionHeight: 10.0 * progress,
                                  refractionAmount: 14.0 * progress,
                                  enableChromaticAberration: true,
                                ),
                              ),
                              highlight: GlassHighlight(
                                width: 0.5 / 1.5,
                                blurRadius: 0.25 / 1.5,
                                alpha: progress,
                                style: const AmbientHighlightStyle(),
                              ),
                              shadow: const GlassShadow(
                                radius: 4.0,
                                offset: Offset(0.0, 4.0 / 6.0),
                                color: Color(0x0D000000),
                              ),
                              innerShadow: GlassInnerShadow(
                                radius: 4.0 * progress,
                                offset: Offset(0.0, 4.0 * progress),
                                alpha: progress,
                              ),
                              surfaceColor: Colors.white.withValues(
                                alpha: (1.0 - progress).clamp(0.0, 1.0),
                              ),
                              backdropKey: widget.backdropKey,
                              child: const SizedBox(
                                width: _thumbWidth,
                                height: _thumbHeight,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
