import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../geometry/rounded_rect_geometry.dart';
import '../shaders/lens_shader.dart';

/// 背景采样变换配置，用于在滤镜链之前对采样背景执行缩放与焦点偏移。
@immutable
final class GlassBackdropTransform {
  /// 创建背景采样变换配置。
  ///
  /// [scale] 为背景放大倍率（必须大于 `0.0`，默认 `1.0`），
  /// [focalPointOffset] 为采样焦点相对容器中心的偏移量（逻辑像素 `dp`，默认 [ui.Offset.zero]）。
  /// 例如传入 `Offset(0.0, 80.0)` 时，容器中心将采样其正下方 `80.0dp` 处的内容并按 [scale] 倍放大。
  const GlassBackdropTransform({
    this.scale = 1.0,
    this.focalPointOffset = ui.Offset.zero,
  }) : assert(scale > 0.0, 'scale 必须大于 0.0');

  /// 无变换常量。
  static const GlassBackdropTransform identity = GlassBackdropTransform();

  /// 背景放大倍率。
  final double scale;

  /// 采样焦点相对容器中心的偏移量（逻辑像素 `dp`）。
  final ui.Offset focalPointOffset;

  /// 是否存在有效的缩放或偏移变换。
  bool get isEnabled => scale != 1.0 || focalPointOffset != ui.Offset.zero;

  /// 构建在局部图层坐标系下以 [center] 为中心、对准 `center + focalPointOffset` 的 4×4 变换矩阵。
  Matrix4 toMatrix(ui.Offset center) {
    return Matrix4.identity()
      ..translateByDouble(
        scale * (-focalPointOffset.dx - center.dx) + center.dx,
        scale * (-focalPointOffset.dy - center.dy) + center.dy,
        0.0,
        1.0,
      )
      ..scaleByDouble(scale, scale, scale, 1.0);
  }

  /// 生成对应的矩阵 [ui.ImageFilter]，无变换时返回 `null`。
  ui.ImageFilter? toImageFilter(
    ui.Offset center, {
    ui.FilterQuality filterQuality = ui.FilterQuality.high,
  }) {
    if (!isEnabled) {
      return null;
    }
    return ui.ImageFilter.matrix(
      toMatrix(center).storage,
      filterQuality: filterQuality,
    );
  }

  /// 复制并覆盖指定字段。
  GlassBackdropTransform copyWith({
    double? scale,
    ui.Offset? focalPointOffset,
  }) {
    return GlassBackdropTransform(
      scale: scale ?? this.scale,
      focalPointOffset: focalPointOffset ?? this.focalPointOffset,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassBackdropTransform &&
            scale == other.scale &&
            focalPointOffset == other.focalPointOffset;
  }

  @override
  int get hashCode => Object.hash(scale, focalPointOffset);
}

/// 背景高斯模糊效果配置。
@immutable
final class GlassBlur {
  /// 创建背景模糊配置。
  ///
  /// [radius] 为模糊半径（逻辑像素 `dp`，`<= 0` 表示关闭模糊），
  /// [tileMode] 为边缘采样策略，默认 [ui.TileMode.clamp]。
  const GlassBlur({
    this.radius = 0.0,
    this.tileMode = ui.TileMode.clamp,
  });

  /// 关闭模糊的默认常量。
  static const GlassBlur none = GlassBlur();

  /// 模糊半径（逻辑像素 `dp`）。
  final double radius;

  /// 边缘采样模式。
  final ui.TileMode tileMode;

  /// 是否启用模糊。
  bool get isEnabled => radius > 0.0;

  /// 换算后的高斯模糊标准差（逻辑像素 `dp`）。
  double get sigma => radius > 0.0 ? radius * 0.5 : 0.0;

  /// 生成对应的 [ui.ImageFilter]，关闭时返回 `null`。
  ui.ImageFilter? toImageFilter() {
    if (!isEnabled) {
      return null;
    }
    final blurSigma = sigma;
    return ui.ImageFilter.blur(
      sigmaX: blurSigma,
      sigmaY: blurSigma,
      tileMode: tileMode,
    );
  }

  /// 复制并覆盖指定字段。
  GlassBlur copyWith({
    double? radius,
    ui.TileMode? tileMode,
  }) {
    return GlassBlur(
      radius: radius ?? this.radius,
      tileMode: tileMode ?? this.tileMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassBlur &&
            radius == other.radius &&
            tileMode == other.tileMode;
  }

  @override
  int get hashCode => Object.hash(radius, tileMode);
}

/// 背景色彩调节配置（亮度、对比度、饱和度与透明度）。
@immutable
final class GlassColorControls {
  /// 创建背景色彩调节配置。
  ///
  /// [brightness] 范围建议 `-1.0..1.0`（默认 `0.0`），
  /// [contrast] 默认 `1.0`，[saturation] 默认 `1.0`，
  /// [opacity] 范围 `0.0..1.0`（默认 `1.0`）。
  const GlassColorControls({
    this.brightness = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.opacity = 1.0,
  });

  /// 无色彩调节常量。
  static const GlassColorControls identity = GlassColorControls();

  /// 鲜艳度增强预设（饱和度提升至 `1.5`）。
  static const GlassColorControls vibrancy = GlassColorControls(
    saturation: 1.5,
  );

  /// 亮度偏移量。
  final double brightness;

  /// 对比度系数。
  final double contrast;

  /// 饱和度系数。
  final double saturation;

  /// 不透明度系数（`0.0..1.0`）。
  final double opacity;

  /// 是否存在有效的色彩变换。
  bool get isEnabled =>
      brightness != 0.0 ||
      contrast != 1.0 ||
      saturation != 1.0 ||
      opacity != 1.0;

  /// 构建对应的 4×5 颜色矩阵。
  List<double> toColorMatrix() {
    final invSat = 1.0 - saturation;
    final r = 0.213 * invSat;
    final g = 0.715 * invSat;
    final b = 0.072 * invSat;

    final c = contrast;
    final t = (0.5 - c * 0.5 + brightness) * 255.0;
    final s = saturation;

    final cr = c * r;
    final cg = c * g;
    final cb = c * b;
    final cs = c * s;

    return <double>[
      cr + cs, cg, cb, 0.0, t,
      cr, cg + cs, cb, 0.0, t,
      cr, cg, cb + cs, 0.0, t,
      0.0, 0.0, 0.0, opacity.clamp(0.0, 1.0), 0.0,
    ];
  }

  /// 生成对应的 [ui.ColorFilter]，无变换时返回 `null`。
  ui.ColorFilter? toColorFilter() {
    if (!isEnabled) {
      return null;
    }
    return ui.ColorFilter.matrix(toColorMatrix());
  }

  /// 复制并覆盖指定字段。
  GlassColorControls copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? opacity,
  }) {
    return GlassColorControls(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      opacity: opacity ?? this.opacity,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassColorControls &&
            brightness == other.brightness &&
            contrast == other.contrast &&
            saturation == other.saturation &&
            opacity == other.opacity;
  }

  @override
  int get hashCode => Object.hash(brightness, contrast, saturation, opacity);
}

/// 边缘透镜折射与色散效果配置。
@immutable
final class GlassLens {
  /// 创建边缘透镜效果配置。
  ///
  /// [refractionHeight] 为边缘折射作用宽度（逻辑像素 `dp`），
  /// [refractionAmount] 为折射偏移强度（逻辑像素 `dp`），
  /// [enableDepthEffect] 控制是否叠加径向纵深感，
  /// [enableChromaticAberration] 控制是否启用 7 通道光谱色散。
  const GlassLens({
    this.refractionHeight = 0.0,
    this.refractionAmount = 0.0,
    this.enableDepthEffect = false,
    this.enableChromaticAberration = false,
    this.chromaticAberrationStrength = 1.0,
  });

  /// 关闭折射的默认常量。
  static const GlassLens none = GlassLens();

  /// 标准液态玻璃边缘折射预设。
  static const GlassLens standard = GlassLens(
    refractionHeight: 16.0,
    refractionAmount: 32.0,
    enableDepthEffect: true,
    enableChromaticAberration: true,
  );

  /// 边缘折射作用宽度（逻辑像素 `dp`）。
  final double refractionHeight;

  /// 折射偏移强度（逻辑像素 `dp`）。
  final double refractionAmount;

  /// 是否叠加径向纵深感。
  final bool enableDepthEffect;

  /// 是否启用 7 通道光谱色散。
  final bool enableChromaticAberration;

  /// 光谱色散强度系数，默认 `1.0`。
  final double chromaticAberrationStrength;

  /// 是否启用透镜折射。
  bool get isEnabled => refractionHeight > 0.0 && refractionAmount > 0.0;

  /// 复制并覆盖指定字段。
  GlassLens copyWith({
    double? refractionHeight,
    double? refractionAmount,
    bool? enableDepthEffect,
    bool? enableChromaticAberration,
    double? chromaticAberrationStrength,
  }) {
    return GlassLens(
      refractionHeight: refractionHeight ?? this.refractionHeight,
      refractionAmount: refractionAmount ?? this.refractionAmount,
      enableDepthEffect: enableDepthEffect ?? this.enableDepthEffect,
      enableChromaticAberration:
          enableChromaticAberration ?? this.enableChromaticAberration,
      chromaticAberrationStrength:
          chromaticAberrationStrength ?? this.chromaticAberrationStrength,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassLens &&
            refractionHeight == other.refractionHeight &&
            refractionAmount == other.refractionAmount &&
            enableDepthEffect == other.enableDepthEffect &&
            enableChromaticAberration == other.enableChromaticAberration &&
            chromaticAberrationStrength == other.chromaticAberrationStrength;
  }

  @override
  int get hashCode => Object.hash(
        refractionHeight,
        refractionAmount,
        enableDepthEffect,
        enableChromaticAberration,
        chromaticAberrationStrength,
      );
}

/// 液态玻璃背景效果链配置，按 `ColorFilter -> Blur -> Lens` 顺序生效。
@immutable
final class GlassEffects {
  /// 创建背景效果链配置。
  const GlassEffects({
    this.blur = GlassBlur.none,
    this.colorControls = GlassColorControls.identity,
    this.lens = GlassLens.none,
    this.customColorFilter,
  });

  /// 无背景效果常量。
  static const GlassEffects none = GlassEffects();

  /// 标准液态玻璃预设（鲜艳度增强 + 轻度模糊 + 边缘折射色散）。
  static const GlassEffects standard = GlassEffects(
    blur: GlassBlur(radius: 4.0),
    colorControls: GlassColorControls.vibrancy,
    lens: GlassLens.standard,
  );

  /// 背景模糊配置。
  final GlassBlur blur;

  /// 背景色彩调节配置。
  final GlassColorControls colorControls;

  /// 边缘透镜折射配置。
  final GlassLens lens;

  /// 可选的额外自定义颜色滤镜。
  final ui.ColorFilter? customColorFilter;

  /// 构建折射前置滤镜链（`ColorControls -> customColorFilter -> Blur`）。
  ///
  /// 若前置效果均未启用则返回 `null`。
  ui.ImageFilter? buildPreLensImageFilter() {
    ui.ImageFilter? current = colorControls.toColorFilter();

    if (customColorFilter != null) {
      current = current == null
          ? customColorFilter
          : ui.ImageFilter.compose(outer: customColorFilter!, inner: current);
    }

    final blurFilter = blur.toImageFilter();
    if (blurFilter != null) {
      current = current == null
          ? blurFilter
          : ui.ImageFilter.compose(outer: blurFilter, inner: current);
    }

    return current;
  }

  /// 构建独立的透镜折射/色散 [ui.ImageFilter]。
  ///
  /// 独立于模糊层执行，避免 Impeller 中 `ImageFilter.blur` 的降采样与扩边影响折射纹理坐标。
  ui.ImageFilter? buildLensImageFilter({
    required ui.Size size,
    required CornerRadii cornerRadii,
    required double devicePixelRatio,
    ui.Offset origin = ui.Offset.zero,
    ui.Size screenSize = ui.Size.zero,
    double scaleRatio = 1.0,
    double rotation = 0.0,
  }) {
    if (!lens.isEnabled) {
      return null;
    }
    final safeScale = scaleRatio > 0.0 ? scaleRatio : 1.0;
    return LensShader.createImageFilter(
      LensShaderParams(
        origin: origin,
        screenSize: screenSize,
        rectSize: size,
        cornerRadii: cornerRadii,
        refractionHeight: lens.refractionHeight * safeScale,
        refractionAmount: lens.refractionAmount * safeScale,
        devicePixelRatio: devicePixelRatio,
        rotation: rotation,
        enableDepthEffect: lens.enableDepthEffect,
        enableChromaticAberration: lens.enableChromaticAberration,
        chromaticAberrationStrength: lens.chromaticAberrationStrength,
      ),
    );
  }

  /// 按 `ColorControls -> customColorFilter -> Blur -> Lens` 顺序组合 [ui.ImageFilter]。
  ///
  /// 若全部效果均未启用则返回 `null`。
  ui.ImageFilter? buildImageFilter({
    required ui.Size size,
    required CornerRadii cornerRadii,
    required double devicePixelRatio,
    ui.Offset origin = ui.Offset.zero,
    ui.Size screenSize = ui.Size.zero,
    double scaleRatio = 1.0,
    double rotation = 0.0,
  }) {
    ui.ImageFilter? current = buildPreLensImageFilter();
    final lensFilter = buildLensImageFilter(
      origin: origin,
      screenSize: screenSize,
      size: size,
      cornerRadii: cornerRadii,
      devicePixelRatio: devicePixelRatio,
      scaleRatio: scaleRatio,
      rotation: rotation,
    );
    if (lensFilter != null) {
      current = current == null
          ? lensFilter
          : ui.ImageFilter.compose(outer: lensFilter, inner: current);
    }
    return current;
  }

  /// 复制并覆盖指定字段。
  GlassEffects copyWith({
    GlassBlur? blur,
    GlassColorControls? colorControls,
    GlassLens? lens,
    ui.ColorFilter? customColorFilter,
  }) {
    return GlassEffects(
      blur: blur ?? this.blur,
      colorControls: colorControls ?? this.colorControls,
      lens: lens ?? this.lens,
      customColorFilter: customColorFilter ?? this.customColorFilter,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassEffects &&
            blur == other.blur &&
            colorControls == other.colorControls &&
            lens == other.lens &&
            customColorFilter == other.customColorFilter;
  }

  @override
  int get hashCode =>
      Object.hash(blur, colorControls, lens, customColorFilter);
}
