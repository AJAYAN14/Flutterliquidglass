import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// 液态玻璃外部阴影配置。
@immutable
final class GlassShadow {
  /// 创建外部阴影配置。
  ///
  /// [radius] 为阴影模糊半径（逻辑像素 `dp`，默认 `24.0`），
  /// [offset] 为阴影偏移量（逻辑像素 `dp`，默认垂直向下 `radius / 6`），
  /// [color] 为阴影基础色（默认 10% 黑色），[alpha] 为整体不透明度（`0.0..1.0`）。
  const GlassShadow({
    this.radius = 24.0,
    ui.Offset? offset,
    this.color = const ui.Color(0x1A000000),
    this.alpha = 1.0,
    this.blendMode = ui.BlendMode.srcOver,
    // ignore: prefer_initializing_formals
  }) : _offset = offset;

  /// 默认外部阴影预设。
  static const GlassShadow standard = GlassShadow();

  /// 阴影模糊半径（逻辑像素 `dp`）。
  final double radius;

  final ui.Offset? _offset;

  /// 阴影偏移量（逻辑像素 `dp`），未显式指定时默认为 `(0.0, radius / 6.0)`。
  ui.Offset get offset => _offset ?? ui.Offset(0.0, radius / 6.0);

  /// 阴影基础颜色。
  final ui.Color color;

  /// 整体不透明度（`0.0..1.0`）。
  final double alpha;

  /// 混合模式。
  final ui.BlendMode blendMode;

  /// 复制并覆盖指定字段。
  GlassShadow copyWith({
    double? radius,
    ui.Offset? offset,
    ui.Color? color,
    double? alpha,
    ui.BlendMode? blendMode,
  }) {
    return GlassShadow(
      radius: radius ?? this.radius,
      offset: offset ?? this.offset,
      color: color ?? this.color,
      alpha: alpha ?? this.alpha,
      blendMode: blendMode ?? this.blendMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassShadow &&
            radius == other.radius &&
            offset == other.offset &&
            color == other.color &&
            alpha == other.alpha &&
            blendMode == other.blendMode;
  }

  @override
  int get hashCode => Object.hash(radius, offset, color, alpha, blendMode);
}

/// 液态玻璃内部阴影配置。
@immutable
final class GlassInnerShadow {
  /// 创建内部阴影配置。
  ///
  /// [radius] 为内阴影模糊半径（逻辑像素 `dp`，默认 `24.0`），
  /// [offset] 为内阴影偏移量（逻辑像素 `dp`，默认垂直向下 `radius`），
  /// [color] 为内阴影基础色（默认 15% 黑色），[alpha] 为整体不透明度（`0.0..1.0`）。
  const GlassInnerShadow({
    this.radius = 24.0,
    ui.Offset? offset,
    this.color = const ui.Color(0x26000000),
    this.alpha = 1.0,
    this.blendMode = ui.BlendMode.srcOver,
    // ignore: prefer_initializing_formals
  }) : _offset = offset;

  /// 默认内部阴影预设。
  static const GlassInnerShadow standard = GlassInnerShadow();

  /// 内阴影模糊半径（逻辑像素 `dp`）。
  final double radius;

  final ui.Offset? _offset;

  /// 内阴影偏移量（逻辑像素 `dp`），未显式指定时默认为 `(0.0, radius)`。
  ui.Offset get offset => _offset ?? ui.Offset(0.0, radius);

  /// 内阴影基础颜色。
  final ui.Color color;

  /// 整体不透明度（`0.0..1.0`）。
  final double alpha;

  /// 混合模式。
  final ui.BlendMode blendMode;

  /// 在 [start] 与 [stop] 之间按插值比例 [t] 线性插值内阴影参数。
  static GlassInnerShadow lerp(
    GlassInnerShadow start,
    GlassInnerShadow stop,
    double t,
  ) {
    return GlassInnerShadow(
      radius: ui.lerpDouble(start.radius, stop.radius, t) ?? start.radius,
      offset: ui.Offset.lerp(start.offset, stop.offset, t) ?? start.offset,
      color: ui.Color.lerp(start.color, stop.color, t) ?? start.color,
      alpha: ui.lerpDouble(start.alpha, stop.alpha, t) ?? start.alpha,
      blendMode: t < 0.5 ? start.blendMode : stop.blendMode,
    );
  }

  /// 复制并覆盖指定字段。
  GlassInnerShadow copyWith({
    double? radius,
    ui.Offset? offset,
    ui.Color? color,
    double? alpha,
    ui.BlendMode? blendMode,
  }) {
    return GlassInnerShadow(
      radius: radius ?? this.radius,
      offset: offset ?? this.offset,
      color: color ?? this.color,
      alpha: alpha ?? this.alpha,
      blendMode: blendMode ?? this.blendMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GlassInnerShadow &&
            radius == other.radius &&
            offset == other.offset &&
            color == other.color &&
            alpha == other.alpha &&
            blendMode == other.blendMode;
  }

  @override
  int get hashCode => Object.hash(radius, offset, color, alpha, blendMode);
}
