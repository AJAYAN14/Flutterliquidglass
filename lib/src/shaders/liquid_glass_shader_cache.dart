import 'dart:ui' as ui;

/// 液态玻璃片元着色器资产路径常量。
abstract final class LiquidGlassShaderAssets {
  /// 圆角矩形单采样折射着色器路径。
  static const String roundedRectRefraction =
      'shaders/rounded_rect_refraction.frag';

  /// 圆角矩形 7 通道色散折射着色器路径。
  static const String roundedRectRefractionDispersion =
      'shaders/rounded_rect_refraction_dispersion.frag';

  /// 方向性边缘高光着色器路径。
  static const String defaultHighlight = 'shaders/default_highlight.frag';

  /// 环境明暗双色边缘高光着色器路径。
  static const String ambientHighlight = 'shaders/ambient_highlight.frag';

  /// 交互式径向发光高光着色器路径。
  static const String interactiveHighlight =
      'shaders/interactive_highlight.frag';

  /// 全部需要预加载的着色器资产列表。
  static const List<String> all = <String>[
    roundedRectRefraction,
    roundedRectRefractionDispersion,
    defaultHighlight,
    ambientHighlight,
    interactiveHighlight,
  ];
}

/// 液态玻璃 `FragmentProgram` 全局缓存。
///
/// 负责预加载与复用已编译的着色器程序，避免在组件构建或每帧绘制时重复加载资产。
final class LiquidGlassShaderCache {
  LiquidGlassShaderCache._();

  static final Map<String, ui.FragmentProgram> _programs =
      <String, ui.FragmentProgram>{};
  static final Map<String, Future<ui.FragmentProgram?>> _pendingLoads =
      <String, Future<ui.FragmentProgram?>>{};

  /// 当前是否已完成全部内置着色器的预加载。
  static bool get isPreloaded =>
      LiquidGlassShaderAssets.all.every(_programs.containsKey);

  /// 同步获取已缓存的 [ui.FragmentProgram]，若尚未加载则返回 `null`。
  static ui.FragmentProgram? getProgramSync(String assetPath) {
    return _programs[assetPath];
  }

  /// 异步加载并缓存指定路径的 [ui.FragmentProgram]。
  ///
  /// 加载失败时返回 `null` 而不抛出异常，便于在无着色器支持的环境中降级。
  static Future<ui.FragmentProgram?> loadProgram(String assetPath) {
    final cached = _programs[assetPath];
    if (cached != null) {
      return Future<ui.FragmentProgram?>.value(cached);
    }

    return _pendingLoads.putIfAbsent(assetPath, () async {
      try {
        final program = await ui.FragmentProgram.fromAsset(assetPath);
        _programs[assetPath] = program;
        return program;
      } catch (_) {
        return null;
      } finally {
        _pendingLoads.remove(assetPath);
      }
    });
  }

  /// 并行预加载所有液态玻璃内置着色器。
  static Future<void> preloadAll() async {
    await Future.wait(LiquidGlassShaderAssets.all.map(loadProgram));
  }

  /// 清空缓存，仅用于测试或显式重置场景。
  static void clear() {
    _programs.clear();
    _pendingLoads.clear();
  }
}
