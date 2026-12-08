import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 液态玻璃开关演示页。
class TogglePage extends StatefulWidget {
  /// 创建开关演示页。
  const TogglePage({super.key});

  @override
  State<TogglePage> createState() => _TogglePageState();
}

class _TogglePageState extends State<TogglePage> {
  bool _selected = false;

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
            child: LiquidToggle(
              value: _selected,
              onChanged: (bool v) => setState(() => _selected = v),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 56.0,
                    vertical: 24.0,
                  ),
                  child: LiquidToggle(
                    value: _selected,
                    onChanged: (bool v) => setState(() => _selected = v),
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
