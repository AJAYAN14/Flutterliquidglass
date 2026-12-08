import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 玻璃游乐场实时参数调节演示页。
class GlassPlaygroundPage extends StatefulWidget {
  /// 创建玻璃游乐场页面。
  const GlassPlaygroundPage({super.key});

  @override
  State<GlassPlaygroundPage> createState() => _GlassPlaygroundPageState();
}

class _GlassPlaygroundPageState extends State<GlassPlaygroundPage>
    with TickerProviderStateMixin {
  static const double _boxSize = 256.0;

  late final DampedSpringController _offsetXSpring;
  late final DampedSpringController _offsetYSpring;
  late final DampedSpringController _zoomSpring;
  late final DampedSpringController _rotationSpring;
  late final Listenable _transformListenable;

  Offset _startFocalPoint = Offset.zero;
  Offset _startOffset = Offset.zero;
  double _startZoom = 1.0;
  double _startRotation = 0.0;

  bool _isSheetExpanded = true;
  double _cornerRadiusFrac = 0.5;
  double _blurRadiusDp = 0.0;
  double _refractionHeightFrac = 0.2;
  double _refractionAmountFrac = 0.2;
  double _chromaticAberration = 0.0;

  @override
  void initState() {
    super.initState();
    final resetSpring = SpringDescription.withDampingRatio(
      mass: 1.0,
      stiffness: 1500.0,
      ratio: 1.0,
    );
    _offsetXSpring = DampedSpringController(
      vsync: this,
      initialValue: 0.0,
      spring: resetSpring,
    );
    _offsetYSpring = DampedSpringController(
      vsync: this,
      initialValue: 0.0,
      spring: resetSpring,
    );
    _zoomSpring = DampedSpringController(
      vsync: this,
      initialValue: 1.0,
      spring: resetSpring,
    );
    _rotationSpring = DampedSpringController(
      vsync: this,
      initialValue: 0.0,
      spring: resetSpring,
    );
    _transformListenable = Listenable.merge(<Listenable>[
      _offsetXSpring.animation,
      _offsetYSpring.animation,
      _zoomSpring.animation,
      _rotationSpring.animation,
    ]);
  }

  @override
  void dispose() {
    _offsetXSpring.dispose();
    _offsetYSpring.dispose();
    _zoomSpring.dispose();
    _rotationSpring.dispose();
    super.dispose();
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _startFocalPoint = details.focalPoint;
    _startOffset = Offset(_offsetXSpring.value, _offsetYSpring.value);
    _startZoom = _zoomSpring.value;
    _startRotation = _rotationSpring.value;

    // 手势接管时立即中断进行中的复位弹簧动画
    _offsetXSpring.jumpTo(_startOffset.dx);
    _offsetYSpring.jumpTo(_startOffset.dy);
    _zoomSpring.jumpTo(_startZoom);
    _rotationSpring.jumpTo(_startRotation);
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    final targetZoom = math.max(0.1, _startZoom * details.scale);
    final targetRotation = _startRotation + details.rotation;
    final targetOffset = _startOffset + (details.focalPoint - _startFocalPoint);

    _offsetXSpring.jumpTo(targetOffset.dx);
    _offsetYSpring.jumpTo(targetOffset.dy);
    _zoomSpring.jumpTo(targetZoom);
    _rotationSpring.jumpTo(targetRotation);
  }

  void _resetAll() {
    _offsetXSpring.animateTo(0.0);
    _offsetYSpring.animateTo(0.0);
    _zoomSpring.animateTo(1.0);
    _rotationSpring.animateTo(0.0);

    setState(() {
      _cornerRadiusFrac = 0.5;
      _blurRadiusDp = 0.0;
      _refractionHeightFrac = 0.2;
      _refractionAmountFrac = 0.2;
      _chromaticAberration = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return BackdropDemoScaffold(
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: <Widget>[
          // 顶部可拖动、缩放与旋转的 256dp 液态玻璃透镜方块
          Positioned(
            top: topPadding + 48.0,
            child: AnimatedBuilder(
              animation: _transformListenable,
              builder: (BuildContext context, Widget? child) {
                final zoom = _zoomSpring.value;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..translateByDouble(
                      _offsetXSpring.value,
                      _offsetYSpring.value,
                      0.0,
                      1.0,
                    )
                    ..scaleByDouble(zoom, zoom, 1.0, 1.0)
                    ..rotateZ(_rotationSpring.value),
                  child: child,
                );
              },
              child: GestureDetector(
                key: const Key('playground_lens_box'),
                behavior: HitTestBehavior.opaque,
                onScaleStart: _handleScaleStart,
                onScaleUpdate: _handleScaleUpdate,
                child: LiquidGlass(
                  borderRadius: BorderRadius.circular(
                    _boxSize * 0.5 * _cornerRadiusFrac,
                  ),
                  effects: GlassEffects(
                    blur: GlassBlur(radius: _blurRadiusDp),
                    colorControls: GlassColorControls.vibrancy,
                    lens: GlassLens(
                      refractionHeight: _refractionHeightFrac * _boxSize * 0.5,
                      refractionAmount: _refractionAmountFrac * _boxSize,
                      enableDepthEffect: true,
                      enableChromaticAberration: _chromaticAberration > 0.0,
                    ),
                  ),
                  highlight: GlassHighlight.plain,
                  shadow: GlassShadow.standard,
                  child: const SizedBox(
                    width: _boxSize,
                    height: _boxSize,
                  ),
                ),
              ),
            ),
          ),
          // 底部可展开参数滑块面板
          if (_isSheetExpanded)
            Positioned(
              left: 16.0,
              right: 16.0,
              bottom: bottomPadding + 88.0,
              child: LiquidGlass(
                key: const Key('playground_control_sheet'),
                borderRadius: BorderRadius.circular(32.0),
                effects: const GlassEffects(
                  blur: GlassBlur(radius: 4.0),
                  colorControls: GlassColorControls.vibrancy,
                  lens: GlassLens(
                    refractionHeight: 16.0,
                    refractionAmount: 32.0,
                  ),
                ),
                highlight: GlassHighlight.plain,
                surfaceColor: Colors.white.withValues(alpha: 0.5),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _PlaygroundSliderRow(
                        label: '圆角大小 (Corner radius)',
                        value: _cornerRadiusFrac,
                        min: 0.0,
                        max: 1.0,
                        visibilityThreshold: 0.001,
                        onChanged: (double v) =>
                            setState(() => _cornerRadiusFrac = v),
                      ),
                      const SizedBox(height: 16.0),
                      _PlaygroundSliderRow(
                        label: '模糊半径 (Blur radius)',
                        value: _blurRadiusDp,
                        min: 0.0,
                        max: 32.0,
                        visibilityThreshold: 0.01,
                        onChanged: (double v) =>
                            setState(() => _blurRadiusDp = v),
                      ),
                      const SizedBox(height: 16.0),
                      _PlaygroundSliderRow(
                        label: '折射高度 (Refraction height)',
                        value: _refractionHeightFrac,
                        min: 0.0,
                        max: 1.0,
                        visibilityThreshold: 0.001,
                        onChanged: (double v) =>
                            setState(() => _refractionHeightFrac = v),
                      ),
                      const SizedBox(height: 16.0),
                      _PlaygroundSliderRow(
                        label: '折射强度 (Refraction amount)',
                        value: _refractionAmountFrac,
                        min: 0.0,
                        max: 1.0,
                        visibilityThreshold: 0.001,
                        onChanged: (double v) =>
                            setState(() => _refractionAmountFrac = v),
                      ),
                      const SizedBox(height: 16.0),
                      _PlaygroundSliderRow(
                        label: '色差强度 (Chromatic aberration)',
                        value: _chromaticAberration,
                        min: 0.0,
                        max: 1.0,
                        visibilityThreshold: 0.001,
                        onChanged: (double v) =>
                            setState(() => _chromaticAberration = v),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // 左下角面板折叠切换按钮
          Positioned(
            left: 20.0,
            bottom: bottomPadding + 20.0,
            child: LiquidButton(
              key: const Key('playground_toggle_sheet_button'),
              onPressed: () =>
                  setState(() => _isSheetExpanded = !_isSheetExpanded),
              tintColor: const Color(0xFFFF8D28),
              child: Text(
                _isSheetExpanded ? '🔽' : '🔼',
                style: const TextStyle(color: Colors.white, fontSize: 15.0),
              ),
            ),
          ),
          // 右下角重置按钮
          Positioned(
            right: 20.0,
            bottom: bottomPadding + 20.0,
            child: LiquidButton(
              key: const Key('playground_reset_button'),
              onPressed: _resetAll,
              tintColor: const Color(0xFFFF8D28),
              child: const Text(
                '重置',
                style: TextStyle(color: Colors.white, fontSize: 15.0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaygroundSliderRow extends StatelessWidget {
  const _PlaygroundSliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.visibilityThreshold,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double visibilityThreshold;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(color: Colors.black, fontSize: 14.0),
        ),
        const SizedBox(height: 8.0),
        LiquidSlider(
          value: value,
          min: min,
          max: max,
          visibilityThreshold: visibilityThreshold,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
