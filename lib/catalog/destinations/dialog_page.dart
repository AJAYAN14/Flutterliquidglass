import 'package:flutter/material.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

const String _sampleParagraph =
    'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod '
    'tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim '
    'veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea '
    'commodo consequat.';

/// 液态玻璃对话框演示页。
class DialogPage extends StatelessWidget {
  /// 创建对话框演示页。
  const DialogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final contentColor = isLightTheme ? Colors.black : Colors.white;
    final accentColor =
        isLightTheme ? const Color(0xFF0088FF) : const Color(0xFF0091FF);
    final containerColor = isLightTheme
        ? const Color(0xFFFAFAFA).withValues(alpha: 0.6)
        : const Color(0xFF121212).withValues(alpha: 0.4);
    final dimColor = isLightTheme
        ? const Color(0xFF29293A).withValues(alpha: 0.23)
        : const Color(0xFF121212).withValues(alpha: 0.56);

    return BackdropDemoScaffold(
      dimColor: dimColor,
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: LiquidGlass(
          borderRadius: BorderRadius.circular(48.0),
          effects: GlassEffects(
            blur: GlassBlur(radius: isLightTheme ? 16.0 : 8.0),
            colorControls: GlassColorControls(
              brightness: isLightTheme ? 0.2 : 0.0,
              saturation: 1.5,
            ),
            lens: const GlassLens(
              refractionHeight: 24.0,
              refractionAmount: 48.0,
              enableDepthEffect: true,
            ),
          ),
          highlight: GlassHighlight.plain,
          surfaceColor: containerColor,
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(28.0, 24.0, 28.0, 12.0),
                  child: Text(
                    '对话框标题',
                    style: TextStyle(
                      color: contentColor,
                      fontSize: 24.0,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 12.0),
                  child: Text(
                    _sampleParagraph,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: contentColor.withValues(alpha: 0.68),
                      fontSize: 15.0,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 24.0),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            height: 48.0,
                            decoration: BoxDecoration(
                              color: containerColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(24.0),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '取消',
                              style: TextStyle(
                                color: contentColor,
                                fontSize: 16.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16.0),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            height: 48.0,
                            decoration: BoxDecoration(
                              color: accentColor,
                              borderRadius: BorderRadius.circular(24.0),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              '确定',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
