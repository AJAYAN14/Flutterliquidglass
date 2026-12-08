import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../backdrop/glass_effects.dart';
import '../backdrop/glass_highlight.dart';
import '../backdrop/glass_shadow.dart';
import '../backdrop/liquid_glass.dart';
import 'damped_drag_animation.dart';

/// 液态玻璃底部导航栏单个选项配置。
@immutable
final class LiquidBottomTabItem {
  /// 创建底部导航选项。
  const LiquidBottomTabItem({
    required this.icon,
    required this.label,
  });

  /// 选项卡图标。
  final IconData icon;

  /// 选项卡标题文本。
  final String label;
}

/// 液态玻璃底部标签栏组件。
///
/// 采用零死区指针追踪与五通道弹簧驱动，落指即放大并跟手滑动，松手吸附至目标标签。
class LiquidBottomTabs extends StatefulWidget {
  /// 创建液态玻璃底部标签栏。
  const LiquidBottomTabs({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.backdropKey,
  }) : assert(items.length >= 2);

  /// 导航项列表。
  final List<LiquidBottomTabItem> items;

  /// 当前选中的索引。
  final int selectedIndex;

  /// 选项切换回调。
  final ValueChanged<int> onSelected;

  /// 可选背景共享标识。
  final BackdropKey? backdropKey;

  @override
  State<LiquidBottomTabs> createState() => _LiquidBottomTabsState();
}

class _LiquidBottomTabsState extends State<LiquidBottomTabs>
    with TickerProviderStateMixin {
  static const double _barHeight = 64.0;
  static const double _indicatorHeight = 56.0;
  static const double _horizontalPadding = 4.0;

  late final DampedDragAnimation _dragAnimation;
  late final AnimationController _panelOffsetController;

  int? _activePointerId;
  bool _didDrag = false;
  double _accumulatedDragX = 0.0;

  static final SpringDescription _panelOffsetSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 300.0,
    ratio: 1.0,
  );

  @override
  void initState() {
    super.initState();
    _dragAnimation = DampedDragAnimation(
      vsync: this,
      initialValue: widget.selectedIndex.toDouble(),
      minValue: 0.0,
      maxValue: (widget.items.length - 1).toDouble(),
      initialScale: 1.0,
      pressedScale: 78.0 / 56.0,
    );
    _panelOffsetController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidBottomTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex &&
        _activePointerId == null) {
      _dragAnimation.animateToValue(widget.selectedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _dragAnimation.dispose();
    _panelOffsetController.dispose();
    super.dispose();
  }

  void _springPanelOffsetBack() {
    final simulation = SpringSimulation(
      _panelOffsetSpring,
      _panelOffsetController.value,
      0.0,
      _panelOffsetController.velocity,
    );
    _panelOffsetController.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    final isLightTheme = Theme.of(context).brightness == Brightness.light;
    final contentColor = isLightTheme ? Colors.black : Colors.white;
    final accentColor =
        isLightTheme ? const Color(0xFF0088FF) : const Color(0xFF0091FF);
    final containerColor = isLightTheme
        ? const Color(0xFFFAFAFA).withValues(alpha: 0.4)
        : const Color(0xFF121212).withValues(alpha: 0.4);
    final isLtr = Directionality.of(context) == TextDirection.ltr;

    final listenable = Listenable.merge(<Listenable>[
      _dragAnimation,
      _panelOffsetController,
    ]);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final maxWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final tabWidth =
            (maxWidth - _horizontalPadding * 2.0) / widget.items.length;

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (PointerDownEvent event) {
            if (_activePointerId != null) return;
            _activePointerId = event.pointer;
            _didDrag = false;
            _accumulatedDragX = 0.0;
            _dragAnimation.press();
          },
          onPointerMove: (PointerMoveEvent event) {
            if (event.pointer != _activePointerId) return;
            final dx = event.delta.dx;
            if (dx == 0.0) return;

            _accumulatedDragX += dx.abs();
            if (_accumulatedDragX > 4.0) {
              _didDrag = true;
            }

            final direction = isLtr ? 1.0 : -1.0;
            final next = (_dragAnimation.targetValue + dx / tabWidth * direction)
                .clamp(0.0, (widget.items.length - 1).toDouble());
            _dragAnimation.updateValue(next);
            _panelOffsetController.value += dx;
          },
          onPointerUp: (PointerUpEvent event) {
            if (event.pointer != _activePointerId) return;
            _activePointerId = null;

            final int targetIndex;
            if (_didDrag) {
              targetIndex = _dragAnimation.targetValue
                  .round()
                  .clamp(0, widget.items.length - 1);
            } else {
              final localX = event.localPosition.dx - _horizontalPadding;
              final rawIndex = (localX / tabWidth).floor();
              targetIndex = (isLtr
                      ? rawIndex
                      : (widget.items.length - 1 - rawIndex))
                  .clamp(0, widget.items.length - 1);
            }

            _dragAnimation.updateValue(targetIndex.toDouble());
            _dragAnimation.release();
            _springPanelOffsetBack();
            if (targetIndex != widget.selectedIndex) {
              widget.onSelected(targetIndex);
            }
          },
          onPointerCancel: (PointerCancelEvent event) {
            if (event.pointer != _activePointerId) return;
            _activePointerId = null;
            _dragAnimation.updateValue(widget.selectedIndex.toDouble());
            _dragAnimation.release();
            _springPanelOffsetBack();
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {},
            onHorizontalDragUpdate: (_) {},
            onHorizontalDragEnd: (_) {},
            child: AnimatedBuilder(
              animation: listenable,
              builder: (BuildContext context, _) {
                final progress = _dragAnimation.pressProgress;
                final rawFraction =
                    (_panelOffsetController.value / maxWidth).clamp(-1.0, 1.0);
                final panelOffset = 4.0 *
                    rawFraction.sign *
                    Curves.easeOut.transform(rawFraction.abs());

                final barScale =
                    ui.lerpDouble(1.0, 1.0 + 16.0 / maxWidth, progress) ?? 1.0;
                final itemScale = ui.lerpDouble(1.0, 1.2, progress) ?? 1.0;

                final v = _dragAnimation.velocity / 10.0;
                final indicatorScaleX =
                    _dragAnimation.scaleX / (1.0 - (v * 0.75).clamp(-0.2, 0.2));
                final indicatorScaleY =
                    _dragAnimation.scaleY * (1.0 - (v * 0.25).clamp(-0.2, 0.2));

                final indicatorLeft = _horizontalPadding +
                    _dragAnimation.value.clamp(
                          0.0,
                          (widget.items.length - 1).toDouble(),
                        ) *
                        tabWidth +
                    panelOffset;

                final barMatrix = Matrix4.identity()
                  ..translateByDouble(panelOffset, 0.0, 0.0, 1.0)
                  ..scaleByDouble(barScale, barScale, 1.0, 1.0);

                final indicatorMatrix = Matrix4.identity()
                  ..scaleByDouble(indicatorScaleX, indicatorScaleY, 1.0, 1.0);

                return SizedBox(
                  width: maxWidth,
                  height: _barHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      Transform(
                        alignment: Alignment.center,
                        transform: barMatrix,
                        child: LiquidGlass(
                          borderRadius:
                              BorderRadius.circular(_barHeight * 0.5),
                          effects: const GlassEffects(
                            blur: GlassBlur(radius: 8.0),
                            colorControls: GlassColorControls.vibrancy,
                            lens: GlassLens(
                              refractionHeight: 24.0,
                              refractionAmount: 24.0,
                            ),
                          ),
                          highlight: GlassHighlight.standard,
                          shadow: GlassShadow.standard,
                          surfaceColor: containerColor,
                          backdropKey: widget.backdropKey,
                          child: SizedBox(
                            width: maxWidth,
                            height: _barHeight,
                            child: Padding(
                              padding: const EdgeInsets.all(_horizontalPadding),
                              child: Row(
                                children: <Widget>[
                                  for (var i = 0; i < widget.items.length; i++)
                                    Expanded(
                                      child: _TabCell(
                                        item: widget.items[i],
                                        selectedWeight: (1.0 -
                                                (_dragAnimation.value - i)
                                                    .abs())
                                            .clamp(0.0, 1.0),
                                        activeColor: accentColor,
                                        inactiveColor: contentColor,
                                        scale: itemScale,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: indicatorLeft,
                        top: (_barHeight - _indicatorHeight) * 0.5,
                        width: tabWidth,
                        height: _indicatorHeight,
                        child: IgnorePointer(
                          child: Transform(
                            alignment: Alignment.center,
                            transform: indicatorMatrix,
                            child: LiquidGlass(
                              borderRadius:
                                  BorderRadius.circular(_indicatorHeight * 0.5),
                              effects: GlassEffects(
                                lens: GlassLens(
                                  refractionHeight: 10.0 * progress,
                                  refractionAmount: 14.0 * progress,
                                  enableChromaticAberration: true,
                                ),
                              ),
                              highlight: GlassHighlight.standard.copyWith(
                                alpha: progress,
                              ),
                              shadow: GlassShadow.standard.copyWith(
                                alpha: progress,
                              ),
                              innerShadow: GlassInnerShadow(
                                radius: 8.0 * progress,
                                offset: Offset(0.0, 8.0 * progress),
                                alpha: progress,
                              ),
                              onDrawSurface: (Canvas canvas, Size size) {
                                final base = isLightTheme
                                    ? Colors.black.withValues(
                                        alpha: 0.1 * (1.0 - progress),
                                      )
                                    : Colors.white.withValues(
                                        alpha: 0.1 * (1.0 - progress),
                                      );
                                canvas.drawRect(
                                  Offset.zero & size,
                                  Paint()..color = base,
                                );
                                canvas.drawRect(
                                  Offset.zero & size,
                                  Paint()
                                    ..color = Colors.black.withValues(
                                      alpha: 0.03 * progress,
                                    ),
                                );
                              },
                              backdropKey: widget.backdropKey,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TabCell extends StatelessWidget {
  const _TabCell({
    required this.item,
    required this.selectedWeight,
    required this.activeColor,
    required this.inactiveColor,
    required this.scale,
  });

  final LiquidBottomTabItem item;
  final double selectedWeight;
  final Color activeColor;
  final Color inactiveColor;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(inactiveColor, activeColor, selectedWeight)!;
    final effectiveScale = ui.lerpDouble(1.0, scale, selectedWeight) ?? 1.0;

    return Transform.scale(
      scale: effectiveScale,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(item.icon, size: 26.0, color: color),
          const SizedBox(height: 2.0),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.0, color: color),
          ),
        ],
      ),
    );
  }
}
