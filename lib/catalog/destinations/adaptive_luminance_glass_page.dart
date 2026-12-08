import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../flutter_liquid_glass.dart';

/// 自适应亮度玻璃在指定归一化亮度下的滤镜参数结果。
@immutable
final class AdaptiveGlassStyleParams {
  /// 创建自适应玻璃样式参数快照。
  const AdaptiveGlassStyleParams({
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.blurRadius,
    required this.refractionHeight,
    required this.refractionAmount,
  });

  /// 色彩亮度偏移量（`-0.2..0.5`）。
  final double brightness;

  /// 色彩对比度系数（`0.0..1.0`）。
  final double contrast;

  /// 色彩饱和度系数（固定 `1.5`）。
  final double saturation;

  /// 高斯模糊半径（逻辑像素 `dp`，`2.0..16.0`）。
  final double blurRadius;

  /// 边缘折射高度（逻辑像素 `dp`，固定 `24.0`）。
  final double refractionHeight;

  /// 边缘折射强度（逻辑像素 `dp`，固定 `80.0`）。
  final double refractionAmount;
}

/// 自适应亮度玻璃的数学映射与像素采样计算工具。
abstract final class AdaptiveLuminanceMath {
  /// 背景采样缩略图边长（5×5 共 25 个采样点）。
  static const int sampleGridSize = 5;

  /// 自适应玻璃方形容器边长（逻辑像素 `dp`）。
  static const double boxSizeDp = 160.0;

  /// 容器圆角半径（逻辑像素 `dp`）。
  static const double cornerRadiusDp = 24.0;

  /// 边缘折射作用宽度（逻辑像素 `dp`）。
  static const double refractionHeightDp = 24.0;

  /// 边缘折射偏移强度（逻辑像素 `dp`，等于容器短边的一半）。
  static const double refractionAmountDp = boxSizeDp * 0.5;

  /// 亮度与文本颜色自适应过渡时长（1000 毫秒）。
  static const Duration animationDuration = Duration(milliseconds: 1000);

  /// 亮度与文本颜色动画缓动曲线（`Cubic(0.4, 0.0, 0.2, 1.0)`）。
  static const Curve animationCurve = Curves.fastOutSlowIn;

  /// 将归一化亮度（`0.0..1.0`）映射为保号二次调节因子（`-1.0..1.0`）。
  ///
  /// 公式：`x = luminance * 2 - 1`，返回 `sign(x) * x * x`。
  static double mapSignedCurve(double luminance) {
    final clamped = luminance.clamp(0.0, 1.0);
    final x = clamped * 2.0 - 1.0;
    if (x == 0.0) {
      return 0.0;
    }
    return x.sign * x * x;
  }

  /// 根据当前归一化亮度（`0.0..1.0`）计算玻璃色彩调节、模糊与折射参数。
  static AdaptiveGlassStyleParams resolveGlassParams(double luminance) {
    final l = mapSignedCurve(luminance);
    final brightness = l > 0.0
        ? ui.lerpDouble(0.1, 0.5, l)!
        : ui.lerpDouble(0.1, -0.2, -l)!;
    final contrast = l > 0.0 ? ui.lerpDouble(1.0, 0.0, l)! : 1.0;
    final blurRadius = l > 0.0
        ? ui.lerpDouble(8.0, 16.0, l)!
        : ui.lerpDouble(8.0, 2.0, -l)!;

    return AdaptiveGlassStyleParams(
      brightness: brightness,
      contrast: contrast,
      saturation: 1.5,
      blurRadius: blurRadius,
      refractionHeight: refractionHeightDp,
      refractionAmount: refractionAmountDp,
    );
  }

  /// 根据 RGBA 字节缓冲区按 ITU-R BT.709 权重计算平均归一化亮度（`0.0..1.0`）。
  static double computeAverageLuminanceFromRgba(Uint8List rgbaBytes) {
    final pixelCount = rgbaBytes.length ~/ 4;
    if (pixelCount <= 0) {
      return 0.5;
    }

    var sum = 0.0;
    for (var i = 0; i < pixelCount; i++) {
      final offset = i * 4;
      final r = rgbaBytes[offset] / 255.0;
      final g = rgbaBytes[offset + 1] / 255.0;
      final b = rgbaBytes[offset + 2] / 255.0;
      sum += 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }
    return (sum / pixelCount).clamp(0.0, 1.0);
  }

  /// 根据平均亮度选择高对比度前景文字目标颜色。
  static Color targetContentColor(double averageLuminance) {
    return averageLuminance > 0.5 ? Colors.black : Colors.white;
  }

  /// 将亮度值格式化为两位小数显示文本。
  static String formatLuminanceLabel(double luminance) {
    final rounded = (luminance * 100.0).round() / 100.0;
    return '亮度:\n$rounded';
  }
}

/// 自适应亮度玻璃演示页。
///
/// 底层为包含多种亮度梯度与明暗对比卡片的可滚动列表，屏幕正中央固定悬停
/// `160dp × 160dp` 液态玻璃容器；列表滚动时实时采样玻璃正下方列表区域
/// 的 `5×5` 像素平均亮度，并以 `1000ms` 缓动动画平滑调整玻璃光学参数与文本颜色。
class AdaptiveLuminanceGlassPage extends StatefulWidget {
  /// 创建自适应亮度玻璃演示页。
  const AdaptiveLuminanceGlassPage({super.key});

  @override
  State<AdaptiveLuminanceGlassPage> createState() =>
      _AdaptiveLuminanceGlassPageState();
}

class _AdaptiveLuminanceGlassPageState extends State<AdaptiveLuminanceGlassPage>
    with TickerProviderStateMixin {
  final GlobalKey _backdropBoundaryKey = GlobalKey();
  final GlobalKey _glassKey = GlobalKey();
  late final ScrollController _scrollController;

  late final AnimationController _luminanceController;
  late final CurvedAnimation _luminanceCurved;
  late final AnimationController _colorController;
  late final CurvedAnimation _colorCurved;
  late final Listenable _adaptiveListenable;

  bool? _isLightTheme;
  double _luminanceStart = 1.0;
  double _luminanceTarget = 1.0;
  Color _colorStart = Colors.black;
  Color _colorTarget = Colors.black;

  bool _isSamplingInFlight = false;
  bool _isAnimatingLuminance = false;
  bool _hasPendingSample = false;
  bool _sampleScheduled = false;
  int _samplingGeneration = 0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_handleScrollChanged);

    _luminanceController = AnimationController(
      vsync: this,
      duration: AdaptiveLuminanceMath.animationDuration,
      value: 1.0,
    );
    _luminanceCurved = CurvedAnimation(
      parent: _luminanceController,
      curve: AdaptiveLuminanceMath.animationCurve,
    );

    _colorController = AnimationController(
      vsync: this,
      duration: AdaptiveLuminanceMath.animationDuration,
      value: 1.0,
    );
    _colorCurved = CurvedAnimation(
      parent: _colorController,
      curve: AdaptiveLuminanceMath.animationCurve,
    );

    _adaptiveListenable = Listenable.merge(<Listenable>[
      _luminanceCurved,
      _colorCurved,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    if (_isLightTheme == isLightTheme) {
      return;
    }

    _isLightTheme = isLightTheme;
    _samplingGeneration++;
    _isAnimatingLuminance = false;
    _hasPendingSample = false;

    final initialLuminance = isLightTheme ? 1.0 : 0.0;
    final initialColor = isLightTheme ? Colors.black : Colors.white;
    _luminanceStart = initialLuminance;
    _luminanceTarget = initialLuminance;
    _luminanceController.value = 1.0;

    _colorStart = initialColor;
    _colorTarget = initialColor;
    _colorController.value = 1.0;

    _schedulePostFrameSample();
  }

  @override
  void dispose() {
    _samplingGeneration++;
    _scrollController.removeListener(_handleScrollChanged);
    _scrollController.dispose();
    _luminanceCurved.dispose();
    _luminanceController.dispose();
    _colorCurved.dispose();
    _colorController.dispose();
    super.dispose();
  }

  double get _currentLuminance =>
      ui.lerpDouble(_luminanceStart, _luminanceTarget, _luminanceCurved.value)!;

  Color get _currentContentColor =>
      Color.lerp(_colorStart, _colorTarget, _colorCurved.value)!;

  void _handleScrollChanged() {
    _schedulePostFrameSample();
  }

  void _schedulePostFrameSample() {
    if (_sampleScheduled) {
      return;
    }
    _sampleScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _sampleScheduled = false;
      if (!mounted) {
        return;
      }
      _requestSample();
    });
  }

  void _requestSample() {
    if (_isSamplingInFlight || _isAnimatingLuminance) {
      _hasPendingSample = true;
      return;
    }
    _hasPendingSample = false;
    _runSampleCycle(_samplingGeneration);
  }

  Future<void> _runSampleCycle(int generation) async {
    if (!mounted || generation != _samplingGeneration) {
      return;
    }

    _isSamplingInFlight = true;
    double? averageLuminance;
    try {
      averageLuminance = await _sampleListBackdropLuminance(generation);
    } finally {
      _isSamplingInFlight = false;
    }

    if (!mounted ||
        generation != _samplingGeneration ||
        averageLuminance == null) {
      return;
    }

    final targetColor = AdaptiveLuminanceMath.targetContentColor(
      averageLuminance,
    );
    if (targetColor != _colorTarget) {
      _colorStart = _currentContentColor;
      _colorTarget = targetColor;
      _colorController.forward(from: 0.0);
    }

    final currentLuminance = _currentLuminance;
    if ((averageLuminance - _luminanceTarget).abs() > 1e-4 ||
        (averageLuminance - currentLuminance).abs() > 1e-4) {
      _luminanceStart = currentLuminance;
      _luminanceTarget = averageLuminance;
      _isAnimatingLuminance = true;
      try {
        await _luminanceController.forward(from: 0.0).orCancel;
      } on TickerCanceled {
        return;
      } finally {
        _isAnimatingLuminance = false;
      }

      if (!mounted || generation != _samplingGeneration) {
        return;
      }
      _requestSample();
      return;
    }

    if (_hasPendingSample) {
      _hasPendingSample = false;
      _requestSample();
    }
  }

  Future<double?> _sampleListBackdropLuminance(int generation) async {
    final backdropObject = _backdropBoundaryKey.currentContext
        ?.findRenderObject();
    final glassObject = _glassKey.currentContext?.findRenderObject();
    if (backdropObject is! _RenderRegionSampleBoundary ||
        glassObject is! RenderBox ||
        !backdropObject.attached ||
        !glassObject.attached ||
        !backdropObject.hasSize ||
        !glassObject.hasSize ||
        backdropObject.size.isEmpty ||
        glassObject.size.isEmpty) {
      return null;
    }

    if (backdropObject.debugNeedsPaint) {
      _schedulePostFrameSample();
      return null;
    }

    final topLeft = glassObject.localToGlobal(
      Offset.zero,
      ancestor: backdropObject,
    );
    final glassRect = (topLeft & glassObject.size).intersect(
      Offset.zero & backdropObject.size,
    );
    if (glassRect.isEmpty) {
      return null;
    }

    // 仅对玻璃下方区域按 5 / size.width 缩放比光栅化，避免全屏截屏开销
    final samplePixelRatio =
        AdaptiveLuminanceMath.sampleGridSize / glassObject.size.width;
    final thumbnail = await backdropObject.toRegionImage(
      glassRect,
      pixelRatio: samplePixelRatio,
    );
    if (thumbnail == null) {
      return null;
    }

    ByteData? byteData;
    try {
      if (!mounted || generation != _samplingGeneration) {
        return null;
      }
      byteData = await thumbnail.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
    } finally {
      thumbnail.dispose();
    }

    if (!mounted || generation != _samplingGeneration || byteData == null) {
      return null;
    }
    return AdaptiveLuminanceMath.computeAverageLuminanceFromRgba(
      byteData.buffer.asUint8List(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final verticalEdgePadding = ((screenHeight - AdaptiveLuminanceMath.boxSizeDp) * 0.5)
        .clamp(48.0, 260.0);
    final pageBackground = isLightTheme
        ? const Color(0xFFF5F5F7)
        : const Color(0xFF121212);

    return Scaffold(
      backgroundColor: pageBackground,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          _RegionSampleBoundary(
            key: _backdropBoundaryKey,
            child: ColoredBox(
              color: pageBackground,
              child: ListView.separated(
                key: const Key('adaptive_luminance_list'),
                controller: _scrollController,
                padding: EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: verticalEdgePadding,
                ),
                itemCount: _luminanceShowcaseItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16.0),
                itemBuilder: (BuildContext context, int index) {
                  return _ShowcaseCard(spec: _luminanceShowcaseItems[index]);
                },
              ),
            ),
          ),
          // 固定居中的自适应玻璃不拦截触摸事件，保证全屏上下滚动列表顺滑无阻
          IgnorePointer(
            child: Center(
              child: AnimatedBuilder(
                animation: _adaptiveListenable,
                builder: (BuildContext context, Widget? _) {
                  final luminance = _currentLuminance;
                  final contentColor = _currentContentColor;
                  final styleParams = AdaptiveLuminanceMath.resolveGlassParams(
                    luminance,
                  );

                  return LiquidGlass(
                    key: _glassKey,
                    borderRadius: BorderRadius.circular(
                      AdaptiveLuminanceMath.cornerRadiusDp,
                    ),
                    effects: GlassEffects(
                      colorControls: GlassColorControls(
                        brightness: styleParams.brightness,
                        contrast: styleParams.contrast,
                        saturation: styleParams.saturation,
                      ),
                      blur: GlassBlur(radius: styleParams.blurRadius),
                      lens: GlassLens(
                        refractionHeight: styleParams.refractionHeight,
                        refractionAmount: styleParams.refractionAmount,
                        enableDepthEffect: true,
                      ),
                    ),
                    highlight: GlassHighlight.plain,
                    shadow: GlassShadow.standard,
                    child: SizedBox.square(
                      dimension: AdaptiveLuminanceMath.boxSizeDp,
                      child: Center(
                        child: Text(
                          AdaptiveLuminanceMath.formatLuminanceLabel(luminance),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: contentColor,
                            fontSize: 16.0,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RegionSampleBoundary extends SingleChildRenderObjectWidget {
  const _RegionSampleBoundary({
    super.key,
    required super.child,
  });

  @override
  _RenderRegionSampleBoundary createRenderObject(BuildContext context) {
    return _RenderRegionSampleBoundary();
  }
}

class _RenderRegionSampleBoundary extends RenderRepaintBoundary {
  Future<ui.Image?> toRegionImage(
    Rect bounds, {
    double pixelRatio = 1.0,
  }) async {
    if (debugNeedsPaint || layer is! OffsetLayer) {
      return null;
    }
    final offsetLayer = layer! as OffsetLayer;
    return offsetLayer.toImage(bounds, pixelRatio: pixelRatio);
  }
}

@immutable
final class _ShowcaseItemSpec {
  const _ShowcaseItemSpec({
    required this.title,
    required this.subtitle,
    required this.backgroundColor,
    required this.foregroundColor,
    this.gradientColors,
    this.isStripedPattern = false,
  });

  final String title;
  final String subtitle;
  final Color backgroundColor;
  final Color foregroundColor;
  final List<Color>? gradientColors;
  final bool isStripedPattern;
}

const List<_ShowcaseItemSpec> _luminanceShowcaseItems = <_ShowcaseItemSpec>[
  _ShowcaseItemSpec(
    title: '纯白高亮区块 (#FFFFFF)',
    subtitle: '极亮背景区域，触发高模糊半径与黑色高对比文字',
    backgroundColor: Color(0xFFFFFFFF),
    foregroundColor: Color(0xFF111111),
  ),
  _ShowcaseItemSpec(
    title: '浅灰面板 (#E5E5EA)',
    subtitle: '偏亮灰阶表面，亮度高于 0.5 保持深色前景文字',
    backgroundColor: Color(0xFFE5E5EA),
    foregroundColor: Color(0xFF1C1C1E),
  ),
  _ShowcaseItemSpec(
    title: '明黄高光色块 (#FFD60A)',
    subtitle: '高亮度高饱和黄色区域，检验色彩增强与模糊扩散',
    backgroundColor: Color(0xFFFFD60A),
    foregroundColor: Color(0xFF1C1C1E),
  ),
  _ShowcaseItemSpec(
    title: '青蓝高彩区块 (#32ADE6)',
    subtitle: '亮色高饱和背景，观察 1.5 倍饱和度增强下的通透折射',
    backgroundColor: Color(0xFF32ADE6),
    foregroundColor: Color(0xFF0A0A0C),
  ),
  _ShowcaseItemSpec(
    title: '中性灰临界区 (#808080)',
    subtitle: '接近 0.50 亮度阈值，可观察模糊与文字颜色临界切换',
    backgroundColor: Color(0xFF808080),
    foregroundColor: Color(0xFFFFFFFF),
  ),
  _ShowcaseItemSpec(
    title: '系统蓝区块 (#007AFF)',
    subtitle: '中暗亮度高饱和蓝色背景，前景自动切换为白色文字',
    backgroundColor: Color(0xFF007AFF),
    foregroundColor: Color(0xFFFFFFFF),
  ),
  _ShowcaseItemSpec(
    title: '活力橙色区块 (#FF8D28)',
    subtitle: '高饱和橙色梯度卡片，验证边缘凸透镜折射边缘表现',
    backgroundColor: Color(0xFFFF8D28),
    foregroundColor: Color(0xFF1A1A1A),
  ),
  _ShowcaseItemSpec(
    title: '深红玫瑰区块 (#FF2D55)',
    subtitle: '偏暗高饱和红色区域，展现暗态通透低模糊与白色文本',
    backgroundColor: Color(0xFFFF2D55),
    foregroundColor: Color(0xFFFFFFFF),
  ),
  _ShowcaseItemSpec(
    title: '靛紫深色区块 (#5856D6)',
    subtitle: '低亮度高饱和紫色背景，对比度保持 1.0 呈现通透质感',
    backgroundColor: Color(0xFF5856D6),
    foregroundColor: Color(0xFFFFFFFF),
  ),
  _ShowcaseItemSpec(
    title: '深炭灰卡片 (#2C2C2E)',
    subtitle: '暗色界面区块，高斯模糊半径降至接近 2dp，通透锐利',
    backgroundColor: Color(0xFF2C2C2E),
    foregroundColor: Color(0xFFF2F2F7),
  ),
  _ShowcaseItemSpec(
    title: '纯黑深邃区块 (#000000)',
    subtitle: '极暗背景区域，亮度趋近 0.00，文字保持纯白清晰可读',
    backgroundColor: Color(0xFF000000),
    foregroundColor: Color(0xFFFFFFFF),
  ),
  _ShowcaseItemSpec(
    title: '黑白条纹高对比纹理',
    subtitle: '高频明暗条纹，直观呈现边缘凸透镜折射弯曲与均值采样',
    backgroundColor: Color(0xFF1C1C1E),
    foregroundColor: Color(0xFFFFFFFF),
    isStripedPattern: true,
  ),
  _ShowcaseItemSpec(
    title: '明暗连续渐变带',
    subtitle: '由纯白渐变至纯黑，慢速滑动可观察亮度数字连续平滑变化',
    backgroundColor: Color(0xFF808080),
    foregroundColor: Color(0xFFFFFFFF),
    gradientColors: <Color>[
      Color(0xFFFFFFFF),
      Color(0xFF0088FF),
      Color(0xFF000000),
    ],
  ),
];

class _ShowcaseCard extends StatelessWidget {
  const _ShowcaseCard({required this.spec});

  final _ShowcaseItemSpec spec;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(24.0);

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: 196.0,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (spec.gradientColors != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: spec.gradientColors!,
                  ),
                ),
              )
            else
              ColoredBox(color: spec.backgroundColor),
            if (spec.isStripedPattern)
              const CustomPaint(painter: _StripedContrastPainter()),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    spec.title,
                    style: TextStyle(
                      color: spec.foregroundColor,
                      fontSize: 18.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          spec.subtitle,
                          style: TextStyle(
                            color: spec.foregroundColor.withValues(alpha: 0.82),
                            fontSize: 14.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StripedContrastPainter extends CustomPainter {
  const _StripedContrastPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const stripeHeight = 16.0;
    final lightPaint = Paint()..color = const Color(0xFFEAEAEF);
    final darkPaint = Paint()..color = const Color(0xFF141416);

    var index = 0;
    for (var y = 0.0; y < size.height; y += stripeHeight) {
      canvas.drawRect(
        Rect.fromLTWH(0.0, y, size.width, stripeHeight),
        index.isEven ? lightPaint : darkPaint,
      );
      index++;
    }
  }

  @override
  bool shouldRepaint(covariant _StripedContrastPainter oldDelegate) => false;
}
