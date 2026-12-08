---
trigger: always_on
description: Flutter Liquid Glass 项目范围、目标平台、渲染管线与开发验证规范
---

# 项目架构与渲染管线规范

## 1. 范围与目标平台

- **参考目录只读**：`参考项目/` 目录仅供查阅，严禁修改、删除或格式化其中任何文件。
- **目标平台**：仅面向 **Android（Impeller 渲染引擎：Vulkan / OpenGL ES）**；Flutter SDK 基线为 `>= 3.27`（本机环境 `3.44.3` / Dart `3.12.2`）。
- **原生惯用设计**：采用 Flutter 原生体系（`Widget`、`RenderProxyBox`、`BackdropFilter`、`ImageFilter`、`CustomPainter`、`SpringSimulation`）构建液态玻璃能力，核心库与演示页面清晰解耦。

## 2. 渲染管线与背景采样

- **主路径（Impeller）**：优先使用 `BackdropFilter` 配合 `ImageFilter.shader(fragmentShader)` 与 `ImageFilter.compose` 串联模糊、调色与折射，实现零拷贝实时背景采样。
- **能力检测与降级**：调用 `ImageFilter.shader` 前必须检查 `ImageFilter.isShaderFilterSupported`；在不支持的运行环境（如无头测试或 Skia 回退）中自动降级为标准模糊、半透明表面与高光，不得抛出异常。
- **性能约束**：严禁在滚动或动画的每帧 `paint()` 中调用 `RepaintBoundary.toImage()` 截屏替代 `BackdropFilter`。

## 3. 视觉绘制分层顺序

液态玻璃容器严格按以下由底向顶的顺序绘制：

1. 背景自定义层（`onDrawBehind`）
2. 外部阴影（`Shadow`）
3. 形状裁切（圆角矩形 / 连续圆角）+ 背景效果链（`Blur` → `ColorFilter` / Vibrancy → `Lens` 折射/色散）
4. 玻璃表面着色层（`onDrawSurface`）
5. 边缘高光（`Highlight`：`Default` / `Ambient` / `Plain`）
6. 内阴影（`InnerShadow`）
7. 子组件 `child` 与前景自定义层（`onDrawFront`）

## 4. Dart 编码与交互规范

- 使用 Dart 3 惯用特性（`sealed class`、`switch` 表达式、pattern matching、`const` 构造函数）。
- 所有样式与效果配置对象必须标记 `@immutable`，并完整实现 `==`、`hashCode` 与 `copyWith`，避免无效重绘。
- 交互组件（按钮、开关、滑块、底部导航栏指示器等）使用物理弹簧（`SpringSimulation` / `AnimationController.animateWith`）驱动阻尼与弹性反馈。
- 所有需要手动释放的资源（`AnimationController`、`FragmentShader`、`ui.Image` 等）必须在 `dispose()` 中及时释放。

## 5. 开发与验证流程

- 每次实质性改动后必须运行 `flutter analyze`，确保零 error 与零 warning。
- 为着色器参数封装、几何/SDF 计算与核心组件编写单元测试和 Widget 测试，运行 `flutter test` 确保全部通过。
- 涉及视觉效果变更时，在 Android 真机或模拟器（确认 Impeller 开启）上核验折射边缘、色散、高光角度与滚动帧率。
