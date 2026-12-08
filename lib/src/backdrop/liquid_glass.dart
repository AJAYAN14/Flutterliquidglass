import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../geometry/rounded_rect_geometry.dart';
import '../shaders/liquid_glass_shader_cache.dart';
import 'glass_effects.dart';
import 'glass_highlight.dart';
import 'glass_shadow.dart';
import 'liquid_glass_painters.dart';

/// 液态玻璃核心容器组件。
///
/// 严格按由底向顶的 7 层顺序渲染：
/// 1. 底层自定义绘制（[onDrawBehind]）
/// 2. 外部阴影（[shadow]）
/// 3. 圆角裁切与背景效果链（`Blur -> ColorFilter -> Lens`）
/// 4. 玻璃表面着色层（[tintColor]、[surfaceColor]、[onDrawSurface]）
/// 5. 边缘高光（[highlight]）
/// 6. 内部阴影（[innerShadow]）
/// 7. 子组件（[child]）与前景自定义绘制（[onDrawFront]）
class LiquidGlass extends StatefulWidget {
  /// 创建液态玻璃容器。
  ///
  /// [borderRadius] 定义玻璃外形圆角，默认四角 `24.0` 逻辑像素；
  /// [effects] 控制模糊、调色与折射色散，默认 [GlassEffects.standard]；
  /// [highlight] 默认 [GlassHighlight.standard]；[shadow] 默认 [GlassShadow.standard]。
  const LiquidGlass({
    super.key,
    this.borderRadius = const BorderRadius.all(Radius.circular(24.0)),
    this.effects = GlassEffects.standard,
    this.highlight = GlassHighlight.standard,
    this.shadow = GlassShadow.standard,
    this.innerShadow,
    this.tintColor,
    this.surfaceColor,
    this.backdropKey,
    this.onDrawBehind,
    this.onDrawSurface,
    this.onDrawFront,
    this.child,
  });

  /// 容器圆角定义。
  final BorderRadiusGeometry borderRadius;

  /// 背景效果链配置。
  final GlassEffects effects;

  /// 边缘高光配置，传 `null` 关闭高光。
  final GlassHighlight? highlight;

  /// 外部阴影配置，传 `null` 关闭外阴影。
  final GlassShadow? shadow;

  /// 内部阴影配置，传 `null` 关闭内阴影。
  final GlassInnerShadow? innerShadow;

  /// 可选玻璃染色层颜色。
  final Color? tintColor;

  /// 可选玻璃表面半透明底色。
  final Color? surfaceColor;

  /// 可选背景共享标识，供同组多个玻璃组件复用背景捕获层。
  final BackdropKey? backdropKey;

  /// 底层自定义绘制回调。
  final void Function(Canvas canvas, Size size)? onDrawBehind;

  /// 玻璃表面自定义绘制回调。
  final void Function(Canvas canvas, Size size)? onDrawSurface;

  /// 前景自定义绘制回调。
  final void Function(Canvas canvas, Size size)? onDrawFront;

  /// 玻璃内部子组件。
  final Widget? child;

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  int _shaderRevision = 0;

  @override
  void initState() {
    super.initState();
    if (!LiquidGlassShaderCache.isPreloaded) {
      LiquidGlassShaderCache.preloadAll().then((_) {
        if (mounted) {
          setState(() {
            _shaderRevision++;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final screenSize = MediaQuery.maybeSizeOf(context) ?? Size.zero;

    return _LiquidGlassRenderObjectWidget(
      borderRadius: widget.borderRadius,
      textDirection: textDirection,
      devicePixelRatio: devicePixelRatio,
      screenSize: screenSize,
      effects: widget.effects,
      highlight: widget.highlight,
      shadow: widget.shadow,
      innerShadow: widget.innerShadow,
      tintColor: widget.tintColor,
      surfaceColor: widget.surfaceColor,
      backdropKey: widget.backdropKey,
      onDrawBehind: widget.onDrawBehind,
      onDrawSurface: widget.onDrawSurface,
      onDrawFront: widget.onDrawFront,
      shaderRevision: _shaderRevision,
      child: widget.child,
    );
  }
}

class _LiquidGlassRenderObjectWidget extends SingleChildRenderObjectWidget {
  const _LiquidGlassRenderObjectWidget({
    required this.borderRadius,
    required this.textDirection,
    required this.devicePixelRatio,
    required this.screenSize,
    required this.effects,
    required this.highlight,
    required this.shadow,
    required this.innerShadow,
    required this.tintColor,
    required this.surfaceColor,
    required this.backdropKey,
    required this.onDrawBehind,
    required this.onDrawSurface,
    required this.onDrawFront,
    required this.shaderRevision,
    super.child,
  });

  final BorderRadiusGeometry borderRadius;
  final TextDirection textDirection;
  final double devicePixelRatio;
  final Size screenSize;
  final GlassEffects effects;
  final GlassHighlight? highlight;
  final GlassShadow? shadow;
  final GlassInnerShadow? innerShadow;
  final Color? tintColor;
  final Color? surfaceColor;
  final BackdropKey? backdropKey;
  final void Function(Canvas canvas, Size size)? onDrawBehind;
  final void Function(Canvas canvas, Size size)? onDrawSurface;
  final void Function(Canvas canvas, Size size)? onDrawFront;
  final int shaderRevision;

  @override
  _RenderLiquidGlass createRenderObject(BuildContext context) {
    return _RenderLiquidGlass(
      borderRadius: borderRadius,
      textDirection: textDirection,
      devicePixelRatio: devicePixelRatio,
      screenSize: screenSize,
      effects: effects,
      highlight: highlight,
      shadow: shadow,
      innerShadow: innerShadow,
      tintColor: tintColor,
      surfaceColor: surfaceColor,
      backdropKey: backdropKey,
      onDrawBehind: onDrawBehind,
      onDrawSurface: onDrawSurface,
      onDrawFront: onDrawFront,
      shaderRevision: shaderRevision,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLiquidGlass renderObject,
  ) {
    renderObject
      ..borderRadius = borderRadius
      ..textDirection = textDirection
      ..devicePixelRatio = devicePixelRatio
      ..screenSize = screenSize
      ..effects = effects
      ..highlight = highlight
      ..shadow = shadow
      ..innerShadow = innerShadow
      ..tintColor = tintColor
      ..surfaceColor = surfaceColor
      ..backdropKey = backdropKey
      ..onDrawBehind = onDrawBehind
      ..onDrawSurface = onDrawSurface
      ..onDrawFront = onDrawFront
      ..shaderRevision = shaderRevision;
  }
}

class _RenderLiquidGlass extends RenderProxyBox {
  _RenderLiquidGlass({
    required this._borderRadius,
    required this._textDirection,
    required this._devicePixelRatio,
    required this._screenSize,
    required this._effects,
    required this._highlight,
    required this._shadow,
    required this._innerShadow,
    required this._tintColor,
    required this._surfaceColor,
    required this._backdropKey,
    required this._onDrawBehind,
    required this._onDrawSurface,
    required this._onDrawFront,
    required this._shaderRevision,
  });

  BorderRadiusGeometry _borderRadius;
  set borderRadius(BorderRadiusGeometry value) {
    if (_borderRadius == value) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (_devicePixelRatio == value) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  Size _screenSize;
  set screenSize(Size value) {
    if (_screenSize == value) return;
    _screenSize = value;
    markNeedsPaint();
  }

  GlassEffects _effects;
  set effects(GlassEffects value) {
    if (_effects == value) return;
    _effects = value;
    markNeedsPaint();
  }

  GlassHighlight? _highlight;
  set highlight(GlassHighlight? value) {
    if (_highlight == value) return;
    _highlight = value;
    markNeedsPaint();
  }

  GlassShadow? _shadow;
  set shadow(GlassShadow? value) {
    if (_shadow == value) return;
    _shadow = value;
    markNeedsPaint();
  }

  GlassInnerShadow? _innerShadow;
  set innerShadow(GlassInnerShadow? value) {
    if (_innerShadow == value) return;
    _innerShadow = value;
    markNeedsPaint();
  }

  Color? _tintColor;
  set tintColor(Color? value) {
    if (_tintColor == value) return;
    _tintColor = value;
    markNeedsPaint();
  }

  Color? _surfaceColor;
  set surfaceColor(Color? value) {
    if (_surfaceColor == value) return;
    _surfaceColor = value;
    markNeedsPaint();
  }

  BackdropKey? _backdropKey;
  set backdropKey(BackdropKey? value) {
    if (_backdropKey == value) return;
    _backdropKey = value;
    markNeedsPaint();
  }

  void Function(Canvas canvas, Size size)? _onDrawBehind;
  set onDrawBehind(void Function(Canvas canvas, Size size)? value) {
    if (_onDrawBehind == value) return;
    _onDrawBehind = value;
    markNeedsPaint();
  }

  void Function(Canvas canvas, Size size)? _onDrawSurface;
  set onDrawSurface(void Function(Canvas canvas, Size size)? value) {
    if (_onDrawSurface == value) return;
    _onDrawSurface = value;
    markNeedsPaint();
  }

  void Function(Canvas canvas, Size size)? _onDrawFront;
  set onDrawFront(void Function(Canvas canvas, Size size)? value) {
    if (_onDrawFront == value) return;
    _onDrawFront = value;
    markNeedsPaint();
  }

  int _shaderRevision;
  set shaderRevision(int value) {
    if (_shaderRevision == value) return;
    _shaderRevision = value;
    markNeedsPaint();
  }

  final LayerHandle<ClipRRectLayer> _clipLayerHandle =
      LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _preLensBackdropLayerHandle =
      LayerHandle<BackdropFilterLayer>();
  final LayerHandle<BackdropFilterLayer> _lensBackdropLayerHandle =
      LayerHandle<BackdropFilterLayer>();

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) {
      return;
    }

    // 第 1 层 & 第 2 层：底层自定义绘制与外阴影
    final behindPainter = GlassBehindPainter(
      borderRadius: _borderRadius,
      textDirection: _textDirection,
      shadow: _shadow,
      onDrawBehind: _onDrawBehind,
    );
    context.canvas.save();
    context.canvas.translate(offset.dx, offset.dy);
    behindPainter.paint(context.canvas, size);
    context.canvas.restore();

    final radii = CornerRadii.fromBorderRadius(
      _borderRadius,
      size,
      textDirection: _textDirection,
    );
    final bounds = offset & size;
    final clipRRect = radii.toRRect(bounds);

    // 从全局变换矩阵列向量提取真实缩放比（不受旋转影响）
    final transform = getTransformTo(null);
    final storage = transform.storage;
    final scaleX = math.sqrt(storage[0] * storage[0] + storage[1] * storage[1]);
    final scaleY = math.sqrt(storage[4] * storage[4] + storage[5] * storage[5]);
    final effectiveScale = math.min(scaleX, scaleY);
    final scaledSize = Size(size.width * scaleX, size.height * scaleY);
    final globalCenter = MatrixUtils.transformPoint(
      transform,
      Offset(size.width * 0.5, size.height * 0.5),
    );
    final globalOrigin = Offset(
      globalCenter.dx - scaledSize.width * 0.5,
      globalCenter.dy - scaledSize.height * 0.5,
    );

    final ui.ImageFilter? preLensFilter = _effects.buildPreLensImageFilter();
    final ui.ImageFilter? lensFilter = _effects.buildLensImageFilter(
      origin: globalOrigin,
      screenSize: _screenSize,
      size: scaledSize,
      cornerRadii: radii.scale(effectiveScale),
      devicePixelRatio: _devicePixelRatio,
      scaleRatio: effectiveScale,
    );

    void paintForeground(PaintingContext innerContext, Offset innerOffset) {
      // 第 4~6 层：表面着色层、边缘高光、内阴影
      final overlayPainter = GlassOverlayPainter(
        borderRadius: _borderRadius,
        textDirection: _textDirection,
        devicePixelRatio: _devicePixelRatio,
        tintColor: _tintColor,
        surfaceColor: _surfaceColor,
        highlight: _highlight,
        innerShadow: _innerShadow,
        onDrawSurface: _onDrawSurface,
        shaderRevision: _shaderRevision,
      );
      innerContext.canvas.save();
      innerContext.canvas.translate(innerOffset.dx, innerOffset.dy);
      overlayPainter.paint(innerContext.canvas, size);
      innerContext.canvas.restore();

      // 第 7 层：子组件与前景自定义绘制
      if (child != null) {
        innerContext.paintChild(child!, innerOffset);
      }
      if (_onDrawFront != null) {
        innerContext.canvas.save();
        innerContext.canvas.translate(innerOffset.dx, innerOffset.dy);
        _onDrawFront!(innerContext.canvas, size);
        innerContext.canvas.restore();
      }
    }

    void paintLensOrForeground(
      PaintingContext layerContext,
      Offset layerOffset, {
      required bool useBackdropKey,
    }) {
      if (lensFilter != null) {
        final lensLayer = (_lensBackdropLayerHandle.layer ??
            BackdropFilterLayer())
          ..filter = lensFilter
          ..blendMode = BlendMode.srcOver
          ..backdropKey = useBackdropKey ? _backdropKey : null;
        _lensBackdropLayerHandle.layer = lensLayer;
        layerContext.pushLayer(
          lensLayer,
          paintForeground,
          layerOffset,
        );
      } else {
        _lensBackdropLayerHandle.layer = null;
        paintForeground(layerContext, layerOffset);
      }
    }

    // 第 3 层：圆角裁切 + 背景滤镜链（模糊/调色层与透镜折射层分离，保证 1:1 物理纹理采样）
    _clipLayerHandle.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      clipRRect.shift(-offset),
      (PaintingContext clipContext, Offset clipOffset) {
        if (preLensFilter != null) {
          final preLensLayer = (_preLensBackdropLayerHandle.layer ??
              BackdropFilterLayer())
            ..filter = preLensFilter
            ..blendMode = BlendMode.srcOver
            ..backdropKey = _backdropKey;
          _preLensBackdropLayerHandle.layer = preLensLayer;
          clipContext.pushLayer(
            preLensLayer,
            (PaintingContext innerContext, Offset innerOffset) {
              paintLensOrForeground(
                innerContext,
                innerOffset,
                useBackdropKey: false,
              );
            },
            clipOffset,
          );
        } else {
          _preLensBackdropLayerHandle.layer = null;
          paintLensOrForeground(
            clipContext,
            clipOffset,
            useBackdropKey: true,
          );
        }
      },
      clipBehavior: Clip.antiAlias,
      oldLayer: _clipLayerHandle.layer,
    );
  }

  @override
  void dispose() {
    _clipLayerHandle.layer = null;
    _preLensBackdropLayerHandle.layer = null;
    _lensBackdropLayerHandle.layer = null;
    super.dispose();
  }
}
