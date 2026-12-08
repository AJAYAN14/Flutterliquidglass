import 'package:flutter/material.dart';

/// 液态玻璃演示页通用壁纸脚手架。
///
/// 底层全屏铺满壁纸图片，可选叠加背景遮罩层，上层居中放置演示内容。
class BackdropDemoScaffold extends StatelessWidget {
  /// 创建壁纸脚手架。
  const BackdropDemoScaffold({
    super.key,
    required this.child,
    this.dimColor,
  });

  /// 演示页主体内容。
  final Widget child;

  /// 可选壁纸暗化遮罩颜色。
  final Color? dimColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            'assets/images/wallpaper_light.webp',
            fit: BoxFit.cover,
          ),
          if (dimColor != null)
            ColoredBox(color: dimColor!),
          Center(child: child),
        ],
      ),
    );
  }
}
