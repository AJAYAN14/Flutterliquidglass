import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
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
    this.backdropTransform = GlassBackdropTransform.identity,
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

  /// 背景采样变换配置（放大倍率与焦点偏移），默认无变换。
  final GlassBackdropTransform backdropTransform;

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
  final List<Animation<double>> _routeAnimations = <Animation<double>>[];
  final List<ScrollPosition> _scrollPositions = <ScrollPosition>[];
  bool _postFrameCheckScheduled = false;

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
    _schedulePostFrameTransformCheck();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebindTransformListeners();
  }

  @override
  void didUpdateWidget(covariant LiquidGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.effects.lens.isEnabled && widget.effects.lens.isEnabled) {
      _schedulePostFrameTransformCheck();
    }
  }

  @override
  void dispose() {
    _detachTransformListeners();
    super.dispose();
  }

  void _rebindTransformListeners() {
    _detachTransformListeners();

    final route = ModalRoute.of(context);
    if (route != null) {
      _attachAnimation(route.animation);
      _attachAnimation(route.secondaryAnimation);
    }

    context.visitAncestorElements((Element element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        position.addListener(_onTransformDriverChanged);
        _scrollPositions.add(position);
      }
      return true;
    });
  }

  void _attachAnimation(Animation<double>? animation) {
    if (animation == null) return;
    animation.addListener(_onTransformDriverChanged);
    animation.addStatusListener(_onRouteAnimationStatusChanged);
    _routeAnimations.add(animation);
  }

  void _detachTransformListeners() {
    for (final animation in _routeAnimations) {
      animation.removeListener(_onTransformDriverChanged);
      animation.removeStatusListener(_onRouteAnimationStatusChanged);
    }
    _routeAnimations.clear();

    for (final position in _scrollPositions) {
      position.removeListener(_onTransformDriverChanged);
    }
    _scrollPositions.clear();
  }

  void _onTransformDriverChanged() {
    if (!mounted || !widget.effects.lens.isEnabled) return;
    final renderObject = context.findRenderObject();
    if (renderObject is _RenderLiquidGlass) {
      renderObject.markNeedsPaint();
    }
    _schedulePostFrameTransformCheck();
  }

  void _onRouteAnimationStatusChanged(AnimationStatus status) {
    if (!mounted || !widget.effects.lens.isEnabled) return;
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      final renderObject = context.findRenderObject();
      if (renderObject is _RenderLiquidGlass) {
        renderObject.markNeedsPaint();
      }
      _schedulePostFrameTransformCheck();
    }
  }

  void _schedulePostFrameTransformCheck() {
    if (_postFrameCheckScheduled) return;
    _postFrameCheckScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _postFrameCheckScheduled = false;
      if (!mounted || !widget.effects.lens.isEnabled) return;
      final renderObject = context.findRenderObject();
      if (renderObject is _RenderLiquidGlass) {
        renderObject.syncGlobalTransformIfChanged();
      }
    });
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
      backdropTransform: widget.backdropTransform,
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
    required this.backdropTransform,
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
  final GlassBackdropTransform backdropTransform;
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
      backdropTransform: backdropTransform,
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
      ..backdropTransform = backdropTransform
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
    required this._backdropTransform,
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

  GlassBackdropTransform _backdropTransform;
  set backdropTransform(GlassBackdropTransform value) {
    if (_backdropTransform == value) return;
    _backdropTransform = value;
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

  bool _hasPaintedMetrics = false;
  Offset _paintedGlobalOrigin = Offset.zero;
  Size _paintedScaledSize = Size.zero;
  double _paintedRotation = 0.0;

  @override
  bool get alwaysNeedsCompositing => true;

  ({
    Offset globalOrigin,
    Size scaledSize,
    double effectiveScale,
    double rotation,
  }) _computeGlobalMetrics() {
    // 从全局变换矩阵列向量提取真实缩放比与旋转角
    final transform = getTransformTo(null);
    final storage = transform.storage;
    final scaleX = math.sqrt(storage[0] * storage[0] + storage[1] * storage[1]);
    final scaleY = math.sqrt(storage[4] * storage[4] + storage[5] * storage[5]);
    final effectiveScale = math.min(scaleX, scaleY);
    final rotation = math.atan2(storage[1], storage[0]);
    final scaledSize = Size(size.width * scaleX, size.height * scaleY);
    final globalCenter = MatrixUtils.transformPoint(
      transform,
      Offset(size.width * 0.5, size.height * 0.5),
    );
    final globalOrigin = Offset(
      globalCenter.dx - scaledSize.width * 0.5,
      globalCenter.dy - scaledSize.height * 0.5,
    );
    return (
      globalOrigin: globalOrigin,
      scaledSize: scaledSize,
      effectiveScale: effectiveScale,
      rotation: rotation,
    );
  }

  /// 在路由转场结束或滚动静止后校对一次全局位置、尺寸与旋转角，如有偏移则触发重绘。
  void syncGlobalTransformIfChanged() {
    if (!attached || size.isEmpty || !_effects.lens.isEnabled) {
      return;
    }
    if (!_hasPaintedMetrics) {
      markNeedsPaint();
      return;
    }
    final metrics = _computeGlobalMetrics();
    final originDelta = (metrics.globalOrigin - _paintedGlobalOrigin);
    final sizeDeltaW = (metrics.scaledSize.width - _paintedScaledSize.width).abs();
    final sizeDeltaH =
        (metrics.scaledSize.height - _paintedScaledSize.height).abs();
    final rotationDelta = (metrics.rotation - _paintedRotation).abs();
    if (originDelta.dx.abs() > 0.05 ||
        originDelta.dy.abs() > 0.05 ||
        sizeDeltaW > 0.05 ||
        sizeDeltaH > 0.05 ||
        rotationDelta > 1e-4) {
      markNeedsPaint();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) {
      return;
    }

    final hasBackdropTransform = _backdropTransform.isEnabled;

    // 第 1 层 & 第 2 层：底层自定义绘制与外阴影
    // 当启用背景缩放/焦点偏移时，外阴影延后至裁切层之后绘制（仅作用于容器外部），
    // 防止放大镜采样偏移区域时将自身外阴影一并放大。
    if (!hasBackdropTransform || _onDrawBehind != null) {
      final behindPainter = GlassBehindPainter(
        borderRadius: _borderRadius,
        textDirection: _textDirection,
        shadow: hasBackdropTransform ? null : _shadow,
        onDrawBehind: _onDrawBehind,
      );
      context.canvas.save();
      context.canvas.translate(offset.dx, offset.dy);
      behindPainter.paint(context.canvas, size);
      context.canvas.restore();
    }

    final radii = CornerRadii.fromBorderRadius(
      _borderRadius,
      size,
      textDirection: _textDirection,
    );
    final bounds = offset & size;
    final clipRRect = radii.toRRect(bounds);

    final metrics = _computeGlobalMetrics();
    final effectiveScale = metrics.effectiveScale;
    final rotation = metrics.rotation;
    final scaledSize = metrics.scaledSize;
    final globalOrigin = metrics.globalOrigin;
    _hasPaintedMetrics = true;
    _paintedGlobalOrigin = globalOrigin;
    _paintedScaledSize = scaledSize;
    _paintedRotation = rotation;

    final thisCenter = Alignment.center.alongSize(size) + offset;
    ui.ImageFilter? preLensFilter = _backdropTransform.toImageFilter(thisCenter);
    final ui.ImageFilter? effectsPreLensFilter =
        _effects.buildPreLensImageFilter();
    if (effectsPreLensFilter != null) {
      preLensFilter = preLensFilter == null
          ? effectsPreLensFilter
          : ui.ImageFilter.compose(
              outer: effectsPreLensFilter,
              inner: preLensFilter,
            );
    }
    final ui.ImageFilter? lensFilter = _effects.buildLensImageFilter(
      origin: globalOrigin,
      screenSize: _screenSize,
      size: scaledSize,
      cornerRadii: radii.scale(effectiveScale),
      devicePixelRatio: _devicePixelRatio,
      scaleRatio: effectiveScale,
      rotation: rotation,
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

    // 第 3 层：圆角裁切 + 背景滤镜链
    // 前置滤镜层与透镜折射层依次推入并立即出栈，随后在根帧缓冲上绘制表面、高光、内阴影与子组件，
    // 避免嵌套的子 LiquidGlass（如玻璃面板内的滑块）落入父级离屏子通道引发采样坐标错位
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
            (PaintingContext _, Offset _) {},
            clipOffset,
          );
        } else {
          _preLensBackdropLayerHandle.layer = null;
        }

        if (lensFilter != null) {
          final lensLayer = (_lensBackdropLayerHandle.layer ??
              BackdropFilterLayer())
            ..filter = lensFilter
            ..blendMode = BlendMode.srcOver
            ..backdropKey = preLensFilter == null ? _backdropKey : null;
          _lensBackdropLayerHandle.layer = lensLayer;
          clipContext.pushLayer(
            lensLayer,
            (PaintingContext _, Offset _) {},
            clipOffset,
          );
        } else {
          _lensBackdropLayerHandle.layer = null;
        }

        paintForeground(clipContext, clipOffset);
      },
      clipBehavior: Clip.antiAlias,
      oldLayer: _clipLayerHandle.layer,
    );

    if (hasBackdropTransform && _shadow != null) {
      final deferredShadowPainter = GlassBehindPainter(
        borderRadius: _borderRadius,
        textDirection: _textDirection,
        shadow: _shadow,
      );
      context.canvas.save();
      context.canvas.translate(offset.dx, offset.dy);
      deferredShadowPainter.paint(context.canvas, size);
      context.canvas.restore();
    }
  }

  @override
  void dispose() {
    _clipLayerHandle.layer = null;
    _preLensBackdropLayerHandle.layer = null;
    _lensBackdropLayerHandle.layer = null;
    super.dispose();
  }
}
