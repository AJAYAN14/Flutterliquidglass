import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

const String _magnifierText =
    'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod '
    'tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim '
    'veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea '
    'commodo consequat. Duis aute irure dolor in reprehenderit in voluptate '
    'velit esse cillum dolore eu fugiat nulla pariatur.';

/// 液态玻璃放大镜演示页。
class MagnifierPage extends StatefulWidget {
  /// 创建放大镜演示页。
  const MagnifierPage({super.key});

  @override
  State<MagnifierPage> createState() => _MagnifierPageState();
}

class _MagnifierPageState extends State<MagnifierPage> {
  Offset _offset = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final contentColor = isLightTheme ? Colors.black : Colors.white;
    final accentColor =
        isLightTheme ? const Color(0xFF0088FF) : const Color(0xFF0091FF);
    final backgroundColor =
        isLightTheme ? const Color(0xFFFFFFFF) : const Color(0xFF121212);

    return BackdropDemoScaffold(
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32.0),
              child: ColoredBox(
                color: backgroundColor.withValues(alpha: 0.9),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Text(
                    _magnifierText,
                    style: TextStyle(color: contentColor, fontSize: 16.0),
                  ),
                ),
              ),
            ),
          ),
          // 可拖动光标
          Transform.translate(
            offset: _offset,
            child: GestureDetector(
              onPanUpdate: (DragUpdateDetails details) {
                setState(() {
                  _offset += details.delta;
                });
              },
              child: Container(
                padding: const EdgeInsets.all(20.0),
                color: Colors.transparent,
                child: Container(
                  width: 4.0,
                  height: 24.0,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(2.0),
                  ),
                ),
              ),
            ),
          ),
          // 光标上方悬浮液态玻璃放大镜（128x96 dp）
          IgnorePointer(
            child: Transform.translate(
              offset: Offset(_offset.dx, _offset.dy - 80.0),
              child: LiquidGlass(
                borderRadius: BorderRadius.circular(48.0),
                effects: const GlassEffects(
                  lens: GlassLens(
                    refractionHeight: 8.0,
                    refractionAmount: 24.0,
                    enableDepthEffect: true,
                    enableChromaticAberration: true,
                  ),
                ),
                innerShadow: const GlassInnerShadow(
                  radius: 16.0,
                  offset: Offset(0.0, 16.0),
                ),
                child: const SizedBox(
                  width: 128.0,
                  height: 96.0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
