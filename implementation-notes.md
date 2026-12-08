# Implementation Notes

## 关键架构决策与平台差异

1. **Impeller `ImageFilter.shader` Uniform 槽位与 OpenGL ES Y 轴翻转**
   - `ImageFilter.shader` 要求片元着色器前两个 float 槽位（`[0..1]`）声明为 `uniform vec2 uSize`，由引擎自动填充输入纹理物理像素尺寸；第一个 `sampler2D` 自动绑定背景纹理。
   - 玻璃组件自身物理尺寸 `uRectSize` 从槽位 `[2..3]` 开始传递，并在采样函数 `sampleBackdrop` 中通过 `#ifdef IMPELLER_TARGET_OPENGLES` 翻转 `uv.y`，兼容 iOS Metal、Android Vulkan 与 Android OpenGL ES。

2. **无头测试 / Skia 降级策略**
   - `LensShader.createImageFilter` 在调用 `ui.ImageFilter.shader` 前检查 `ui.ImageFilter.isShaderFilterSupported`，不支持时返回 `null`，自动保留高斯模糊、色彩滤镜、半透明表面与梯度降级高光，确保 `flutter test` 与非 Impeller 环境不崩溃。

3. **RenderProxyBox 7 层精确渲染**
   - `LiquidGlass` 通过 `_RenderLiquidGlass` 在 `paint` 阶段直接获取布局后精确 `size`，避免在无界约束容器中使用 `LayoutBuilder` 导致尺寸为无穷大的问题，并在 `dispose` 时释放 `ClipRRectLayer` 与 `BackdropFilterLayer`。

4. **模糊半径换算与效果链分层**
   - `GlassBlur` 将逻辑模糊半径按标准高斯换算系数 `sigma = radius * 0.5` 传入 `ui.ImageFilter.blur`（注：Android HWUI 原生 `convertRadiusToSigma` 约为 `radius * 0.57735 + 0.5 / dpr`，在 `2dp` 下差异约 `0.3dp`）。
   - `_RenderLiquidGlass` 将前置滤镜（`ColorControls -> customColorFilter -> Blur`）与透镜折射滤镜（`ImageFilter.shader`）拆分为两层独立 `BackdropFilterLayer`，避免 Impeller 在 `ImageFilter.compose(outer: shader, inner: blur)` 时因高斯模糊降采样/扩边改变 `uSize` 导致折射坐标系错位（Flutter Issue #170820）。
   - 透镜着色器通过 `uSize.x <= rectSize.x + 4.0 && uSize.y <= rectSize.y + 4.0` 稳健区分局部裁切纹理与全屏帧缓冲纹理，不再因状态栏/导航栏尺寸差或 DPR 舍入误差误判折射中心。
   - `GlassOverlayPainter` 高光描边宽度按物理像素向上取整（`ceil(width * dpr) / dpr * 2`），保证高分屏下描边清晰度与边缘一致性。

## 待真机核验项

- 在 iOS 真机（Metal）与 Android 真机（Vulkan / OpenGL ES，确认 Impeller 开启）上运行 `flutter run`，核验：
  - `GlassPlaygroundPage` 中 7 通道色散边缘、折射方向与纵深感效果；
  - `ScrollGlassPage` 中高频滚动背景下的帧率稳定性与放大镜边缘无撕裂。
