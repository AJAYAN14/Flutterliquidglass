import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 渐进式模糊演示页。
class ProgressiveBlurPage extends StatelessWidget {
  /// 创建渐进式模糊演示页。
  const ProgressiveBlurPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final contentColor = isLightTheme ? Colors.black : Colors.white;
    final tintColor = isLightTheme ? Colors.white : const Color(0xFF808080);

    return BackdropDemoScaffold(
      child: ShaderMask(
        shaderCallback: (Rect bounds) {
          return const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Colors.white, Colors.white, Colors.transparent],
            stops: <double>[0.0, 0.5, 1.0],
          ).createShader(bounds);
        },
        blendMode: BlendMode.dstIn,
        child: LiquidGlass(
          borderRadius: BorderRadius.zero,
          effects: const GlassEffects(
            blur: GlassBlur(radius: 4.0),
          ),
          highlight: null,
          shadow: null,
          surfaceColor: tintColor.withValues(alpha: 0.8),
          child: SizedBox(
            width: double.infinity,
            height: 128.0,
            child: Center(
              child: Text(
                '渐进式模糊效果 (带 Alpha 遮罩)',
                style: TextStyle(color: contentColor, fontSize: 16.0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
