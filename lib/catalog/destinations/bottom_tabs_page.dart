import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 液态玻璃底部标签栏演示页。
class BottomTabsPage extends StatefulWidget {
  /// 创建底部标签栏演示页。
  const BottomTabsPage({super.key});

  @override
  State<BottomTabsPage> createState() => _BottomTabsPageState();
}

class _BottomTabsPageState extends State<BottomTabsPage> {
  int _selectedIndex3 = 0;
  int _selectedIndex4 = 0;

  static const List<LiquidBottomTabItem> _tabs3 = <LiquidBottomTabItem>[
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
  ];

  static const List<LiquidBottomTabItem> _tabs4 = <LiquidBottomTabItem>[
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    LiquidBottomTabItem(icon: Icons.flight, label: '标签页 4'),
  ];

  @override
  Widget build(BuildContext context) {
    return BackdropDemoScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36.0),
            child: LiquidBottomTabs(
              items: _tabs3,
              selectedIndex: _selectedIndex3,
              onSelected: (int i) => setState(() => _selectedIndex3 = i),
            ),
          ),
          const SizedBox(height: 32.0),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36.0),
            child: LiquidBottomTabs(
              items: _tabs4,
              selectedIndex: _selectedIndex4,
              onSelected: (int i) => setState(() => _selectedIndex4 = i),
            ),
          ),
        ],
      ),
    );
  }
}
