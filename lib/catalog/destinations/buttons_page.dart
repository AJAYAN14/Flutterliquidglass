import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 液态玻璃按钮演示页。
class ButtonsPage extends StatelessWidget {
  /// 创建按钮演示页。
  const ButtonsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BackdropDemoScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LiquidButton(
            onPressed: () {},
            child: const Text(
              '全透明液态按钮',
              style: TextStyle(color: Colors.black, fontSize: 15.0),
            ),
          ),
          const SizedBox(height: 16.0),
          LiquidButton(
            onPressed: () {},
            surfaceColor: Colors.white.withValues(alpha: 0.3),
            child: const Text(
              '带底色液态按钮',
              style: TextStyle(color: Colors.black, fontSize: 15.0),
            ),
          ),
          const SizedBox(height: 16.0),
          LiquidButton(
            onPressed: () {},
            tintColor: const Color(0xFF0088FF),
            child: const Text(
              '彩色液态按钮',
              style: TextStyle(color: Colors.white, fontSize: 15.0),
            ),
          ),
          const SizedBox(height: 16.0),
          LiquidButton(
            onPressed: () {},
            tintColor: const Color(0xFFFF8D28),
            child: const Text(
              '彩色液态按钮',
              style: TextStyle(color: Colors.white, fontSize: 15.0),
            ),
          ),
        ],
      ),
    );
  }
}
