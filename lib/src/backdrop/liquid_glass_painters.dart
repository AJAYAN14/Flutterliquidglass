import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../geometry/rounded_rect_geometry.dart';
import '../shaders/highlight_shader.dart';
import 'glass_highlight.dart';
import 'glass_shadow.dart';

/// 液态玻璃外阴影与底层自定义绘制器。
final class GlassBehindPainter extends CustomPainter {
  /// 创建底层绘制器。
  const GlassBehindPainter({
    required this.borderRadius,
    required this.textDirection,
    this.shadow,
    this.onDrawBehind,
  });

  /// 容器圆角定义。
  final BorderRadiusGeometry borderRadius;

  /// 当前布局方向。
  final TextDirection textDirection;

  /// 外部阴影配置。
  final GlassShadow? shadow;

  /// 底层自定义绘制回调。
  final void Function(Canvas canvas, Size size)? onDrawBehind;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    onDrawBehind?.call(canvas, size);

    final activeShadow = shadow;
    if (activeShadow == null || activeShadow.alpha <= 0.0) {
      return;
    }

    final radii = CornerRadii.fromBorderRadius(
      borderRadius,
      size,
      textDirection: textDirection,
    );
    final rect = Offset.zero & size;
    final rrect = radii.toRRect(rect);

    final effectiveAlpha =
        (activeShadow.color.a * activeShadow.alpha).clamp(0.0, 1.0);
    final shadowPaint = Paint()
      ..color = activeShadow.color.withValues(alpha: effectiveAlpha)
      ..blendMode = activeShadow.blendMode;

    if (activeShadow.radius > 0.0) {
      // 标准高斯模糊 sigma 与 CSS/UI 模糊半径的近似换算系数
      shadowPaint.maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        activeShadow.radius * 0.5,
      );
    }

    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()
          ..addRect(
            rect.inflate(
              activeShadow.radius * 2.0 +
                  activeShadow.offset.dx.abs() +
                  activeShadow.offset.dy.abs() +
                  8.0,
            ),
          ),
        Path()..addRRect(rrect),
      ),
    );
    canvas.translate(activeShadow.offset.dx, activeShadow.offset.dy);
    canvas.drawRRect(rrect, shadowPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GlassBehindPainter oldDelegate) {
    return borderRadius != oldDelegate.borderRadius ||
        textDirection != oldDelegate.textDirection ||
        shadow != oldDelegate.shadow ||
        onDrawBehind != oldDelegate.onDrawBehind;
  }
}

/// 液态玻璃表面叠层、边缘高光、内阴影与前景覆盖绘制器。
final class GlassOverlayPainter extends CustomPainter {
  /// 创建前景叠层绘制器。
  const GlassOverlayPainter({
    required this.borderRadius,
    required this.textDirection,
    this.devicePixelRatio = 1.0,
    this.tintColor,
    this.surfaceColor,
    this.highlight,
    this.innerShadow,
    this.onDrawSurface,
    this.onDrawFront,
    this.shaderRevision = 0,
  });

  /// 容器圆角定义。
  final BorderRadiusGeometry borderRadius;

  /// 当前布局方向。
  final TextDirection textDirection;

  /// 设备像素比，用于物理像素对齐描边宽度。
  final double devicePixelRatio;

  /// 玻璃染色层颜色。
  final Color? tintColor;

  /// 玻璃表面半透明底色。
  final Color? surfaceColor;

  /// 边缘高光配置。
  final GlassHighlight? highlight;

  /// 内部阴影配置。
  final GlassInnerShadow? innerShadow;

  /// 玻璃表面自定义绘制回调。
  final void Function(Canvas canvas, Size size)? onDrawSurface;

  /// 前景自定义绘制回调。
  final void Function(Canvas canvas, Size size)? onDrawFront;

  /// 着色器加载完成时的递增版本号，用于触发高光重绘。
  final int shaderRevision;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final radii = CornerRadii.fromBorderRadius(
      borderRadius,
      size,
      textDirection: textDirection,
    );
    final rect = Offset.zero & size;
    final rrect = radii.toRRect(rect);

    // 第 4 层：玻璃表面着色层
    canvas.save();
    canvas.clipRRect(rrect);
    if (tintColor != null) {
      canvas.drawRect(
        rect,
        Paint()
          ..color = tintColor!
          ..blendMode = BlendMode.hue,
      );
      canvas.drawRect(
        rect,
        Paint()..color = tintColor!.withValues(alpha: tintColor!.a * 0.75),
      );
    }
    if (surfaceColor != null) {
      canvas.drawRect(rect, Paint()..color = surfaceColor!);
    }
    onDrawSurface?.call(canvas, size);
    canvas.restore();

    // 第 5 层：边缘高光
    _paintHighlight(canvas, size, rect, rrect, radii);

    // 第 6 层：内阴影
    _paintInnerShadow(canvas, rect, rrect);

    // 第 7 层扩展：前景自定义绘制
    onDrawFront?.call(canvas, size);
  }

  void _paintHighlight(
    Canvas canvas,
    Size size,
    Rect rect,
    RRect rrect,
    CornerRadii radii,
  ) {
    final activeHighlight = highlight;
    if (activeHighlight == null ||
        activeHighlight.width <= 0.0 ||
        activeHighlight.alpha <= 0.0) {
      return;
    }

    final dpr = devicePixelRatio > 0.0 ? devicePixelRatio : 1.0;
    final clampedWidth = math.min(activeHighlight.width, size.shortestSide * 0.5);
    // 按物理像素向上取整后再换算回逻辑像素，确保高分屏下描边清晰一致
    final strokeWidth = (clampedWidth * dpr).ceilToDouble() / dpr * 2.0;
    final style = activeHighlight.style;

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    if (activeHighlight.blurRadius > 0.0) {
      strokePaint.maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        activeHighlight.blurRadius,
      );
    }

    ui.FragmentShader? fragmentShader;
    switch (style) {
      case DefaultHighlightStyle():
        fragmentShader = HighlightShader.createDefaultHighlight(
          size: size,
          cornerRadii: radii,
          color: style.color.withValues(alpha: 1.0),
          angleDegrees: style.angle,
          falloff: style.falloff,
        );
        if (fragmentShader != null) {
          strokePaint.shader = fragmentShader;
        } else {
          final radians = style.angle * math.pi / 180.0;
          final dx = math.cos(radians);
          final dy = math.sin(radians);
          strokePaint.shader = LinearGradient(
            begin: Alignment(-dx, -dy),
            end: Alignment(dx, dy),
            colors: <Color>[
              style.color,
              style.color.withValues(alpha: style.color.a * 0.15),
              style.color,
            ],
          ).createShader(rect);
        }
      case AmbientHighlightStyle():
        fragmentShader = HighlightShader.createAmbientHighlight(
          size: size,
          cornerRadii: radii,
          angleDegrees: style.angle,
          falloff: style.falloff,
          alpha: style.intensity,
        );
        if (fragmentShader != null) {
          strokePaint.shader = fragmentShader;
        } else {
          strokePaint.shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              const Color(0xFFFFFFFF).withValues(alpha: style.intensity),
              const Color(0x00000000),
              const Color(0xFF000000).withValues(alpha: style.intensity * 0.8),
            ],
          ).createShader(rect);
        }
      case PlainHighlightStyle():
        strokePaint.color = style.color;
    }

    final layerAlpha = switch (style) {
      DefaultHighlightStyle() =>
        (style.color.a * activeHighlight.alpha).clamp(0.0, 1.0),
      AmbientHighlightStyle() => activeHighlight.alpha.clamp(0.0, 1.0),
      PlainHighlightStyle() => activeHighlight.alpha.clamp(0.0, 1.0),
    };

    final layerPaint = Paint()
      ..blendMode = style.blendMode
      ..color = Color.fromRGBO(255, 255, 255, layerAlpha);

    canvas.saveLayer(rect.inflate(activeHighlight.blurRadius + 2.0), layerPaint);
    canvas.clipRRect(rrect);
    canvas.drawRRect(rrect, strokePaint);
    canvas.restore();
  }

  void _paintInnerShadow(Canvas canvas, Rect rect, RRect rrect) {
    final activeShadow = innerShadow;
    if (activeShadow == null || activeShadow.alpha <= 0.0) {
      return;
    }

    final effectiveAlpha =
        (activeShadow.color.a * activeShadow.alpha).clamp(0.0, 1.0);
    final layerPaint = Paint()
      ..blendMode = activeShadow.blendMode
      ..color = Color.fromRGBO(255, 255, 255, activeShadow.alpha);

    if (activeShadow.radius > 0.0) {
      layerPaint.imageFilter = ui.ImageFilter.blur(
        sigmaX: activeShadow.radius * 0.5,
        sigmaY: activeShadow.radius * 0.5,
        tileMode: ui.TileMode.decal,
      );
    }

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.saveLayer(rect.inflate(activeShadow.radius + 4.0), layerPaint);
    canvas.drawRRect(
      rrect,
      Paint()..color = activeShadow.color.withValues(alpha: effectiveAlpha),
    );
    canvas.translate(activeShadow.offset.dx, activeShadow.offset.dy);
    canvas.drawRRect(rrect, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GlassOverlayPainter oldDelegate) {
    return borderRadius != oldDelegate.borderRadius ||
        textDirection != oldDelegate.textDirection ||
        devicePixelRatio != oldDelegate.devicePixelRatio ||
        tintColor != oldDelegate.tintColor ||
        surfaceColor != oldDelegate.surfaceColor ||
        highlight != oldDelegate.highlight ||
        innerShadow != oldDelegate.innerShadow ||
        onDrawSurface != oldDelegate.onDrawSurface ||
        onDrawFront != oldDelegate.onDrawFront ||
        shaderRevision != oldDelegate.shaderRevision;
  }
}
