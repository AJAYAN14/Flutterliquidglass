import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../backdrop/glass_effects.dart';
import '../backdrop/glass_highlight.dart';
import '../backdrop/glass_shadow.dart';
import '../backdrop/liquid_glass.dart';
import 'damped_spring_controller.dart';

/// 液态玻璃交互按钮。
///
/// 按压与轻微拖拽时通过物理弹簧产生阻尼位移、形变缩放与径向高光反馈。
class LiquidButton extends StatefulWidget {
  /// 创建液态玻璃按钮。
  ///
  /// [onPressed] 为点击回调；[isInteractive] 控制是否启用弹性按压反馈；
  /// [height] 默认 `48.0` 逻辑像素。
  const LiquidButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.isInteractive = true,
    this.tintColor,
    this.surfaceColor,
    this.height = 48.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 16.0),
    this.backdropKey,
  });

  /// 点击事件回调。
  final VoidCallback? onPressed;

  /// 按钮内容组件。
  final Widget child;

  /// 是否启用弹性按压与拖拽高光反馈。
  final bool isInteractive;

  /// 可选按钮染色颜色。
  final Color? tintColor;

  /// 可选表面半透明底色。
  final Color? surfaceColor;

  /// 按钮高度（逻辑像素 `dp`）。
  final double height;

  /// 按钮内边距。
  final EdgeInsetsGeometry padding;

  /// 可选背景共享标识。
  final BackdropKey? backdropKey;

  @override
  State<LiquidButton> createState() => _LiquidButtonState();
}

class _LiquidButtonState extends State<LiquidButton>
    with TickerProviderStateMixin {
  late final DampedSpringController _pressSpring;
  late final DampedSpringController _offsetXSpring;
  late final DampedSpringController _offsetYSpring;

  Offset _pressStart = Offset.zero;
  Size _buttonSize = const Size(120.0, 48.0);

  @override
  void initState() {
    super.initState();
    final spring = SpringDescription.withDampingRatio(
      mass: 1.0,
      stiffness: 300.0,
      ratio: 0.5,
    );
    _pressSpring = DampedSpringController(vsync: this, spring: spring);
    _offsetXSpring = DampedSpringController(vsync: this, spring: spring);
    _offsetYSpring = DampedSpringController(vsync: this, spring: spring);
  }

  @override
  void dispose() {
    _pressSpring.dispose();
    _offsetXSpring.dispose();
    _offsetYSpring.dispose();
    super.dispose();
  }

  double _tanh(double x) {
    final e2x = math.exp(2.0 * x.clamp(-10.0, 10.0));
    return (e2x - 1.0) / (e2x + 1.0);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.isInteractive || widget.onPressed == null) return;
    final renderSize = context.size;
    if (renderSize != null && !renderSize.isEmpty) {
      _buttonSize = renderSize;
    }
    _pressStart = event.localPosition;
    _offsetXSpring.jumpTo(0.0);
    _offsetYSpring.jumpTo(0.0);
    _pressSpring.animateTo(1.0);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!widget.isInteractive || widget.onPressed == null) return;
    final delta = event.localPosition - _pressStart;
    _offsetXSpring.jumpTo(delta.dx);
    _offsetYSpring.jumpTo(delta.dy);
  }

  void _handlePointerEnd() {
    if (!widget.isInteractive) return;
    _pressSpring.animateTo(0.0);
    _offsetXSpring.animateTo(0.0);
    _offsetYSpring.animateTo(0.0);
  }

  @override
  Widget build(BuildContext context) {
    final listenable = Listenable.merge(<Listenable>[
      _pressSpring.animation,
      _offsetXSpring.animation,
      _offsetYSpring.animation,
    ]);

    return Listener(
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: (_) => _handlePointerEnd(),
      onPointerCancel: (_) => _handlePointerEnd(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: AnimatedBuilder(
          animation: listenable,
          builder: (BuildContext context, Widget? child) {
            final progress = _pressSpring.value;
            final dragOffset = Offset(
              _offsetXSpring.value,
              _offsetYSpring.value,
            );

            final width = math.max(_buttonSize.width, 1.0);
            final height = math.max(_buttonSize.height, 1.0);
            final minDim = math.min(width, height);
            final maxDim = math.max(width, height);

            final baseScale = 1.0 + (4.0 / height) * progress;
            const initialDerivative = 0.05;
            final tx = minDim * _tanh(initialDerivative * dragOffset.dx / minDim);
            final ty = minDim * _tanh(initialDerivative * dragOffset.dy / minDim);

            final maxDragScale = 4.0 / height;
            final angle = math.atan2(dragOffset.dy, dragOffset.dx);
            final scaleX = baseScale +
                maxDragScale *
                    (math.cos(angle) * dragOffset.dx / maxDim).abs() *
                    math.min(width / height, 1.0);
            final scaleY = baseScale +
                maxDragScale *
                    (math.sin(angle) * dragOffset.dy / maxDim).abs() *
                    math.min(height / width, 1.0);

            final matrix = Matrix4.identity()
              ..translateByDouble(tx, ty, 0.0, 1.0)
              ..scaleByDouble(scaleX, scaleY, 1.0, 1.0);

            return Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: LiquidGlass(
                borderRadius: BorderRadius.circular(9999.0),
                effects: const GlassEffects(
                  blur: GlassBlur(radius: 2.0),
                  colorControls: GlassColorControls.vibrancy,
                  lens: GlassLens(
                    refractionHeight: 12.0,
                    refractionAmount: 24.0,
                  ),
                ),
                highlight: GlassHighlight.standard,
                shadow: GlassShadow.standard,
                tintColor: widget.tintColor,
                surfaceColor: widget.surfaceColor,
                backdropKey: widget.backdropKey,
                onDrawSurface: (Canvas canvas, Size size) {
                  _buttonSize = size;
                  if (progress > 0.0) {
                    final rect = Offset.zero & size;
                    final baseAlpha = (0.08 * progress).clamp(0.0, 1.0);
                    canvas.drawRect(
                      rect,
                      Paint()
                        ..blendMode = BlendMode.plus
                        ..color = Colors.white.withValues(alpha: baseAlpha),
                    );

                    final pointerPos = _pressStart + dragOffset;
                    final highlightCenter = Offset(
                      pointerPos.dx.clamp(0.0, size.width),
                      pointerPos.dy.clamp(0.0, size.height),
                    );
                    final radius = size.shortestSide * 1.5;
                    final peakAlpha = (0.15 * progress).clamp(0.0, 1.0);
                    // 按 smoothstep(radius, radius * 0.5, dist) 曲线分段采样径向衰减
                    final radialPaint = Paint()
                      ..blendMode = BlendMode.plus
                      ..shader = RadialGradient(
                        stops: const <double>[
                          0.0,
                          0.5,
                          0.625,
                          0.75,
                          0.875,
                          1.0,
                        ],
                        colors: <Color>[
                          Colors.white.withValues(alpha: peakAlpha),
                          Colors.white.withValues(alpha: peakAlpha),
                          Colors.white.withValues(alpha: peakAlpha * 0.84375),
                          Colors.white.withValues(alpha: peakAlpha * 0.5),
                          Colors.white.withValues(alpha: peakAlpha * 0.15625),
                          Colors.transparent,
                        ],
                      ).createShader(
                        Rect.fromCircle(center: highlightCenter, radius: radius),
                      );
                    canvas.drawRect(rect, radialPaint);
                  }
                },
                child: child,
              ),
            );
          },
          child: SizedBox(
            height: widget.height,
            child: Padding(
              padding: widget.padding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[widget.child],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
