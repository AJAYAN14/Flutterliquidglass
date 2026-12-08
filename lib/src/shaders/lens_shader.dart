import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../geometry/rounded_rect_geometry.dart';
import 'liquid_glass_shader_cache.dart';

/// 透镜折射与色散着色器参数封装。
///
/// 集中管理物理像素换算与 GLSL Uniform 槽位索引，避免业务层直接操作裸下标。
@immutable
final class LensShaderParams {
  /// 创建透镜着色器参数。
  ///
  /// [rectSize] 为组件逻辑像素尺寸（dp），[offset] 为中心逻辑偏移（dp），
  /// [cornerRadii] 为逻辑像素圆角半径（dp），[refractionHeight] 与
  /// [refractionAmount] 为逻辑像素折射参数（dp），[devicePixelRatio] 为设备像素比。
  const LensShaderParams({
    required this.rectSize,
    required this.cornerRadii,
    required this.refractionHeight,
    required this.refractionAmount,
    required this.devicePixelRatio,
    this.origin = ui.Offset.zero,
    this.screenSize = ui.Size.zero,
    this.rotation = 0.0,
    this.enableDepthEffect = false,
    this.enableChromaticAberration = false,
    this.chromaticAberrationStrength = 1.0,
  });

  /// 组件在屏幕逻辑坐标系中的尺寸（dp）。
  final ui.Size rectSize;

  /// 组件左上角在屏幕逻辑坐标系中的位置（dp）。
  final ui.Offset origin;

  /// 屏幕逻辑像素尺寸（dp）。
  final ui.Size screenSize;

  /// 组件在屏幕坐标系中的旋转角度（弧度，顺时针为正）。
  final double rotation;

  /// 四角逻辑像素圆角半径（dp）。
  final CornerRadii cornerRadii;

  /// 边缘折射作用宽度（dp，必须大于 0）。
  final double refractionHeight;

  /// 边缘折射偏移强度（dp，必须大于 0）。
  final double refractionAmount;

  /// 设备像素比，用于将逻辑像素换算为物理像素。
  final double devicePixelRatio;

  /// 是否启用径向纵深感。
  final bool enableDepthEffect;

  /// 是否启用 7 通道光谱色散。
  final bool enableChromaticAberration;

  /// 色散强度系数，默认 `1.0`。
  final double chromaticAberrationStrength;

  /// 换算为物理像素后的浮点 Uniform 数组（从槽位 2 开始依次写入）。
  ///
  /// 槽位 0..1 保留给引擎自动注入的输入纹理尺寸 `uSize`。
  List<double> toPhysicalUniformValues() {
    final dpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
    final physicalRadii = cornerRadii.scale(dpr);
    final values = <double>[
      origin.dx * dpr, // [2] uOrigin.x
      origin.dy * dpr, // [3] uOrigin.y
      rectSize.width * dpr, // [4] uRectSize.x
      rectSize.height * dpr, // [5] uRectSize.y
      physicalRadii.topLeft, // [6] uCornerRadii.x
      physicalRadii.topRight, // [7] uCornerRadii.y
      physicalRadii.bottomRight, // [8] uCornerRadii.z
      physicalRadii.bottomLeft, // [9] uCornerRadii.w
      refractionHeight * dpr, // [10] uRefractionHeight
      -refractionAmount * dpr, // [11] uRefractionAmount（负值实现向内凸透镜折射）
      enableDepthEffect ? 1.0 : 0.0, // [12] uDepthEffect
      screenSize.width * dpr, // [13] uScreenSize.x
      screenSize.height * dpr, // [14] uScreenSize.y
      rotation, // [15] uRotation
    ];
    if (enableChromaticAberration) {
      values.add(chromaticAberrationStrength); // [16] uChromaticAberration
    }
    return values;
  }
}

/// 圆角矩形透镜折射着色器构建器。
abstract final class LensShader {
  /// 槽位 0..1 由 `ImageFilter.shader` 引擎自动填充输入纹理尺寸。
  static const int firstUserFloatSlot = 2;

  /// 根据 [params] 同步创建配置完成的 [ui.FragmentShader]。
  ///
  /// 当对应 [ui.FragmentProgram] 尚未加载完成或参数无效时返回 `null`。
  static ui.FragmentShader? createShader(LensShaderParams params) {
    if (params.refractionHeight <= 0 ||
        params.refractionAmount <= 0 ||
        params.rectSize.isEmpty) {
      return null;
    }

    final assetPath = params.enableChromaticAberration
        ? LiquidGlassShaderAssets.roundedRectRefractionDispersion
        : LiquidGlassShaderAssets.roundedRectRefraction;
    final program = LiquidGlassShaderCache.getProgramSync(assetPath);
    if (program == null) {
      return null;
    }

    final shader = program.fragmentShader();
    final values = params.toPhysicalUniformValues();
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(firstUserFloatSlot + i, values[i]);
    }
    return shader;
  }

  /// 创建可用于 `BackdropFilter` 的折射 [ui.ImageFilter]。
  ///
  /// 在不支持 `ImageFilter.shader` 的渲染后端上返回 `null`。
  static ui.ImageFilter? createImageFilter(LensShaderParams params) {
    if (!ui.ImageFilter.isShaderFilterSupported) {
      return null;
    }
    final shader = createShader(params);
    if (shader == null) {
      return null;
    }
    return ui.ImageFilter.shader(shader);
  }
}
