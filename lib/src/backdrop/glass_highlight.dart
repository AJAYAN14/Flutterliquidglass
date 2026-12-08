import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// 边缘高光渲染样式基类。
@immutable
sealed class HighlightStyle {
  const HighlightStyle();

  /// 高光基础颜色。
  ui.Color get color;

  /// 高光叠加混合模式。
  ui.BlendMode get blendMode;
}

/// 方向性高光样式：按光照方向角与边缘法线点积计算衰减强度。
@immutable
final class DefaultHighlightStyle extends HighlightStyle {
  /// 创建方向性高光样式。
  ///
  /// [angle] 为光照方向角（度，默认 `45.0`），[falloff] 为衰减指数（默认 `1.0`）。
  const DefaultHighlightStyle({
    this.color = const ui.Color(0x80FFFFFF),
    this.blendMode = ui.BlendMode.plus,
    this.angle = 45.0,
    this.falloff = 1.0,
  });

  @override
  final ui.Color color;

  @override
  final ui.BlendMode blendMode;

  /// 光照方向角（度）。
  final double angle;

  /// 高光衰减指数，值越大高光越集中。
  final double falloff;

  /// 复制并覆盖指定字段。
  DefaultHighlightStyle copyWith({
    ui.Color? color,
    ui.BlendMode? blendMode,
    double? angle,
    double? falloff,
  }) {
    return DefaultHighlightStyle(
      color: color ?? this.color,
      blendMode: blendMode ?? this.blendMode,
      angle: angle ?? this.angle,
      falloff: falloff ?? this.falloff,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DefaultHighlightStyle &&
            color == other.color &&
            blendMode == other.blendMode &&
            angle == other.angle &&
            falloff == other.falloff;
  }

  @override
  int get hashCode => Object.hash(color, blendMode, angle, falloff);
}

/// 环境明暗双色高光样式：迎光侧呈亮色，背光侧呈暗色。
@immutable
final class AmbientHighlightStyle extends HighlightStyle {
  /// 创建环境明暗高光样式。
  ///
  /// [intensity] 为整体强度（`0.0..1.0`，默认 `0.38`），
  /// [angle] 为光照方向角（度，默认 `45.0`），[falloff] 为衰减指数（默认 `1.0`）。
  const AmbientHighlightStyle({
    this.intensity = 0.38,
    this.angle = 45.0,
    this.falloff = 1.0,
  });

  /// 整体高光强度（`0.0..1.0`）。
  final double intensity;

  /// 光照方向角（度）。
  final double angle;

  /// 衰减指数。
  final double falloff;

  @override
  ui.Color get color =>
      const ui.Color(0xFFFFFFFF).withValues(alpha: intensity.clamp(0.0, 1.0));

  @override
  ui.BlendMode get blendMode => ui.BlendMode.srcOver;

  /// 复制并覆盖指定字段。
  AmbientHighlightStyle copyWith({
    double? intensity,
    double? angle,
    double? falloff,
  }) {
    return AmbientHighlightStyle(
      intensity: intensity ?? this.intensity,
      angle: angle ?? this.angle,
      falloff: falloff ?? this.falloff,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AmbientHighlightStyle &&
            intensity == other.intensity &&
            angle == other.angle &&
            falloff == other.falloff;
  }

  @override
  int get hashCode => Object.hash(intensity, angle, falloff);
}

/// 纯色均匀边缘高光样式。
@immutable
final class PlainHighlightStyle extends HighlightStyle {
  /// 创建纯色高光样式。
  const PlainHighlightStyle({
    this.color = const ui.Color(0x61FFFFFF),
    this.blendMode = ui.BlendMode.plus,
  });

  @override
  final ui.Color color;

  @override
  final ui.BlendMode blendMode;

  /// 复制并覆盖指定字段。
  PlainHighlightStyle copyWith({
    ui.Color? color,
    ui.BlendMode? blendMode,
  }) {
    return PlainHighlightStyle(
      color: color ?? this.color,
      blendMode: blendMode ?? this.blendMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PlainHighlightStyle &&
            color == other.color &&
            blendMode == other.blendMode;
  }

  @override
  int get hashCode => Object.hash(color, blendMode);
}

/// 液态玻璃边缘高光配置。
@immutable
final class GlassHighlight {
  /// 创建边缘高光配置。
  ///
  /// [width] 为高光描边宽度（逻辑像素 `dp`，默认 `0.5`），
  /// [blurRadius] 为柔化模糊半径（逻辑像素 `dp`，默认 `width / 2`），
  /// [alpha] 为整体不透明度（`0.0..1.0`，默认 `1.0`）。
  const GlassHighlight({
    this.width = 0.5,
    double? blurRadius,
    this.alpha = 1.0,
    this.style = const DefaultHighlightStyle(),
  }) : blurRadius = blurRadius ?? width * 0.5;

  /// 默认方向性高光预设。
  static const GlassHighlight standard = GlassHighlight();

  /// 环境明暗双色高光预设。
  static const GlassHighlight ambient = GlassHighlight(
    style: AmbientHighlightStyle(),
  );

  /// 纯色均匀高光预设。
  static const GlassHighlight plain = GlassHighlight(
    style: PlainHighlightStyle(),
  );

  /// 边缘高光宽度（逻辑像素 `dp`）。
  final double width;

  /// 边缘高光模糊半径（逻辑像素 `dp`）。
  final double blurRadius;

  /// 整体不透明度（`0.0..1.0`）。
  final double alpha;

  /// 高光样式配置。
  final HighlightStyle style;

  /// 复制并覆盖指定字段。
  GlassHighlight copyWith({
    double? width,
    double? blurRadius,
    double? alpha,
    HighlightStyle? style,
  }) {
    return GlassHighlight(
      width: width ?? this.width,
      blurRadius: blurRadius ?? this.blurRadius,
      alpha: alpha ?? this.alpha,
      style: style ?? this.style,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassHighlight &&
            width == other.width &&
            blurRadius == other.blurRadius &&
            alpha == other.alpha &&
            style == other.style;
  }

  @override
  int get hashCode => Object.hash(width, blurRadius, alpha, style);
}
