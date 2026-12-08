import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

const String _magnifierText =
    'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod '
    'tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim '
    'veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea '
    'commodo consequat. Duis aute irure dolor in reprehenderit in voluptate '
    'velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint '
    'occaecat cupidatat non proident, sunt in culpa qui officia deserunt '
    'mollit anim id est laborum.';

/// 液态玻璃长按文本选择放大镜演示页。
///
/// 平时仅展示可长按选择的文本卡片，当长按选词或拖动选区/光标时，
/// 通过根 `Overlay` 弹出液态玻璃放大镜。
class MagnifierPage extends StatefulWidget {
  /// 创建放大镜演示页。
  const MagnifierPage({super.key});

  @override
  State<MagnifierPage> createState() => _MagnifierPageState();
}

class _MagnifierPageState extends State<MagnifierPage> {
  late final TextMagnifierConfiguration _magnifierConfiguration;

  @override
  void initState() {
    super.initState();
    _magnifierConfiguration = TextMagnifierConfiguration(
      shouldDisplayHandlesInMagnifier: true,
      magnifierBuilder: (
        BuildContext context,
        MagnifierController controller,
        ValueNotifier<MagnifierInfo> magnifierInfo,
      ) {
        return _LiquidTextMagnifier(magnifierInfo: magnifierInfo);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final contentColor = isLightTheme ? Colors.black : Colors.white;
    final accentColor =
        isLightTheme ? const Color(0xFF0088FF) : const Color(0xFF0091FF);
    final backgroundColor =
        isLightTheme ? const Color(0xFFFFFFFF) : const Color(0xFF121212);

    return BackdropDemoScaffold(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32.0),
            child: ColoredBox(
              color: backgroundColor.withValues(alpha: 0.9),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Theme(
                  data: Theme.of(context).copyWith(
                    textSelectionTheme: TextSelectionThemeData(
                      cursorColor: accentColor,
                      selectionColor: accentColor.withValues(alpha: 0.28),
                      selectionHandleColor: accentColor,
                    ),
                  ),
                  child: SelectableText(
                    _magnifierText,
                    key: const Key('magnifier_selectable_text'),
                    style: TextStyle(color: contentColor, fontSize: 16.0),
                    magnifierConfiguration: _magnifierConfiguration,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidTextMagnifier extends StatefulWidget {
  const _LiquidTextMagnifier({
    required this.magnifierInfo,
  });

  final ValueNotifier<MagnifierInfo> magnifierInfo;

  @override
  State<_LiquidTextMagnifier> createState() => _LiquidTextMagnifierState();
}

class _LiquidTextMagnifierState extends State<_LiquidTextMagnifier> {
  static const Size _magnifierSize = Size(128.0, 96.0);
  static const double _magnification = 1.5;
  static const double _verticalCenterGap = 80.0;
  static const Duration _jumpBetweenLinesDuration = Duration(milliseconds: 70);

  Offset? _magnifierPosition;
  Offset _focalPointOffset = const Offset(0.0, _verticalCenterGap);
  Timer? _positionShouldBeAnimatedTimer;

  bool get _positionShouldBeAnimated => _positionShouldBeAnimatedTimer != null;

  @override
  void initState() {
    super.initState();
    widget.magnifierInfo.addListener(_onMagnifierInfoChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _computeMagnifierGeometry(allowLineJumpAnimation: false);
  }

  @override
  void didUpdateWidget(covariant _LiquidTextMagnifier oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.magnifierInfo != widget.magnifierInfo) {
      oldWidget.magnifierInfo.removeListener(_onMagnifierInfoChanged);
      widget.magnifierInfo.addListener(_onMagnifierInfoChanged);
      _computeMagnifierGeometry(allowLineJumpAnimation: false);
    }
  }

  @override
  void dispose() {
    widget.magnifierInfo.removeListener(_onMagnifierInfoChanged);
    _positionShouldBeAnimatedTimer?.cancel();
    super.dispose();
  }

  void _onMagnifierInfoChanged() {
    if (!mounted) return;
    setState(() {
      _computeMagnifierGeometry(allowLineJumpAnimation: true);
    });
  }

  void _computeMagnifierGeometry({required bool allowLineJumpAnimation}) {
    final info = widget.magnifierInfo.value;
    final screenRect = Offset.zero & MediaQuery.sizeOf(context);

    final lineLeft = math.min(
      info.currentLineBoundaries.left,
      info.currentLineBoundaries.right,
    );
    final lineRight = math.max(
      info.currentLineBoundaries.left,
      info.currentLineBoundaries.right,
    );
    final magnifierCenterX = info.globalGesturePosition.dx.clamp(
      lineLeft,
      lineRight,
    );
    final desiredCenterY = info.caretRect.center.dy - _verticalCenterGap;

    final unadjustedRect = Rect.fromCenter(
      center: Offset(magnifierCenterX, desiredCenterY),
      width: _magnifierSize.width,
      height: _magnifierSize.height,
    );
    final adjustedRect = MagnifierController.shiftWithinBounds(
      bounds: screenRect,
      rect: unadjustedRect,
    );

    final horizontalInset = (_magnifierSize.width * 0.5) / _magnification;
    final double targetFocalX;
    if (info.fieldBounds.width < horizontalInset * 2.0) {
      targetFocalX = info.fieldBounds.center.dx;
    } else {
      targetFocalX = adjustedRect.center.dx.clamp(
        info.fieldBounds.left + horizontalInset,
        info.fieldBounds.right - horizontalInset,
      );
    }
    final focalDx = targetFocalX - adjustedRect.center.dx;
    final focalDy = info.caretRect.center.dy - adjustedRect.center.dy;
    final nextFocalOffset = Offset(focalDx, focalDy);
    final nextPosition = adjustedRect.topLeft;

    if (allowLineJumpAnimation &&
        _magnifierPosition != null &&
        nextPosition.dy != _magnifierPosition!.dy) {
      _positionShouldBeAnimatedTimer?.cancel();
      _positionShouldBeAnimatedTimer = Timer(_jumpBetweenLinesDuration, () {
        if (!mounted) return;
        setState(() {
          _positionShouldBeAnimatedTimer = null;
        });
      });
    }

    _magnifierPosition = nextPosition;
    _focalPointOffset = nextFocalOffset;
  }

  @override
  Widget build(BuildContext context) {
    final position = _magnifierPosition ?? Offset.zero;

    return AnimatedPositioned(
      left: position.dx,
      top: position.dy,
      duration: _positionShouldBeAnimated
          ? _jumpBetweenLinesDuration
          : Duration.zero,
      child: IgnorePointer(
        child: LiquidGlass(
          key: const Key('magnifier_lens'),
          borderRadius: BorderRadius.circular(48.0),
          backdropTransform: GlassBackdropTransform(
            scale: _magnification,
            focalPointOffset: _focalPointOffset,
          ),
          effects: const GlassEffects(
            lens: GlassLens(
              refractionHeight: 8.0,
              refractionAmount: 24.0,
              enableDepthEffect: true,
              enableChromaticAberration: true,
            ),
          ),
          innerShadow: const GlassInnerShadow(radius: 16.0),
          child: const SizedBox(
            width: 128.0,
            height: 96.0,
          ),
        ),
      ),
    );
  }
}
