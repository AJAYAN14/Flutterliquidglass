import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

/// 滚动容器与懒加载滚动容器演示页。
class ScrollContainerPage extends StatelessWidget {
  /// 创建滚动容器演示页。
  const ScrollContainerPage({
    super.key,
    required this.itemCount,
    required this.isLazy,
  });

  /// 液态玻璃卡片总数。
  final int itemCount;

  /// 是否使用懒加载列表构建。
  final bool isLazy;

  Widget _buildCard() {
    return LiquidGlass(
      borderRadius: BorderRadius.circular(32.0),
      effects: const GlassEffects(
        colorControls: GlassColorControls.vibrancy,
        lens: GlassLens(
          refractionHeight: 16.0,
          refractionAmount: 32.0,
        ),
      ),
      child: const SizedBox(
        width: double.infinity,
        height: 160.0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final listPadding = EdgeInsets.fromLTRB(
      16.0,
      padding.top + 16.0,
      16.0,
      padding.bottom + 16.0,
    );

    return BackdropDemoScaffold(
      child: isLazy
          ? ListView.separated(
              padding: listPadding,
              itemCount: itemCount,
              separatorBuilder: (_, _) => const SizedBox(height: 16.0),
              itemBuilder: (_, _) => _buildCard(),
            )
          : SingleChildScrollView(
              padding: listPadding,
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < itemCount; i++) ...<Widget>[
                    _buildCard(),
                    if (i < itemCount - 1) const SizedBox(height: 16.0),
                  ],
                ],
              ),
            ),
    );
  }
}
