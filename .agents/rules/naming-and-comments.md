---
trigger: always_on
description: Dart 与 GLSL 的命名规范及专业技术注释规范
---

# 命名与注释规范

## 1. 命名规范

### 1.1 Dart 命名
- **文件与目录**：统一使用 `snake_case`（如 `liquid_glass_backdrop.dart`、`lens_effect.dart`）。着色器封装文件以 `_shader.dart` 结尾，测试文件以 `_test.dart` 结尾。
- **类型（类、混入、枚举、扩展）**：使用 `UpperCamelCase`（如 `LiquidGlassContainer`、`HighlightStyle`、`LensShader`）。
- **方法、变量、参数、常量**：使用 `lowerCamelCase`（如 `refractionHeight`、`chromaticAberration`、`defaultFalloff`），禁止使用 `SCREAMING_CAPS`。
- **私有成员**：严格使用单下划线前缀 `_`（如 `_cachedProgram`）。
- **布尔值**：使用语义明确的肯定形式（如 `enableDepthEffect`、`isShaderSupported`），避免双重否定。

### 1.2 GLSL（`.frag`）命名
- **文件名**：使用 `snake_case.frag`（如 `rounded_rect_refraction.frag`、`default_highlight.frag`）。
- **Uniform 变量**：统一使用 `u` 前缀 + `lowerCamelCase`（如 `uSize`、`uCornerRadii`、`uRefractionHeight`、`uTexture`），与局部变量（如 `centeredCoord`、`grad`、`sd`）清晰区分。
- **函数名**：使用简洁准确的图形学语义名称（如 `radiusAt`、`sdRoundedRect`、`gradSdRoundedRect`、`circleMap`）。

## 2. 注释规范

### 2.1 严格禁止项
- **禁止口水话与来源描述**：严禁在任何代码注释中出现“参考 xxx”、“借鉴 xxx”、“移植自 xxx”、“对齐 xxx”、“按照某某实现”、“这里是 xxx”等无关叙述，也禁止出现任何第三方项目名或作者名。
- **禁止复述代码字面含义**：禁止写毫无信息量的废话注释（如 `// 设置颜色`、`// 返回结果`）。

### 2.2 公共 API 文档注释（`///`）
- 所有公开的类、Widget、枚举、核心配置字段与公共方法必须编写简洁、客观的 `///` Dartdoc。
- 必须明确说明职责、参数单位（逻辑像素 `dp` / 物理像素 `px` / 角度或弧度）以及有效取值范围与默认行为。

### 2.3 实现与算法注释（`//`）
- 仅在必要处使用 `//` 说明**原因（Why）**、关键数学公式、坐标系/像素换算逻辑、边界防御条件或 Uniform 槽位索引。
- 每个 `.frag` 文件顶部仅写简洁的功能说明与 Uniform 槽位表，不写无关背景描述。

### 2.4 语言风格
- 注释统一使用简洁、书面化的中文，专业图形学与 Flutter 术语（如 `SDF`、`UV`、`Impeller`、`Uniform`、`BackdropFilter`）保留英文原词。
