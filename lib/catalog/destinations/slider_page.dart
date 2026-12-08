import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 液态玻璃滑动条演示页。
class SliderPage extends StatefulWidget {
  /// 创建滑动条演示页。
  const SliderPage({super.key});

  @override
  State<SliderPage> createState() => _SliderPageState();
}

class _SliderPageState extends State<SliderPage> {
  double _value = 50.0;

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final backgroundColor =
        isLightTheme ? const Color(0xFFFFFFFF) : const Color(0xFF121212);

    return BackdropDemoScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: LiquidSlider(
              value: _value,
              min: 0.0,
              max: 100.0,
              visibilityThreshold: 0.01,
              onChanged: (double v) => setState(() => _value = v),
            ),
          ),
          const SizedBox(height: 16.0),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32.0),
              child: ColoredBox(
                color: backgroundColor,
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32.0),
                    child: LiquidSlider(
                      value: _value,
                      min: 0.0,
                      max: 100.0,
                      visibilityThreshold: 0.01,
                      onChanged: (double v) => setState(() => _value = v),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
