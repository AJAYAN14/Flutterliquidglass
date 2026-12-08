---
trigger: always_on
description: Flutter GLSL 片元着色器（.frag）编写、Uniform 封装与性能优化规范
---

# GLSL 片元着色器规范

## 1. 文件存放与注册

- 所有自定义片元着色器统一存放于 `shaders/` 目录，并在 `pubspec.yaml` 的 `flutter.shaders` 中显式声明。
- 每个 `.frag` 文件头部必须声明 `#version 460 core` 与 `#include <flutter/runtime_effect.glsl>`，片元坐标统一通过 `FlutterFragCoord().xy` 获取。

## 2. 坐标系与纹理采样

- 采样背景纹理时，将像素坐标归一化至 `[0.0, 1.0]` UV 区间并做边界钳制：`texture(uTexture, clamp(coord / uSize, 0.0, 1.0))`。
- 明确区分逻辑像素（dp）与物理像素（px），在 Dart 侧传入尺寸、圆角半径与折射高度前按 `devicePixelRatio` 统一换算。
- 使用 `ImageFilter.shader` 时，严格遵守 Flutter 隐式注入输入纹理尺寸与采样器的 Uniform 声明顺序。

## 3. 光学算法与分支优化

- 圆角矩形 SDF、梯度法线、折射偏移曲线（`circleMap`）、7 通道光谱色散权重与方向性高光衰减（`pow(abs(dot(grad, normal)), falloff)`）必须保证数学精度与边界稳定性（避免除零与 NaN）。
- **按需分支控制采样数**：
  - 未开启色散时使用单次采样的折射着色器（`rounded_rect_refraction.frag`）。
  - 仅在开启色散时切换至 7 次采样色散着色器（`rounded_rect_refraction_dispersion.frag`）。

## 4. Dart 侧封装与缓存

- **强类型封装**：每个 `.frag` 必须对应独立的 Dart 封装类（`*_shader.dart`），集中管理 `setFloat(index, value)` 槽位顺序，严禁在 Widget 或 Painter 中硬编码 Uniform 下标。
- **全局缓存复用**：通过统一缓存预加载并复用 `ui.FragmentProgram`，严禁在 `build()` 或每帧 `paint()` 中调用 `FragmentProgram.fromAsset()`。
