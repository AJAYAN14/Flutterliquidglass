import 'dart:math' as math;
import 'dart:ui' as ui;

import '../geometry/rounded_rect_geometry.dart';
import 'liquid_glass_shader_cache.dart';

/// 边缘高光着色器构建器。
///
/// 集中管理方向性高光与环境双色高光的 Uniform 槽位索引。
abstract final class HighlightShader {
  /// 创建方向性边缘高光着色器。
  ///
  /// [size] 与 [cornerRadii] 单位为逻辑像素（dp），[angleDegrees] 为光照角度（度），
  /// [falloff] 为衰减指数，[color] 为高光颜色。
  static ui.FragmentShader? createDefaultHighlight({
    required ui.Size size,
    required CornerRadii cornerRadii,
    required ui.Color color,
    required double angleDegrees,
    required double falloff,
  }) {
    if (size.isEmpty) {
      return null;
    }
    final program = LiquidGlassShaderCache.getProgramSync(
      LiquidGlassShaderAssets.defaultHighlight,
    );
    if (program == null) {
      return null;
    }

    final shader = program.fragmentShader();
    final radians = angleDegrees * math.pi / 180.0;
    shader
      ..setFloat(0, size.width) // uSize.x
      ..setFloat(1, size.height) // uSize.y
      ..setFloat(2, cornerRadii.topLeft) // uCornerRadii.x
      ..setFloat(3, cornerRadii.topRight) // uCornerRadii.y
      ..setFloat(4, cornerRadii.bottomRight) // uCornerRadii.z
      ..setFloat(5, cornerRadii.bottomLeft) // uCornerRadii.w
      ..setFloat(6, color.r) // uColor.r
      ..setFloat(7, color.g) // uColor.g
      ..setFloat(8, color.b) // uColor.b
      ..setFloat(9, color.a) // uColor.a
      ..setFloat(10, radians) // uAngle
      ..setFloat(11, falloff); // uFalloff
    return shader;
  }

  /// 创建环境明暗双色边缘高光着色器。
  ///
  /// [size] 与 [cornerRadii] 单位为逻辑像素（dp），[angleDegrees] 为光照角度（度），
  /// [falloff] 为衰减指数，[alpha] 为整体不透明度（`0.0..1.0`）。
  static ui.FragmentShader? createAmbientHighlight({
    required ui.Size size,
    required CornerRadii cornerRadii,
    required double angleDegrees,
    required double falloff,
    required double alpha,
  }) {
    if (size.isEmpty) {
      return null;
    }
    final program = LiquidGlassShaderCache.getProgramSync(
      LiquidGlassShaderAssets.ambientHighlight,
    );
    if (program == null) {
      return null;
    }

    final shader = program.fragmentShader();
    final radians = angleDegrees * math.pi / 180.0;
    shader
      ..setFloat(0, size.width) // uSize.x
      ..setFloat(1, size.height) // uSize.y
      ..setFloat(2, cornerRadii.topLeft) // uCornerRadii.x
      ..setFloat(3, cornerRadii.topRight) // uCornerRadii.y
      ..setFloat(4, cornerRadii.bottomRight) // uCornerRadii.z
      ..setFloat(5, cornerRadii.bottomLeft) // uCornerRadii.w
      ..setFloat(6, radians) // uAngle
      ..setFloat(7, falloff) // uFalloff
      ..setFloat(8, alpha.clamp(0.0, 1.0)); // uAlpha
    return shader;
  }
}
