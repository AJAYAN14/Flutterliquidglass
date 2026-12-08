# Implementation Notes

## 关键架构决策与平台差异

1. **目标平台与 Impeller `ImageFilter.shader` 约束**
   - 本项目仅支持 **Android** 平台（Impeller Vulkan / OpenGL ES 后端），已移除 `ios/` 目录及 iOS 专属依赖。
   - `ImageFilter.shader` 要求片元着色器前两个 float 槽位（`[0..1]`）声明为 `uniform vec2 uSize`，由引擎自动填充输入纹理物理像素尺寸；第一个 `sampler2D` 自动绑定背景纹理。
   - 玻璃组件自身物理尺寸 `uRectSize` 从槽位 `[2..3]` 开始传递，并在采样函数 `sampleBackdrop` 中通过 `#ifdef IMPELLER_TARGET_OPENGLES` 翻转 `uv.y`，同时兼容 Android Vulkan 与 OpenGL ES。

2. **无头测试 / Skia 降级策略**
   - `LensShader.createImageFilter` 在调用 `ui.ImageFilter.shader` 前检查 `ui.ImageFilter.isShaderFilterSupported`，不支持时返回 `null`，自动保留高斯模糊、色彩滤镜、半透明表面与梯度降级高光，确保 `flutter test` 与非 Impeller 环境不崩溃。

3. **RenderProxyBox 7 层精确渲染与全局坐标同步**
   - `LiquidGlass` 通过 `_RenderLiquidGlass` 在 `paint` 阶段直接获取布局后精确 `size`，避免在无界约束容器中使用 `LayoutBuilder` 导致尺寸为无穷大的问题，并在 `dispose` 时释放 `ClipRRectLayer`、`BackdropFilterLayer` 与监听器。
   - `_LiquidGlassState` 订阅所属 `ModalRoute` 的 `animation`/`secondaryAnimation` 及祖先 `ScrollableState.position`：在页面转场动画期间、动画结束瞬间（含 `postFrameCallback` 终态校对）及滚动过程中按需同步 `_RenderLiquidGlass` 全局变换矩阵，防止外层 `RepaintBoundary`（如路由过渡或 `ListView`）阻隔重绘导致折射中心 `uOrigin` 停留在过渡旧坐标而偏移；页面与列表静止后零回调、零额外重绘。

4. **模糊半径换算与效果链分层**
   - `GlassBlur`、`GlassShadow`、`GlassInnerShadow` 与 `GlassHighlight` 统一将逻辑模糊半径按 `sigma = radius * 0.5` 传入 `ui.ImageFilter.blur` / `MaskFilter.blur`（注：Android HWUI 原生 `SkBlurMask::ConvertRadiusToSigma` 为 `radius * 0.57735 + 0.5px`，小半径下存在轻微视觉差异）。
   - `_RenderLiquidGlass` 将前置滤镜（`ColorControls -> customColorFilter -> Blur`）与透镜折射滤镜（`ImageFilter.shader`）拆分为两层独立 `BackdropFilterLayer`，避免 Impeller 在 `ImageFilter.compose(outer: shader, inner: blur)` 时因高斯模糊降采样/扩边改变 `uSize` 导致折射坐标系错位（Flutter Issue #170820）。
   - 透镜着色器通过 `uSize.x <= rectSize.x + 4.0 && uSize.y <= rectSize.y + 4.0` 稳健区分局部裁切纹理与全屏帧缓冲纹理。
   - `GlassOverlayPainter` 高光描边宽度按物理像素向上取整（`ceil(width * dpr) / dpr * 2`），内阴影仅通过 `saveLayer` 承载 `alpha` 避免双重衰减。

## 开关组件（LiquidToggle）审查记录与已知平台边界

1. **已修复的偏差**
   - `DampedDragAnimation` 由半隐式欧拉积分升级为 Flutter `SpringSimulation` 精确解析解，并改用 `VelocityTracker` 仅在拖拽更新路径追踪速度，外部状态联动 `animateToValue` 直接将速度归零。
   - 修复 `GlassOverlayPainter._paintInnerShadow` 中 `alpha` 被乘两次（导致 `0.15 * progress²`）的问题，以及 `_paintHighlight` 未将 `blurRadius` 换算为 `sigma` 的问题。
   - 移除 `LiquidToggle` 外层多余的 `10dp` 热区 padding，恢复严格 `64dp × 28dp` 几何尺寸；移除私自添加的 `3dp` 拖拽死区，保持零死区即时跟手；静止纯白态跳过不可见的离屏模糊以降低 GPU 开销。

   - 通过 `_LiquidToggleTrackPainter` 矢量挖空滑块覆盖区域并在滑块内部以滑块中心为原点按 `(lerp(2/3, 0.75, progress), lerp(0, 0.75, progress))` 缩放绘制轨道，在零截屏前提下还原滑块放大时轨道在透镜内收窄的光学效果。

2. **已知行为差异（Deviations）**
   - `onPointerCancel` 时保持回滚原值而不触发状态切换，避免滚动容器中断手势时误切换开关。

## 滑动条组件（LiquidSlider）审查记录与已知平台边界

1. **已修复的偏差**
   - 移除 `LiquidSlider` 外层多余的 `48dp` 固定热区高度，恢复与滑块一致的 `24dp` 几何高度。
   - 激活进度轨道补充独立胶囊圆角（`BorderRadius.circular(3.0)`）与像素取整宽度，按压透明透镜状态下可见圆润胶囊末端。
   - 全面改用 `AlignmentDirectional.centerStart` 与 `PositionedDirectional(start: ...)` 修复 RTL 布局下激活轨道与滑块位置未镜像的问题。
   - 分离滑块零死区拖拽（`press -> updateValue -> release`）与轨道点击跳转（`animateToValue`，无速度拉伸形变），并在 `DampedDragAnimation.release()` 中对齐等待一帧后再判定 `2.5%` 阈值回弹的时序。
   - 暴露 `visibilityThreshold` 参数并在 `SliderPage` 传入 `0.01`，同时补齐演示页下方卡片 `24dp + 32dp` 的水平内边距。
   - 静止纯白态（`pressProgress <= 0.001`）跳过不可见的离屏高斯模糊以降低 GPU 开销，并补充 `Semantics(slider: true)` 无障碍支持。

2. **已知不可完全等价的平台管线差异（Deviations）**
   - 滑动条按压过渡期间（`0 < pressProgress < 1`），`BackdropFilter` 直接采样下方 100% 合成帧缓冲，无法在不影响外部可见轨道的前提下对滑块内部轨道单独施加 `scaleX = lerp(2/3, 1, progress)`、`scaleY = lerp(0, 1, progress)` 缩放；而在静止态（`pressProgress == 0`，表面 100% 不透明白色）与完全按压态（`pressProgress == 1`，缩放比均为 `1.0`）下与参考表现完全一致。

## 玻璃游乐场（GlassPlaygroundPage）审查记录与已知平台边界

1. **已修复的偏差**
   - 透镜着色器（`rounded_rect_refraction.frag`、`rounded_rect_refraction_dispersion.frag`）新增 `uRotation`（槽位 `[15]`），由 `_RenderLiquidGlass` 从全局变换矩阵提取旋转角透传，先将片元偏移逆旋转至局部坐标系计算 SDF/法线/色散象限，再将法线正旋转回屏幕坐标系采样，修复旋转 256dp 玻璃方块时折射边缘错位的问题；同时启用 `uScreenSize` 精确区分旋转后的局部包围盒纹理与全屏帧缓冲纹理。
   - 补齐重置按钮 4 通道弹簧复位动画（`offsetX`、`offsetY`、`zoom`、`rotation`，`stiffness: 1500.0, dampingRatio: 1.0`），手势阶段即时 `jumpTo` 跟手并局部刷新顶部方块，避免每帧重建底部滑块面板。
   - 将顶部玻璃方块重构为 `Stack(alignment: Alignment.topCenter)` 下 `Positioned(top: topPadding + 48.0)` 直接包裹 `Transform -> GestureDetector`，修复拖拽移出初始 256dp 区域后无法再次命中手势的问题，并移除非标准的 `0.4..2.5` 缩放硬上限。
   - 修复色散滑块开启时将滑块值误作色散系数的问题，改为开启即保持标准色散强度 `1.0`。
   - 对齐底部面板内滑块组间距（`16.0dp`）、标签与滑块间距（`8.0dp`）以及模糊半径滑块收敛阈值（`0.01`，其余滑块 `0.001`）。
   - 修复嵌套在玻璃控制面板内的滑动条滑块按压时出现彩色条纹失真的问题：在 `LiquidGlass` 中将前置滤镜层与透镜折射层改为同级推入并立即出栈，随后在根帧缓冲上绘制表面与 `child`；同时将折射着色器的局部纹理判定收紧至组件自身旋转包围盒尺寸，并对色散象限系数做 `[-1.0, 1.0]` 钳制。

2. **已知平台/依赖差异（Deviations）**
   - `BackdropDemoScaffold` 未集成原生相册选图插件（`pubspec.yaml` 仅依赖 Flutter SDK），因此底部中央未放置系统选图按钮，壁纸固定使用 `assets/images/wallpaper_light.webp`。

## 对话框（DialogPage）审查记录与已知平台边界

1. **已修复的偏差**
   - 补全正文示例段落完整内容，并将 `overflow` 由 `TextOverflow.ellipsis` 修正为 `TextOverflow.clip`（保持 `maxLines: 5`）。
   - 暗色模式下新增 `_BlendModeLayer` 离屏合成层，为正文施加 `BlendMode.plus` 加色混合效果；浅色模式保持零额外离屏开销。
   - 将底部「取消」「确定」操作按钮由裸 `GestureDetector + Container` 升级为 `Material(shape: StadiumBorder(), clipBehavior: Clip.antiAlias) + InkWell`，补齐胶囊裁切水波纹（`pressed/focus: 0.1`、`hover: 0.08`）与水平 `16dp` 内边距，并将点击回调恢复为空操作避免演示页被意外关闭。

2. **已知平台/图形库差异（Deviations）**
   - 液态玻璃容器外形使用标准圆角矩形（`RRect`，`BorderRadius.circular(48.0)`），而非独立连续曲率（G2 squircle）形状库；片元着色器 `sdRoundedRect` 在两侧均为标准圆角矩形 SDF。
   - `LiquidGlass` 按项目统一 7 层绘制顺序在子组件下方绘制 `0.5dp` 边缘高光；因对话框内部四周具备 `24dp+` 内边距，视觉上与高光无重叠差异。
   - `GlassBlur` / `GlassShadow` / `GlassHighlight` 继续遵循项目统一的 `sigma = radius * 0.5` 换算约定。

## 放大镜（MagnifierPage）审查记录与已知平台边界

1. **已修复的偏差**
   - 在 `glass_effects.dart` 新增 `GlassBackdropTransform`（`scale` + `focalPointOffset`），在 `_RenderLiquidGlass` 的前置 `BackdropFilterLayer` 中通过 `ui.ImageFilter.matrix` 实现 `1.5x` 放大与焦点采样偏移，随后再进入独立透镜色散着色器层（`refractionHeight: 8.0`、`refractionAmount: 24.0`、`depthEffect: true`、`chromaticAberration: true`）。
   - 当 `LiquidGlass` 启用 `backdropTransform` 时，将负裁切（容器外部）外阴影延后至 `ClipRRectLayer` 之后绘制，避免放大镜采样偏移区域时将自身外阴影一并放大进视口。
   - 将 `MagnifierPage` 重构为基于 `SelectableText + TextMagnifierConfiguration` 的长按文本选择触发模式：进入页面时不预先显示放大镜，仅在长按选择文本或拖动选区/光标时通过根 `Overlay` 弹出 `128dp × 96dp` 液态玻璃放大镜（支持边界钳制与跨行 `70ms` 平滑移动），松手后自动隐藏。
   - 补全 `LoremIpsum` 示例文本最后一句，并将 `GlassShadow` / `GlassInnerShadow` 默认 `offset` 升级为随 `radius` 自动联动（`radius / 6` 与 `radius`）。
   - 在 `CatalogHomePage._open` 的 `MaterialPageRoute` 中配置 `allowSnapshotting: false`，避免 Android `ZoomPageTransitionsBuilder` 在入场过渡期间冻结页面快照导致液态玻璃组件坐标不同步。

2. **已知平台/交互差异（Deviations）**
   - 放大镜采用系统原生长按文本选择触发交互（平时隐藏，长按/拖拽文本选区时于根 `Overlay` 弹出），文本卡片与放大镜胶囊外形使用标准圆角矩形（`RRect`）。

## 待真机核验项

- 在 Android 真机或模拟器（确认 Impeller 开启）上运行 `flutter run`，核验：
  - `MagnifierPage` 拖动光标时放大镜实时 1.5 倍放大光标及周边文字、边缘色散折射无自身外阴影干扰、全屏任意位置拖拽无裁切；
  - `DialogPage` 浅色/深色模式下模糊、调色、边缘透镜折射、`Plain` 边缘高光、深色模式正文 `BlendMode.plus` 叠加与按钮胶囊水波纹；
  - `SliderPage` 中滑块按压放大、色散折射边缘、激活轨道胶囊末端折射、拖拽速度拉伸、轨道点击平滑飞跃与双滑动条联动；
  - `TogglePage` 中按压放大、色散边缘、内阴影线性显现、拖拽形变与双开关联动动画；
  - `GlassPlaygroundPage` 中 7 通道色散边缘、折射方向与纵深感效果；
  - `ScrollGlassPage` 中高频滚动背景下的帧率稳定性与放大镜边缘无撕裂。
