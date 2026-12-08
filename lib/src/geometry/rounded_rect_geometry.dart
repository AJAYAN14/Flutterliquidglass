import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 四角圆角半径值集合，单位与构造来源一致（逻辑像素 `dp` 或物理像素 `px`）。
@immutable
final class CornerRadii {
  /// 创建四角圆角半径集合。
  const CornerRadii({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  /// 创建四角等半径集合。
  const CornerRadii.circular(double radius)
      : topLeft = radius,
        topRight = radius,
        bottomRight = radius,
        bottomLeft = radius;

  /// 零圆角常量。
  static const CornerRadii zero = CornerRadii.circular(0);

  /// 左上角半径。
  final double topLeft;

  /// 右上角半径。
  final double topRight;

  /// 右下角半径。
  final double bottomRight;

  /// 左下角半径。
  final double bottomLeft;

  /// 从 [BorderRadiusGeometry] 与目标 [size] 解析四角半径，并钳制在最短边的一半以内。
  factory CornerRadii.fromBorderRadius(
    BorderRadiusGeometry borderRadius,
    Size size, {
    TextDirection textDirection = TextDirection.ltr,
  }) {
    final resolved = borderRadius.resolve(textDirection);
    final maxRadius = math.max(0.0, size.shortestSide * 0.5);

    double clampRadius(Radius radius) {
      final average = (radius.x.abs() + radius.y.abs()) * 0.5;
      return average.clamp(0.0, maxRadius);
    }

    return CornerRadii(
      topLeft: clampRadius(resolved.topLeft),
      topRight: clampRadius(resolved.topRight),
      bottomRight: clampRadius(resolved.bottomRight),
      bottomLeft: clampRadius(resolved.bottomLeft),
    );
  }

  /// 按 [scale] 等比缩放四角半径（用于逻辑像素到物理像素的换算）。
  CornerRadii scale(double scale) {
    return CornerRadii(
      topLeft: topLeft * scale,
      topRight: topRight * scale,
      bottomRight: bottomRight * scale,
      bottomLeft: bottomLeft * scale,
    );
  }

  /// 转换为用于绘制与裁切的 [RRect]。
  RRect toRRect(Rect rect) {
    return RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(topLeft),
      topRight: Radius.circular(topRight),
      bottomRight: Radius.circular(bottomRight),
      bottomLeft: Radius.circular(bottomLeft),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CornerRadii &&
            topLeft == other.topLeft &&
            topRight == other.topRight &&
            bottomRight == other.bottomRight &&
            bottomLeft == other.bottomLeft;
  }

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);
}

/// 圆角矩形有向距离场（SDF）与光学曲线数学工具。
abstract final class RoundedRectMath {
  /// 根据以矩形中心为原点的坐标 [centeredCoord] 返回对应象限的圆角半径。
  static double radiusAt(Offset centeredCoord, CornerRadii radii) {
    if (centeredCoord.dx >= 0.0) {
      return centeredCoord.dy <= 0.0 ? radii.topRight : radii.bottomRight;
    }
    return centeredCoord.dy <= 0.0 ? radii.topLeft : radii.bottomLeft;
  }

  /// 计算圆角矩形有向距离场（SDF）值：内部为负，边界为 0，外部为正。
  static double sdRoundedRect(
    Offset centeredCoord,
    Size halfSize,
    double radius,
  ) {
    final cx = centeredCoord.dx.abs() - (halfSize.width - radius);
    final cy = centeredCoord.dy.abs() - (halfSize.height - radius);
    final ox = math.max(cx, 0.0);
    final oy = math.max(cy, 0.0);
    final outside = math.sqrt(ox * ox + oy * oy) - radius;
    final inside = math.min(math.max(cx, cy), 0.0);
    return outside + inside;
  }

  /// 计算圆角矩形边缘折射的圆弧映射曲线，输入 [x] 自动钳制于 `[0.0, 1.0]`。
  static double circleMap(double x) {
    final clamped = x.clamp(0.0, 1.0);
    return 1.0 - math.sqrt(math.max(0.0, 1.0 - clamped * clamped));
  }
}
