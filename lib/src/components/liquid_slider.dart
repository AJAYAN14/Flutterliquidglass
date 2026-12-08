import 'package:flutter/material.dart';

import '../backdrop/glass_effects.dart';
import '../backdrop/glass_highlight.dart';
import '../backdrop/glass_shadow.dart';
import '../backdrop/liquid_glass.dart';
import 'damped_drag_animation.dart';

/// 液态玻璃滑动条组件。
///
/// 采用零死区指针追踪与五通道阻尼弹簧，落指即放大并实时跟手滑行。
class LiquidSlider extends StatefulWidget {
  /// 创建液态玻璃滑动条。
  const LiquidSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.backdropKey,
  }) : assert(max > min);

  /// 当前值。
  final double value;

  /// 值变更回调。
  final ValueChanged<double> onChanged;

  /// 最小值。
  final double min;

  /// 最大值。
  final double max;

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
  static const double _hitHeight = 48.0;

  late final DampedDragAnimation _dragAnimation;
  int? _activePointerId;
  double _dragValue = 0.0;

  @override
  void initState() {
    super.initState();
    _dragValue = widget.value.clamp(widget.min, widget.max);
    _dragAnimation = DampedDragAnimation(
      vsync: this,
      initialValue: _dragValue,
      minValue: widget.min,
      maxValue: widget.max,
      initialScale: 1.0,
      pressedScale: 1.5,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activePointerId == null &&
        (_dragAnimation.targetValue - widget.value).abs() > 1e-6) {
      _dragValue = widget.value.clamp(widget.min, widget.max);
      _dragAnimation.updateValue(_dragValue);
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

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final accentColor =
        isLightTheme ? const Color(0xFF0088FF) : const Color(0xFF0091FF);
    final trackColor = isLightTheme
        ? const Color(0xFF787878).withValues(alpha: 0.2)
        : const Color(0xFF787880).withValues(alpha: 0.36);
    final isLtr = Directionality.of(context) == TextDirection.ltr;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final trackWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 280.0;

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (PointerDownEvent event) {
            if (_activePointerId != null) return;
            _activePointerId = event.pointer;
            _dragValue = _dragAnimation.targetValue;
            _dragAnimation.press();

            final thumbCenterX = trackWidth * _dragAnimation.progress;
            if ((event.localPosition.dx - thumbCenterX).abs() >
                _thumbWidth * 0.65) {
              _dragValue =
                  _valueFromLocalX(event.localPosition.dx, trackWidth, isLtr);
              _dragAnimation.updateValue(_dragValue);
              widget.onChanged(_dragValue);
            }
          },
          onPointerMove: (PointerMoveEvent event) {
            if (event.pointer != _activePointerId) return;
            final dx = event.delta.dx;
            if (dx == 0.0) return;

            final delta = (widget.max - widget.min) * (dx / trackWidth);
            _dragValue = (isLtr ? _dragValue + delta : _dragValue - delta)
                .clamp(widget.min, widget.max);
            _dragAnimation.updateValue(_dragValue);
            widget.onChanged(_dragValue);
          },
          onPointerUp: (PointerUpEvent event) {
            if (event.pointer != _activePointerId) return;
            _activePointerId = null;
            widget.onChanged(_dragValue);
            _dragAnimation.release();
          },
          onPointerCancel: (PointerCancelEvent event) {
            if (event.pointer != _activePointerId) return;
            _activePointerId = null;
            _dragAnimation.release();
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {},
            onHorizontalDragUpdate: (_) {},
            onHorizontalDragEnd: (_) {},
            child: AnimatedBuilder(
              animation: _dragAnimation,
              builder: (BuildContext context, _) {
                final progress = _dragAnimation.pressProgress;
                final fraction = _dragAnimation.progress;

                final thumbLeft = (-_thumbWidth * 0.5 + trackWidth * fraction)
                    .clamp(-_thumbWidth * 0.25, trackWidth - _thumbWidth * 0.75);

                final v = _dragAnimation.velocity / 10.0;
                final scaleX =
                    _dragAnimation.scaleX / (1.0 - (v * 0.75).clamp(-0.2, 0.2));
                final scaleY =
                    _dragAnimation.scaleY * (1.0 - (v * 0.25).clamp(-0.2, 0.2));

                final transform = Matrix4.identity()
                  ..scaleByDouble(scaleX, scaleY, 1.0, 1.0);

                return SizedBox(
                  width: trackWidth,
                  height: _hitHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      ClipRRect(
                        borderRadius:
                            BorderRadius.circular(_trackHeight * 0.5),
                        child: SizedBox(
                          width: trackWidth,
                          height: _trackHeight,
                          child: Stack(
                            children: <Widget>[
                              ColoredBox(
                                color: trackColor,
                                child: const SizedBox.expand(),
                              ),
                              SizedBox(
                                width: trackWidth * fraction,
                                height: _trackHeight,
                                child: ColoredBox(color: accentColor),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: thumbLeft,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: transform,
                          child: LiquidGlass(
                            borderRadius:
                                BorderRadius.circular(_thumbHeight * 0.5),
                            effects: GlassEffects(
                              blur: GlassBlur(radius: 8.0 * (1.0 - progress)),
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
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
