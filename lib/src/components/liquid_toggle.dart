import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../backdrop/glass_effects.dart';
import '../backdrop/glass_highlight.dart';
import '../backdrop/glass_shadow.dart';
import '../backdrop/liquid_glass.dart';
import 'damped_drag_animation.dart';

/// 液态玻璃开关组件。
///
/// 采用零死区底层指针追踪与五通道阻尼弹簧，落指即放大并实时跟手滑动。
class LiquidToggle extends StatefulWidget {
  /// 创建液态玻璃开关。
  const LiquidToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.backdropKey,
  });

  /// 当前是否开启。
  final bool value;

  /// 状态变更回调。
  final ValueChanged<bool> onChanged;

  /// 可选背景共享标识。
  final BackdropKey? backdropKey;

  @override
  State<LiquidToggle> createState() => _LiquidToggleState();
}

class _LiquidToggleState extends State<LiquidToggle>
    with TickerProviderStateMixin {
  static const double _trackWidth = 64.0;
  static const double _trackHeight = 28.0;
  static const double _thumbWidth = 40.0;
  static const double _thumbHeight = 24.0;
  static const double _dragWidth = 20.0;
  static const double _padding = 2.0;
  static const double _hitPadding = 10.0;

  late final DampedDragAnimation _dragAnimation;
  double _fraction = 0.0;
  int? _activePointerId;
  bool _didDrag = false;
  double _accumulatedDragX = 0.0;

  @override
  void initState() {
    super.initState();
    _fraction = widget.value ? 1.0 : 0.0;
    _dragAnimation = DampedDragAnimation(
      vsync: this,
      initialValue: _fraction,
      minValue: 0.0,
      maxValue: 1.0,
      initialScale: 1.0,
      pressedScale: 1.5,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _activePointerId == null) {
      final target = widget.value ? 1.0 : 0.0;
      if (target != _fraction) {
        _fraction = target;
        _dragAnimation.animateToValue(target);
      }
    }
  }

  @override
  void dispose() {
    _dragAnimation.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointerId != null) return;
    _activePointerId = event.pointer;
    _didDrag = false;
    _accumulatedDragX = 0.0;
    _dragAnimation.press();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointerId) return;
    final dx = event.delta.dx;
    if (dx == 0.0) return;

    _accumulatedDragX += dx.abs();
    if (_accumulatedDragX > 3.0) {
      _didDrag = true;
    }

    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final delta = dx / _dragWidth;
    _fraction = (isLtr ? _fraction + delta : _fraction - delta).clamp(0.0, 1.0);
    _dragAnimation.updateValue(_fraction);
  }

  void _handlePointerEnd(int pointerId, {required bool canceled}) {
    if (pointerId != _activePointerId) return;
    _activePointerId = null;

    if (canceled) {
      _fraction = widget.value ? 1.0 : 0.0;
      _dragAnimation.updateValue(_fraction);
      _dragAnimation.release();
      return;
    }

    if (_didDrag) {
      _fraction = _dragAnimation.targetValue >= 0.5 ? 1.0 : 0.0;
      _dragAnimation.updateValue(_fraction);
      widget.onChanged(_fraction == 1.0);
      _didDrag = false;
    } else {
      final next = !widget.value;
      _fraction = next ? 1.0 : 0.0;
      _dragAnimation.updateValue(_fraction);
      widget.onChanged(next);
    }
    _dragAnimation.release();
  }

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final accentColor =
        isLightTheme ? const Color(0xFF34C759) : const Color(0xFF30D158);
    final trackColor = isLightTheme
        ? const Color(0xFF787878).withValues(alpha: 0.2)
        : const Color(0xFF787880).withValues(alpha: 0.36);
    final isLtr = Directionality.of(context) == TextDirection.ltr;

    return Semantics(
      toggled: widget.value,
      button: true,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: (PointerUpEvent e) =>
            _handlePointerEnd(e.pointer, canceled: false),
        onPointerCancel: (PointerCancelEvent e) =>
            _handlePointerEnd(e.pointer, canceled: true),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // 占位抢占水平拖拽竞技场，防止在滚动容器内拖动开关时被父级滚动抢走
          onHorizontalDragStart: (_) {},
          onHorizontalDragUpdate: (_) {},
          onHorizontalDragEnd: (_) {},
          child: Padding(
            padding: const EdgeInsets.all(_hitPadding),
            child: AnimatedBuilder(
              animation: _dragAnimation,
              builder: (BuildContext context, _) {
                final fraction = _dragAnimation.value.clamp(0.0, 1.0);
                final progress = _dragAnimation.pressProgress;
                final currentTrackColor =
                    Color.lerp(trackColor, accentColor, fraction)!;

                final v = _dragAnimation.velocity / 50.0;
                final scaleX =
                    _dragAnimation.scaleX / (1.0 - (v * 0.75).clamp(-0.2, 0.2));
                final scaleY =
                    _dragAnimation.scaleY * (1.0 - (v * 0.25).clamp(-0.2, 0.2));

                final tx = isLtr
                    ? ui.lerpDouble(_padding, _padding + _dragWidth, fraction)!
                    : ui.lerpDouble(
                        _trackWidth - _thumbWidth - _padding,
                        _trackWidth - _thumbWidth - _padding - _dragWidth,
                        fraction,
                      )!;

                final transform = Matrix4.identity()
                  ..scaleByDouble(scaleX, scaleY, 1.0, 1.0);

                return SizedBox(
                  width: _trackWidth,
                  height: _trackHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: currentTrackColor,
                          borderRadius:
                              BorderRadius.circular(_trackHeight * 0.5),
                        ),
                        child: const SizedBox(
                          width: _trackWidth,
                          height: _trackHeight,
                        ),
                      ),
                      Positioned(
                        left: tx,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: transform,
                          child: LiquidGlass(
                            borderRadius:
                                BorderRadius.circular(_thumbHeight * 0.5),
                            effects: GlassEffects(
                              blur: GlassBlur(radius: 8.0 * (1.0 - progress)),
                              lens: GlassLens(
                                refractionHeight: 5.0 * progress,
                                refractionAmount: 10.0 * progress,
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
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
