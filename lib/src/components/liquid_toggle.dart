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

  late final DampedDragAnimation _dragAnimation;
  double _fraction = 0.0;
  int? _activePointerId;
  bool _didDrag = false;

  @override
  void initState() {
    super.initState();
    _fraction = widget.value ? 1.0 : 0.0;
    _dragAnimation = DampedDragAnimation(
      vsync: this,
      initialValue: _fraction,
      minValue: 0.0,
      maxValue: 1.0,
      visibilityThreshold: 0.001,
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
    _dragAnimation.press();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointerId) return;
    final dx = event.delta.dx;
    if (dx == 0.0) return;

    if (!_didDrag) {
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

              // 静止纯白态表面完全不透明，跳过不可见的离屏高斯模糊以降低 GPU 开销
              final blurEffect = progress <= 0.001
                  ? GlassBlur.none
                  : GlassBlur(radius: 8.0 * (1.0 - progress));

              return SizedBox(
                width: _trackWidth,
                height: _trackHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: <Widget>[
                    CustomPaint(
                      size: const Size(_trackWidth, _trackHeight),
                      painter: _LiquidToggleTrackPainter(
                        color: currentTrackColor,
                        pressProgress: progress,
                        thumbLeft: tx,
                        thumbScaleX: scaleX,
                        thumbScaleY: scaleY,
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
                            blur: blurEffect,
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
    );
  }
}

/// 开关轨道绘制器。
///
/// 静止态直接绘制完整胶囊轨道；按压放大时将滑块覆盖区域挖空，
/// 并在滑块内部以滑块中心为原点按 `(lerp(2/3, 0.75, p), lerp(0, 0.75, p))`
/// 缩放绘制轨道，供上层透镜折射采样，同时保持滑块外部轨道维持原始尺寸。
final class _LiquidToggleTrackPainter extends CustomPainter {
  const _LiquidToggleTrackPainter({
    required this.color,
    required this.pressProgress,
    required this.thumbLeft,
    required this.thumbScaleX,
    required this.thumbScaleY,
  });

  static const double _trackWidth = 64.0;
  static const double _trackHeight = 28.0;
  static const double _thumbWidth = 40.0;
  static const double _thumbHeight = 24.0;

  final Color color;
  final double pressProgress;
  final double thumbLeft;
  final double thumbScaleX;
  final double thumbScaleY;

  @override
  void paint(Canvas canvas, Size size) {
    final trackRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0.0, 0.0, _trackWidth, _trackHeight),
      const Radius.circular(_trackHeight * 0.5),
    );
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;

    if (pressProgress <= 0.001) {
      canvas.drawRRect(trackRRect, paint);
      return;
    }

    final thumbCenter = Offset(
      thumbLeft + _thumbWidth * 0.5,
      _trackHeight * 0.5,
    );
    final scaledThumbRRect = RRect.fromRectXY(
      Rect.fromCenter(
        center: thumbCenter,
        width: _thumbWidth * thumbScaleX,
        height: _thumbHeight * thumbScaleY,
      ),
      (_thumbHeight * 0.5) * thumbScaleX,
      (_thumbHeight * 0.5) * thumbScaleY,
    );

    // 滑块外部保留 100% 原始轨道
    final outerTrackPath = Path.combine(
      PathOperation.difference,
      Path()..addRRect(trackRRect),
      Path()..addRRect(scaledThumbRRect),
    );
    canvas.drawPath(outerTrackPath, paint);

    // 滑块内部按压时绘制内缩轨道供液态玻璃透镜折射
    final innerScaleX = ui.lerpDouble(2.0 / 3.0, 0.75, pressProgress)!;
    final innerScaleY = ui.lerpDouble(0.0, 0.75, pressProgress)!;
    if (innerScaleY > 0.001) {
      canvas.save();
      canvas.clipRRect(scaledThumbRRect);
      canvas.translate(thumbCenter.dx, thumbCenter.dy);
      canvas.scale(innerScaleX, innerScaleY);
      canvas.translate(-thumbCenter.dx, -thumbCenter.dy);
      canvas.drawRRect(trackRRect, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidToggleTrackPainter oldDelegate) {
    return color != oldDelegate.color ||
        pressProgress != oldDelegate.pressProgress ||
        thumbLeft != oldDelegate.thumbLeft ||
        thumbScaleX != oldDelegate.thumbScaleX ||
        thumbScaleY != oldDelegate.thumbScaleY;
  }
}
