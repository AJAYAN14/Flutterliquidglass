import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../backdrop/glass_effects.dart';
import '../backdrop/glass_highlight.dart';
import '../backdrop/glass_shadow.dart';
import '../backdrop/liquid_glass.dart';
import 'damped_drag_animation.dart';
import 'interactive_highlight.dart';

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
/// 采用三层光学透视结构（毛玻璃底板 + 常规底层标签 + 胶囊内主题色放大标签 + 透镜色散指示器），
/// 配合五通道物理弹簧与交互式径向发光高光实现跟手拖拽、弹性形变与局部放大透视效果。
class LiquidBottomTabs extends StatefulWidget {
  /// 创建液态玻璃底部标签栏。
  const LiquidBottomTabs({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.backdropKey,
  }) : assert(items.length >= 2);

  /// 导航项列表（至少包含 2 项）。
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
  static const double _tapSlop = 18.0;

  late DampedDragAnimation _dragAnimation;
  late final AnimationController _panelOffsetController;
  late final InteractiveHighlightController _interactiveHighlight;

  int? _activePointerId;
  bool _draggingIndicator = false;
  Offset _downPosition = Offset.zero;

  static final SpringDescription _panelOffsetSpring =
      SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 300.0,
    ratio: 1.0,
  );

  @override
  void initState() {
    super.initState();
    _dragAnimation = _createDragAnimation(widget.selectedIndex.toDouble());
    _panelOffsetController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
    _interactiveHighlight = InteractiveHighlightController(vsync: this);
  }

  DampedDragAnimation _createDragAnimation(double initialValue) {
    return DampedDragAnimation(
      vsync: this,
      initialValue: initialValue,
      minValue: 0.0,
      maxValue: (widget.items.length - 1).toDouble(),
      visibilityThreshold: 0.001,
      initialScale: 1.0,
      pressedScale: 78.0 / 56.0,
    );
  }

  @override
  void didUpdateWidget(covariant LiquidBottomTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      final clampedIndex = widget.selectedIndex
          .clamp(0, widget.items.length - 1)
          .toDouble();
      _dragAnimation.dispose();
      _dragAnimation = _createDragAnimation(clampedIndex);
      return;
    }
    if (oldWidget.selectedIndex != widget.selectedIndex &&
        !_draggingIndicator &&
        (widget.selectedIndex.toDouble() - _dragAnimation.targetValue).abs() >
            1e-4) {
      _dragAnimation.animateToValue(widget.selectedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _dragAnimation.dispose();
    _panelOffsetController.dispose();
    _interactiveHighlight.dispose();
    super.dispose();
  }

  void _springPanelOffsetBack(double devicePixelRatio) {
    final safeDpr = devicePixelRatio > 0.0 ? devicePixelRatio : 1.0;
    final simulation = SpringSimulation(
      _panelOffsetSpring,
      _panelOffsetController.value,
      0.0,
      _panelOffsetController.velocity,
      tolerance: Tolerance(
        distance: 0.5 / safeDpr,
        velocity: 5.0 / safeDpr,
      ),
    );
    _panelOffsetController.animateWith(simulation);
  }

  double _computePanelOffset(double maxWidth) {
    final rawFraction =
        (_panelOffsetController.value / maxWidth).clamp(-1.0, 1.0);
    return 4.0 *
        rawFraction.sign *
        Curves.easeOut.transform(rawFraction.abs());
  }

  double _computeIndicatorLeft({
    required double tabWidth,
    required double panelOffset,
    required bool isLtr,
  }) {
    final clampedValue =
        _dragAnimation.value.clamp(0.0, (widget.items.length - 1).toDouble());
    final visualIndex =
        isLtr ? clampedValue : (widget.items.length - 1 - clampedValue);
    return _horizontalPadding + visualIndex * tabWidth + panelOffset;
  }

  void _finishIndicatorDrag(double devicePixelRatio) {
    final targetIndex =
        _dragAnimation.targetValue.round().clamp(0, widget.items.length - 1);
    _dragAnimation.animateToValue(targetIndex.toDouble());
    _interactiveHighlight.release();
    _springPanelOffsetBack(devicePixelRatio);
    if (targetIndex != widget.selectedIndex) {
      widget.onSelected(targetIndex);
    }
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
    final devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;

    final listenable = Listenable.merge(<Listenable>[
      _dragAnimation,
      _panelOffsetController,
      _interactiveHighlight,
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
            _downPosition = event.localPosition;

            final panelOffset = _computePanelOffset(maxWidth);
            final indicatorLeft = _computeIndicatorLeft(
              tabWidth: tabWidth,
              panelOffset: panelOffset,
              isLtr: isLtr,
            );
            final indicatorHitRect = Rect.fromLTWH(
              indicatorLeft,
              (_barHeight - _indicatorHeight) * 0.5,
              tabWidth,
              _indicatorHeight,
            );

            if (indicatorHitRect.contains(event.localPosition)) {
              _draggingIndicator = true;
              _dragAnimation.press();
              _interactiveHighlight.press(event.localPosition);
            } else {
              _draggingIndicator = false;
            }
          },
          onPointerMove: (PointerMoveEvent event) {
            if (event.pointer != _activePointerId || !_draggingIndicator) {
              return;
            }
            final dx = event.delta.dx;
            _interactiveHighlight.updatePosition(event.localPosition);
            if (dx == 0.0) return;

            final direction = isLtr ? 1.0 : -1.0;
            final next = (_dragAnimation.targetValue + dx / tabWidth * direction)
                .clamp(0.0, (widget.items.length - 1).toDouble());
            _dragAnimation.updateValue(next);
            _panelOffsetController.value += dx;
          },
          onPointerUp: (PointerUpEvent event) {
            if (event.pointer != _activePointerId) return;
            _activePointerId = null;

            if (_draggingIndicator) {
              _draggingIndicator = false;
              _finishIndicatorDrag(devicePixelRatio);
              return;
            }

            // 未命中指示器时按点击手势处理，触发完整“放大 -> 飞跃 -> 回弹”序列
            final moved = (event.localPosition - _downPosition).distance;
            if (moved <= _tapSlop &&
                event.localPosition.dx >= 0.0 &&
                event.localPosition.dx <= maxWidth &&
                event.localPosition.dy >= 0.0 &&
                event.localPosition.dy <= _barHeight) {
              final localX = event.localPosition.dx - _horizontalPadding;
              final rawIndex = (localX / tabWidth).floor();
              final targetIndex = (isLtr
                      ? rawIndex
                      : (widget.items.length - 1 - rawIndex))
                  .clamp(0, widget.items.length - 1);
              if (targetIndex != widget.selectedIndex) {
                _dragAnimation.animateToValue(targetIndex.toDouble());
                widget.onSelected(targetIndex);
              }
            }
          },
          onPointerCancel: (PointerCancelEvent event) {
            if (event.pointer != _activePointerId) return;
            _activePointerId = null;
            if (_draggingIndicator) {
              _draggingIndicator = false;
              _finishIndicatorDrag(devicePixelRatio);
            }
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
                final panelOffset = _computePanelOffset(maxWidth);

                final barScale =
                    ui.lerpDouble(1.0, 1.0 + 16.0 / maxWidth, progress) ?? 1.0;
                final itemScale = ui.lerpDouble(1.0, 1.2, progress) ?? 1.0;

                final v = _dragAnimation.velocity / 10.0;
                final indicatorScaleX =
                    _dragAnimation.scaleX / (1.0 - (v * 0.75).clamp(-0.2, 0.2));
                final indicatorScaleY =
                    _dragAnimation.scaleY * (1.0 - (v * 0.25).clamp(-0.2, 0.2));

                final indicatorLeft = _computeIndicatorLeft(
                  tabWidth: tabWidth,
                  panelOffset: panelOffset,
                  isLtr: isLtr,
                );

                // 计算与指示器仿射变换完全一致的胶囊裁切区域
                final indicatorCenter = Offset(
                  indicatorLeft + tabWidth * 0.5,
                  _barHeight * 0.5,
                );
                final scaledIndicatorWidth = tabWidth * indicatorScaleX;
                final scaledIndicatorHeight =
                    _indicatorHeight * indicatorScaleY;
                final transformedCapsule = RRect.fromRectAndRadius(
                  Rect.fromCenter(
                    center: indicatorCenter,
                    width: scaledIndicatorWidth,
                    height: scaledIndicatorHeight,
                  ),
                  Radius.elliptical(
                    _indicatorHeight * 0.5 * indicatorScaleX,
                    _indicatorHeight * 0.5 * indicatorScaleY,
                  ),
                );

                final barMatrix = Matrix4.identity()
                  ..translateByDouble(panelOffset, 0.0, 0.0, 1.0)
                  ..scaleByDouble(barScale, barScale, 1.0, 1.0);

                final indicatorMatrix = Matrix4.identity()
                  ..scaleByDouble(indicatorScaleX, indicatorScaleY, 1.0, 1.0);

                final highlightCenterX = isLtr
                    ? (_dragAnimation.value + 0.5) * tabWidth + panelOffset
                    : maxWidth -
                        (_dragAnimation.value + 0.5) * tabWidth +
                        panelOffset;

                return SizedBox(
                  width: maxWidth,
                  height: _barHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: <Widget>[
                      // 第 1 层：胶囊外部的 64dp 底栏毛玻璃底板与常规色彩标签（挖空指示器区域，避免遮挡底层壁纸）
                      ClipPath(
                        clipper: _IndicatorMaskClipper(
                          capsule: transformedCapsule,
                          invert: true,
                        ),
                        child: Transform(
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
                            onDrawSurface: (Canvas canvas, Size size) {
                              _interactiveHighlight.paint(
                                canvas,
                                size,
                                overridePosition: Offset(
                                  highlightCenterX,
                                  size.height * 0.5,
                                ),
                              );
                            },
                            backdropKey: widget.backdropKey,
                            child: SizedBox(
                              width: maxWidth,
                              height: _barHeight,
                              child: Padding(
                                padding:
                                    const EdgeInsets.all(_horizontalPadding),
                                child: _TabsRow(
                                  items: widget.items,
                                  selectedIndex: widget.selectedIndex,
                                  color: contentColor,
                                  scale: 1.0,
                                  includeSemantics: true,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 第 2 层：胶囊内部裁切的 56dp 内缩毛玻璃底栏与主题色放大标签（上下露出原始壁纸，供顶层透镜实时折射）
                      ClipPath(
                        clipper: _IndicatorMaskClipper(
                          capsule: transformedCapsule,
                          invert: false,
                        ),
                        child: ExcludeSemantics(
                          child: SizedBox(
                            width: maxWidth,
                            height: _barHeight,
                            child: Center(
                              child: Transform.translate(
                                offset: Offset(panelOffset, 0.0),
                                child: LiquidGlass(
                                  borderRadius: BorderRadius.circular(
                                    _indicatorHeight * 0.5,
                                  ),
                                  effects: GlassEffects(
                                    blur: const GlassBlur(radius: 8.0),
                                    colorControls: GlassColorControls.vibrancy,
                                    lens: GlassLens(
                                      refractionHeight: 24.0 * progress,
                                      refractionAmount: 24.0 * progress,
                                    ),
                                  ),
                                  highlight: GlassHighlight.standard.copyWith(
                                    alpha: progress,
                                  ),
                                  shadow: GlassShadow.standard,
                                  surfaceColor: containerColor,
                                  onDrawSurface: (Canvas canvas, Size size) {
                                    _interactiveHighlight.paint(
                                      canvas,
                                      size,
                                      overridePosition: Offset(
                                        highlightCenterX,
                                        size.height * 0.5,
                                      ),
                                    );
                                  },
                                  backdropKey: widget.backdropKey,
                                  child: SizedBox(
                                    width: maxWidth,
                                    height: _indicatorHeight,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: _horizontalPadding,
                                      ),
                                      child: _TabsRow(
                                        items: widget.items,
                                        selectedIndex: widget.selectedIndex,
                                        color: accentColor,
                                        scale: itemScale,
                                        includeSemantics: false,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 第 3 层：顶层液态玻璃透镜指示器（折射第 2 层内缩底栏、主题色标签与原始壁纸）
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

class _TabsRow extends StatelessWidget {
  const _TabsRow({
    required this.items,
    required this.selectedIndex,
    required this.color,
    required this.scale,
    required this.includeSemantics,
  });

  final List<LiquidBottomTabItem> items;
  final int selectedIndex;
  final Color color;
  final double scale;
  final bool includeSemantics;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: _TabCell(
              item: items[i],
              isSelected: i == selectedIndex,
              color: color,
              scale: scale,
              includeSemantics: includeSemantics,
            ),
          ),
      ],
    );
  }
}

class _TabCell extends StatelessWidget {
  const _TabCell({
    required this.item,
    required this.isSelected,
    required this.color,
    required this.scale,
    required this.includeSemantics,
  });

  final LiquidBottomTabItem item;
  final bool isSelected;
  final Color color;
  final double scale;
  final bool includeSemantics;

  @override
  Widget build(BuildContext context) {
    final content = Transform.scale(
      scale: scale,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(item.icon, size: 28.0, color: color),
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

    if (!includeSemantics) {
      return content;
    }

    return Semantics(
      selected: isSelected,
      button: true,
      label: item.label,
      child: content,
    );
  }
}

final class _IndicatorMaskClipper extends CustomClipper<Path> {
  const _IndicatorMaskClipper({
    required this.capsule,
    required this.invert,
  });

  final RRect capsule;
  final bool invert;

  @override
  Path getClip(Size size) {
    final capsulePath = Path()..addRRect(capsule);
    if (!invert) {
      return capsulePath;
    }
    // 外扩边界以避免底栏按压放大或水平偏移时产生边缘误裁
    final outer = Path()
      ..addRect(
        Rect.fromLTWH(-48.0, -48.0, size.width + 96.0, size.height + 96.0),
      );
    return Path.combine(PathOperation.difference, outer, capsulePath);
  }

  @override
  bool shouldReclip(covariant _IndicatorMaskClipper oldClipper) {
    return capsule != oldClipper.capsule || invert != oldClipper.invert;
  }
}
