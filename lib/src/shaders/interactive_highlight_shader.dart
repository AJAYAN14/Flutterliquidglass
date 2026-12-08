import 'dart:ui' as ui;

import 'liquid_glass_shader_cache.dart';

/// 交互式径向发光高光着色器参数。
///
/// 所有尺寸与坐标参数均使用逻辑像素（dp）。
final class InteractiveHighlightShaderParams {
  /// 创建交互式高光着色器参数。
  const InteractiveHighlightShaderParams({
    required this.size,
    required this.color,
    required this.radius,
    required this.position,
  });

  /// 绘制区域尺寸（逻辑像素）。
  final ui.Size size;

  /// 高光颜色（传入着色器前会自动执行预乘 Alpha 换算）。
  final ui.Color color;

  /// 径向衰减外半径（逻辑像素）。
  final double radius;

  /// 发光中心坐标（逻辑像素）。
  final ui.Offset position;

  /// 生成按 Uniform 槽位顺序排列的浮点数组。
  List<double> toUniformValues() {
    final alpha = color.a.clamp(0.0, 1.0);
    final clampedX = position.dx.clamp(0.0, size.width);
    final clampedY = position.dy.clamp(0.0, size.height);
    return <double>[
      size.width, // [0] uSize.x
      size.height, // [1] uSize.y
      color.r * alpha, // [2] uColor.r（预乘）
      color.g * alpha, // [3] uColor.g（预乘）
      color.b * alpha, // [4] uColor.b（预乘）
      alpha, // [5] uColor.a
      radius, // [6] uRadius
      clampedX, // [7] uPosition.x
      clampedY, // [8] uPosition.y
    ];
  }
}

/// 交互式径向发光高光着色器构建器。
abstract final class InteractiveHighlightShader {
  /// 创建配置完成的交互式高光 [ui.FragmentShader]。
  ///
  /// 着色器未预加载或区域尺寸为空时返回 `null`。
  static ui.FragmentShader? create(InteractiveHighlightShaderParams params) {
    if (params.size.isEmpty || params.radius <= 0.0) {
      return null;
    }
    final program = LiquidGlassShaderCache.getProgramSync(
      LiquidGlassShaderAssets.interactiveHighlight,
    );
    if (program == null) {
      return null;
    }

    final values = params.toUniformValues();
    final shader = program.fragmentShader();
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    return shader;
  }
}
