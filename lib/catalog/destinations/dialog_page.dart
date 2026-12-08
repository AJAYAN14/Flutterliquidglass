import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../flutter_liquid_glass.dart';
import '../backdrop_demo_scaffold.dart';

const String _sampleParagraph =
    'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod '
    'tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim '
    'veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea '
    'commodo consequat. Duis aute irure dolor in reprehenderit in voluptate '
    'velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint '
    'occaecat cupidatat non proident, sunt in culpa qui officia deserunt '
    'mollit anim id est laborum.';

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

    Widget bodyText = Padding(
      padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 12.0),
      child: Text(
        _sampleParagraph,
        maxLines: 5,
        overflow: TextOverflow.clip,
        style: TextStyle(
          color: contentColor.withValues(alpha: 0.68),
          fontSize: 15.0,
        ),
      ),
    );
    if (!isLightTheme) {
      // 暗色模式下使用加色混合增强文字在深色玻璃表面上的通透可读性
      bodyText = _BlendModeLayer(
        blendMode: BlendMode.plus,
        child: bodyText,
      );
    }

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
                bodyText,
                Padding(
                  padding: const EdgeInsets.fromLTRB(24.0, 12.0, 24.0, 24.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: _DialogActionButton(
                          label: '取消',
                          backgroundColor: containerColor.withValues(alpha: 0.2),
                          textColor: contentColor,
                          rippleColor: contentColor,
                          onTap: () {},
                        ),
                      ),
                      const SizedBox(width: 16.0),
                      Expanded(
                        child: _DialogActionButton(
                          label: '确定',
                          backgroundColor: accentColor,
                          textColor: Colors.white,
                          rippleColor: contentColor,
                          onTap: () {},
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

class _DialogActionButton extends StatelessWidget {
  const _DialogActionButton({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    required this.rippleColor,
    required this.onTap,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final Color rippleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        splashColor: rippleColor.withValues(alpha: 0.1),
        highlightColor: rippleColor.withValues(alpha: 0.1),
        hoverColor: rippleColor.withValues(alpha: 0.08),
        focusColor: rippleColor.withValues(alpha: 0.1),
        child: Container(
          height: 48.0,
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 16.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _BlendModeLayer extends SingleChildRenderObjectWidget {
  const _BlendModeLayer({
    required this.blendMode,
    required super.child,
  });

  final BlendMode blendMode;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderBlendModeLayer(blendMode);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderBlendModeLayer renderObject,
  ) {
    renderObject.blendMode = blendMode;
  }
}

class _RenderBlendModeLayer extends RenderProxyBox {
  _RenderBlendModeLayer(this._blendMode);

  BlendMode _blendMode;

  set blendMode(BlendMode value) {
    if (_blendMode == value) {
      return;
    }
    _blendMode = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      return;
    }
    if (_blendMode == BlendMode.srcOver) {
      context.paintChild(child!, offset);
      return;
    }
    // 使用离屏合成层执行指定混合模式，确保与下方玻璃背景正确叠加
    context.canvas.saveLayer(
      offset & size,
      Paint()..blendMode = _blendMode,
    );
    context.paintChild(child!, offset);
    context.canvas.restore();
  }
}
