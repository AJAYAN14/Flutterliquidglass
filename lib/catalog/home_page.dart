import 'package:flutter/material.dart';

import 'destinations/adaptive_luminance_glass_page.dart';
import 'destinations/bottom_tabs_page.dart';
import 'destinations/buttons_page.dart';
import 'destinations/dialog_page.dart';
import 'destinations/glass_playground_page.dart';
import 'destinations/magnifier_page.dart';
import 'destinations/progressive_blur_page.dart';
import 'destinations/scroll_container_page.dart';
import 'destinations/slider_page.dart';
import 'destinations/toggle_page.dart';

/// 液态玻璃演示目录首页。
class CatalogHomePage extends StatelessWidget {
  /// 创建演示目录首页。
  const CatalogHomePage({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        allowSnapshotting: false,
        builder: (_) => page,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final backgroundColor = isLightTheme ? Colors.white : const Color(0xFF121212);
    final contentColor = isLightTheme ? Colors.black : Colors.white;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 40.0, 16.0, 16.0),
                child: Text(
                  'Backdrop 液态玻璃演示',
                  style: TextStyle(
                    color: contentColor,
                    fontSize: 28.0,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              const _CatalogSubtitle(label: '液态玻璃组件'),
              _CatalogListItem(
                label: '按钮 (Buttons)',
                contentColor: contentColor,
                onTap: () => _open(context, const ButtonsPage()),
              ),
              _CatalogListItem(
                label: '开关 (Toggle)',
                contentColor: contentColor,
                onTap: () => _open(context, const TogglePage()),
              ),
              _CatalogListItem(
                label: '滑动条 (Slider)',
                contentColor: contentColor,
                onTap: () => _open(context, const SliderPage()),
              ),
              _CatalogListItem(
                label: '底部标签栏 (Bottom tabs)',
                contentColor: contentColor,
                onTap: () => _open(context, const BottomTabsPage()),
              ),
              _CatalogListItem(
                label: '对话框 (Dialog)',
                contentColor: contentColor,
                onTap: () => _open(context, const DialogPage()),
              ),
              const _CatalogSubtitle(label: '系统 UI 模仿'),
              _CatalogListItem(
                label: '放大镜 (Magnifier)',
                contentColor: contentColor,
                onTap: () => _open(context, const MagnifierPage()),
              ),
              const _CatalogSubtitle(label: '实验性功能'),
              _CatalogListItem(
                label: '玻璃游乐场 (Glass playground)',
                contentColor: contentColor,
                onTap: () => _open(context, const GlassPlaygroundPage()),
              ),
              _CatalogListItem(
                label: '自适应亮度玻璃 (Adaptive luminance glass)',
                contentColor: contentColor,
                onTap: () =>
                    _open(context, const AdaptiveLuminanceGlassPage()),
              ),
              _CatalogListItem(
                label: '渐进式模糊 (Progressive blur)',
                contentColor: contentColor,
                onTap: () => _open(context, const ProgressiveBlurPage()),
              ),
              _CatalogListItem(
                label: '滚动容器 (Scroll container)',
                contentColor: contentColor,
                onTap: () => _open(
                  context,
                  const ScrollContainerPage(itemCount: 20, isLazy: false),
                ),
              ),
              _CatalogListItem(
                label: '懒加载滚动容器 (Lazy scroll container)',
                contentColor: contentColor,
                onTap: () => _open(
                  context,
                  const ScrollContainerPage(itemCount: 100, isLazy: true),
                ),
              ),
              const SizedBox(height: 32.0),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogSubtitle extends StatelessWidget {
  const _CatalogSubtitle({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 24.0, 16.0, 8.0),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF0088FF),
          fontSize: 15.0,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _CatalogListItem extends StatelessWidget {
  const _CatalogListItem({
    required this.label,
    required this.contentColor,
    required this.onTap,
  });

  final String label;
  final Color contentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Text(
          label,
          style: TextStyle(
            color: contentColor,
            fontSize: 17.0,
          ),
        ),
      ),
    );
  }
}
