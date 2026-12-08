import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_liquid_glass/catalog/destinations/adaptive_luminance_glass_page.dart';
import 'package:flutter_liquid_glass/catalog/destinations/dialog_page.dart';
import 'package:flutter_liquid_glass/catalog/destinations/magnifier_page.dart';
import 'package:flutter_liquid_glass/catalog/home_page.dart';
import 'package:flutter_liquid_glass/flutter_liquid_glass.dart';
import 'package:flutter_liquid_glass/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CatalogHomePage 正常展示目录并可跳转演示页', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const LiquidGlassCatalogApp());
    await tester.pumpAndSettle();

    expect(find.text('Backdrop 液态玻璃演示'), findsOneWidget);
    expect(find.text('按钮 (Buttons)'), findsOneWidget);
    expect(find.text('玻璃游乐场 (Glass playground)'), findsOneWidget);

    await tester.tap(find.text('按钮 (Buttons)'));
    await tester.pumpAndSettle();
    expect(find.text('全透明液态按钮'), findsOneWidget);
  });

  testWidgets('LiquidButton 与 LiquidToggle 交互回调正常触发', (
    WidgetTester tester,
  ) async {
    var tapped = 0;
    var toggled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  LiquidButton(
                    onPressed: () => setState(() => tapped++),
                    child: const Text('测试按钮'),
                  ),
                  const SizedBox(height: 16.0),
                  LiquidToggle(
                    value: toggled,
                    onChanged: (bool value) => setState(() => toggled = value),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('测试按钮'));
    await tester.pumpAndSettle();
    expect(tapped, 1);

    await tester.tap(find.byType(LiquidToggle));
    await tester.pumpAndSettle();
    expect(toggled, isTrue);
  });

  testWidgets('LiquidToggle 尺寸、拖拽阈值与双开关联动行为正确', (
    WidgetTester tester,
  ) async {
    var selected = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  LiquidToggle(
                    key: const Key('toggle_a'),
                    value: selected,
                    onChanged: (bool value) => setState(() => selected = value),
                  ),
                  const SizedBox(height: 16.0),
                  LiquidToggle(
                    key: const Key('toggle_b'),
                    value: selected,
                    onChanged: (bool value) => setState(() => selected = value),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    final toggleA = find.byKey(const Key('toggle_a'));
    expect(tester.getSize(toggleA), const Size(64.0, 28.0));

    // 向右拖拽 6dp（未达 50% 阈值 10dp），松手后应回弹保持 false
    await tester.drag(toggleA, const Offset(6.0, 0.0));
    await tester.pumpAndSettle();
    expect(selected, isFalse);

    // 向右拖拽 14dp（超过 50% 阈值 10dp），松手后应切换为 true 并联动 toggle_b
    await tester.drag(toggleA, const Offset(14.0, 0.0));
    await tester.pumpAndSettle();
    expect(selected, isTrue);

    // 点击 toggle_b 应切换回 false 并联动 toggle_a
    await tester.tap(find.byKey(const Key('toggle_b')));
    await tester.pumpAndSettle();
    expect(selected, isFalse);
  });

  testWidgets('LiquidSlider 尺寸、滑块拖拽、轨道点击与双滑动条联动正确', (
    WidgetTester tester,
  ) async {
    var value = 50.0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 200.0,
                      child: LiquidSlider(
                        key: const Key('slider_a'),
                        value: value,
                        min: 0.0,
                        max: 100.0,
                        visibilityThreshold: 0.01,
                        onChanged: (double v) => setState(() => value = v),
                      ),
                    ),
                    const SizedBox(height: 16.0),
                    SizedBox(
                      width: 200.0,
                      child: LiquidSlider(
                        key: const Key('slider_b'),
                        value: value,
                        min: 0.0,
                        max: 100.0,
                        visibilityThreshold: 0.01,
                        onChanged: (double v) => setState(() => value = v),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

    final sliderA = find.byKey(const Key('slider_a'));
    final sliderB = find.byKey(const Key('slider_b'));
    expect(tester.getSize(sliderA), const Size(200.0, 24.0));

    // 静止态应跳过不可见的离屏模糊
    final glassA = tester.widget<LiquidGlass>(
      find.descendant(of: sliderA, matching: find.byType(LiquidGlass)),
    );
    expect(glassA.effects.blur, GlassBlur.none);

    // 拖拽滑块向右 40dp（200dp 宽度的 20% -> 50 + 20 = 70）
    await tester.drag(sliderA, const Offset(40.0, 0.0));
    await tester.pumpAndSettle();
    expect(value, closeTo(70.0, 0.5));

    // 点击 slider_b 轨道左侧 20dp（10% -> 10.0）
    final sliderBTopLeft = tester.getTopLeft(sliderB);
    await tester.tapAt(sliderBTopLeft + const Offset(20.0, 12.0));
    await tester.pumpAndSettle();
    expect(value, closeTo(10.0, 0.5));
  });

  testWidgets('LiquidSlider 在 RTL 布局下轨道点击与滑块拖拽方向正确', (
    WidgetTester tester,
  ) async {
    var value = 50.0;

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  return SizedBox(
                    width: 200.0,
                    child: LiquidSlider(
                      key: const Key('rtl_slider'),
                      value: value,
                      min: 0.0,
                      max: 100.0,
                      visibilityThreshold: 0.01,
                      onChanged: (double v) => setState(() => value = v),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    final slider = find.byKey(const Key('rtl_slider'));
    final topLeft = tester.getTopLeft(slider);

    // RTL 下点击距左 40dp（即距右 160dp，占 80%）应跳转至 80.0
    await tester.tapAt(topLeft + const Offset(40.0, 12.0));
    await tester.pumpAndSettle();
    expect(value, closeTo(80.0, 0.5));

    // RTL 下向左拖拽滑块 20dp（10%）应增加至 90.0
    final thumb = find.descendant(
      of: slider,
      matching: find.byType(LiquidGlass),
    );
    await tester.dragFrom(tester.getCenter(thumb), const Offset(-20.0, 0.0));
    await tester.pumpAndSettle();
    expect(value, closeTo(90.0, 0.5));
  });

  testWidgets('LiquidBottomTabs 尺寸、点击切换、指示器拖拽吸附与静止态优化正确', (
    WidgetTester tester,
  ) async {
    var selectedIndex = 0;
    const items = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return SizedBox(
                  width: 308.0,
                  child: LiquidBottomTabs(
                    key: const Key('bottom_tabs'),
                    items: items,
                    selectedIndex: selectedIndex,
                    onSelected: (int i) => setState(() => selectedIndex = i),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    final tabs = find.byKey(const Key('bottom_tabs'));
    expect(tester.getSize(tabs), const Size(308.0, 64.0));

    // 静止态下第 2 层内缩底栏与第 3 层指示器的透镜折射均应关闭（跳过不必要的离屏折射 Pass）
    final glasses = tester
        .widgetList<LiquidGlass>(
          find.descendant(of: tabs, matching: find.byType(LiquidGlass)),
        )
        .toList();
    expect(glasses.length, 3);
    expect(glasses[1].effects.lens.isEnabled, isFalse);
    expect(glasses[2].effects.lens.isEnabled, isFalse);

    // 点击第 3 个标签页（右端中心：4 + 2.5 * 100 = 254）
    final topLeft = tester.getTopLeft(tabs);
    await tester.tapAt(topLeft + const Offset(254.0, 32.0));
    await tester.pumpAndSettle();
    expect(selectedIndex, 2);

    // 从第 3 个标签页指示器向左拖拽 100dp 至第 2 个标签页
    await tester.dragFrom(
      topLeft + const Offset(254.0, 32.0),
      const Offset(-100.0, 0.0),
    );
    await tester.pumpAndSettle();
    expect(selectedIndex, 1);
  });

  testWidgets('LiquidBottomTabs 在 RTL 布局下点击与指示器拖拽方向正确', (
    WidgetTester tester,
  ) async {
    var selectedIndex = 0;
    const items = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  return SizedBox(
                    width: 308.0,
                    child: LiquidBottomTabs(
                      key: const Key('rtl_bottom_tabs'),
                      items: items,
                      selectedIndex: selectedIndex,
                      onSelected: (int i) => setState(() => selectedIndex = i),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    final tabs = find.byKey(const Key('rtl_bottom_tabs'));
    final topLeft = tester.getTopLeft(tabs);

    // RTL 下 index 0 在最右端（x ≈ 254），向左拖拽 100dp 应切换至 index 1
    await tester.dragFrom(
      topLeft + const Offset(254.0, 32.0),
      const Offset(-100.0, 0.0),
    );
    await tester.pumpAndSettle();
    expect(selectedIndex, 1);

    // RTL 下最左侧（x ≈ 54）为 index 2，点击应切换至 index 2
    await tester.tapAt(topLeft + const Offset(54.0, 32.0));
    await tester.pumpAndSettle();
    expect(selectedIndex, 2);
  });

  testWidgets('LiquidBottomTabs 第 2 层无阴影污染、第 1/2 层共享 BackdropKey 且第 3 层不共享', (
    WidgetTester tester,
  ) async {
    const items = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 308.0,
              child: LiquidBottomTabs(
                key: const Key('layer_check_tabs'),
                items: items,
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    final tabs = find.byKey(const Key('layer_check_tabs'));
    final glasses = tester
        .widgetList<LiquidGlass>(
          find.descendant(of: tabs, matching: find.byType(LiquidGlass)),
        )
        .toList();

    expect(glasses.length, 3);
    // 第 1 层外阴影已剥离至反向裁切外侧，第 2 层显式关闭阴影
    expect(glasses[0].shadow, isNull);
    expect(glasses[1].shadow, isNull);
    expect(glasses[2].shadow, isNotNull);

    // 第 1 层与第 2 层互斥共享同一非空 BackdropKey，第 3 层保持 null
    expect(glasses[0].backdropKey, isNotNull);
    expect(identical(glasses[0].backdropKey, glasses[1].backdropKey), isTrue);
    expect(glasses[2].backdropKey, isNull);
  });

  testWidgets('LiquidBottomTabs 在窄 Tab 与按压态下不溢出且胶囊圆角正确钳制', (
    WidgetTester tester,
  ) async {
    const items = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 4'),
    ];

    // width = 200.0 -> tabWidth = (200 - 8) / 4 = 48.0 < 56.0
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 200.0,
              child: LiquidBottomTabs(
                key: const Key('narrow_tabs'),
                items: items,
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    final tabs = find.byKey(const Key('narrow_tabs'));
    expect(tester.takeException(), isNull);

    // 按压第 1 个指示器进入 1.2x 内容放大态，不应触发任何排版溢出异常
    final gesture = await tester.startGesture(
      tester.getTopLeft(tabs) + const Offset(28.0, 32.0),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    // 检查文本显式脱离 Material 3 默认行高与字距
    final labelText = tester.widget<Text>(find.text('标签页 1').first);
    expect(labelText.style?.height, 1.18);
    expect(labelText.style?.letterSpacing, 0.0);

    // 校验第 2 层正向 ClipPath 胶囊宽度受窄 Tab 宽度控制
    final clipPaths = tester
        .widgetList<ClipPath>(
          find.descendant(of: tabs, matching: find.byType(ClipPath)),
        )
        .toList();
    expect(clipPaths.length, 2);
    final innerClipRect =
        clipPaths[1].clipper!.getClip(const Size(200.0, 64.0)).getBounds();
    expect(innerClipRect.height, greaterThan(56.0));
    expect(innerClipRect.width, lessThan(innerClipRect.height));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('LiquidBottomTabs 嵌套于 ListView 与 PageView 时手势竞争与退让正确', (
    WidgetTester tester,
  ) async {
    var selectedIndex = 0;
    const items = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    ];

    // 1. 嵌套于垂直 ListView：从指示器上竖向滑动后，列表滚动且指示器取消拖拽回弹
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scrollController,
            children: <Widget>[
              const SizedBox(height: 100.0),
              Center(
                child: SizedBox(
                  width: 308.0,
                  child: StatefulBuilder(
                    builder: (BuildContext context, StateSetter setState) {
                      return LiquidBottomTabs(
                        key: const Key('listview_tabs'),
                        items: items,
                        selectedIndex: selectedIndex,
                        onSelected: (int i) => setState(() => selectedIndex = i),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 1000.0),
            ],
          ),
        ),
      ),
    );

    final listTabs = find.byKey(const Key('listview_tabs'));
    final listGesture = await tester.startGesture(
      tester.getTopLeft(listTabs) + const Offset(54.0, 32.0),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await listGesture.moveBy(const Offset(0.0, -40.0));
    await tester.pump();
    await listGesture.moveBy(const Offset(0.0, -80.0));
    await tester.pump();
    await listGesture.up();
    await tester.pumpAndSettle();

    expect(scrollController.offset, greaterThan(50.0));
    expect(selectedIndex, 0);
    // 确认指示器已完全释放回到静止态（第 3 层透镜与外阴影关闭）
    final settledGlasses = tester
        .widgetList<LiquidGlass>(
          find.descendant(of: listTabs, matching: find.byType(LiquidGlass)),
        )
        .toList();
    expect(settledGlasses[2].effects.lens.isEnabled, isFalse);

    // 2. 嵌套于横向 PageView：非指示器横向滑翻页，指示器横向滑切换标签而不翻页
    final pageController = PageController();
    addTearDown(pageController.dispose);
    selectedIndex = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320.0,
              height: 200.0,
              child: PageView(
                controller: pageController,
                children: <Widget>[
                  Center(
                    child: SizedBox(
                      width: 308.0,
                      child: StatefulBuilder(
                        builder: (BuildContext context, StateSetter setState) {
                          return LiquidBottomTabs(
                            key: const Key('pageview_tabs'),
                            items: items,
                            selectedIndex: selectedIndex,
                            onSelected: (int i) =>
                                setState(() => selectedIndex = i),
                          );
                        },
                      ),
                    ),
                  ),
                  const Center(child: Text('第二页')),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final pageTabs = find.byKey(const Key('pageview_tabs'));
    final pageTabsTopLeft = tester.getTopLeft(pageTabs);

    // 从第 1 个指示器向右拖拽 100dp：指示器切换至 index 1，PageView 不翻页
    await tester.dragFrom(
      pageTabsTopLeft + const Offset(54.0, 32.0),
      const Offset(100.0, 0.0),
    );
    await tester.pumpAndSettle();
    expect(selectedIndex, 1);
    expect(pageController.page, closeTo(0.0, 0.01));

    // 从非指示器区域（第 3 个 Tab，x = 254）向左滑动 200dp：驱动 PageView 翻至第二页且不误触标签切换
    await tester.dragFrom(
      pageTabsTopLeft + const Offset(254.0, 32.0),
      const Offset(-200.0, 0.0),
    );
    await tester.pumpAndSettle();
    expect(pageController.page, closeTo(1.0, 0.01));
    expect(selectedIndex, 1);
  });

  testWidgets('LiquidBottomTabs 非指示器边界校验、多指接力、无障碍点击与越界索引钳制正确', (
    WidgetTester tester,
  ) async {
    var selectedIndex = 0;
    const items = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    ];

    late StateSetter outerSetState;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                outerSetState = setState;
                return SizedBox(
                  width: 308.0,
                  child: LiquidBottomTabs(
                    key: const Key('edge_tabs'),
                    items: items,
                    selectedIndex: selectedIndex,
                    onSelected: (int i) => setState(() => selectedIndex = i),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    final tabs = find.byKey(const Key('edge_tabs'));
    final topLeft = tester.getTopLeft(tabs);

    // 1. 纵向 4dp 外边距内点击（dy = 2.0）不应触发切换
    await tester.tapAt(topLeft + const Offset(254.0, 2.0));
    await tester.pumpAndSettle();
    expect(selectedIndex, 0);

    // 2. 跨 Tab 边界短距斜滑（落指 Tab 2 左侧 x=202，右移 4dp 至 Tab 3 x=206）不应误切换
    final boundaryTap = await tester.startGesture(
      topLeft + const Offset(202.0, 32.0),
    );
    await boundaryTap.moveBy(const Offset(4.0, 0.0));
    await boundaryTap.up();
    await tester.pumpAndSettle();
    expect(selectedIndex, 0);

    // 3. 多指接力拖拽：主指拖动一半后副指按下、主指抬起不中断，副指继续拖至 Tab 3 后松手
    final finger1 = await tester.startGesture(
      topLeft + const Offset(54.0, 32.0),
    );
    await tester.pump(const Duration(milliseconds: 32));
    await finger1.moveBy(const Offset(90.0, 0.0));
    await tester.pump();

    final finger2 = await tester.startGesture(
      topLeft + const Offset(154.0, 32.0),
    );
    await tester.pump();
    await finger1.up();
    await tester.pump();
    expect(selectedIndex, 0);

    await finger2.moveBy(const Offset(110.0, 0.0));
    await tester.pump();
    await finger2.up();
    await tester.pumpAndSettle();
    expect(selectedIndex, 2);

    // 4. 无障碍 Semantics.onTap 可触发切换，且越界 selectedIndex 时语义选中状态与钳制索引一致
    final semanticsHandle = tester.ensureSemantics();
    final tab1Node = tester.getSemantics(find.bySemanticsLabel('标签页 1'));
    expect(tab1Node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tab1Node.owner!.performAction(tab1Node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(selectedIndex, 0);

    // 5. 外部传入越界 selectedIndex 时稳定钳制，无异常抛出且无障碍选中态正确映射
    outerSetState(() => selectedIndex = 99);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('标签页 3'))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    outerSetState(() => selectedIndex = -5);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('标签页 1'))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    semanticsHandle.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('LiquidBottomTabs 极窄宽度、多指滚动竞技场隔离与拖拽中增减标签不异常', (
    WidgetTester tester,
  ) async {
    const items3 = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
    ];
    const items4 = <LiquidBottomTabItem>[
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 1'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 2'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 3'),
      LiquidBottomTabItem(icon: Icons.flight, label: '标签页 4'),
    ];

    // 1. 零宽度与极小宽度（< 8dp）不触发负数宽度断言或 NaN 异常
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              SizedBox(
                width: 0.0,
                child: LiquidBottomTabs(
                  items: items3,
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
              ),
              SizedBox(
                width: 4.0,
                child: LiquidBottomTabs(
                  items: items3,
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 2. 嵌套于 ListView 时，主指按住指示器、副指竖向滚动 ListView 胜出后，主指抬起不应让副指反过来劫持指示器
    var selectedIndex = 0;
    var activeItems = items3;
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    late StateSetter hostSetState;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scrollController,
            children: <Widget>[
              const SizedBox(height: 100.0),
              Center(
                child: SizedBox(
                  width: 308.0,
                  child: StatefulBuilder(
                    builder: (BuildContext context, StateSetter setState) {
                      hostSetState = setState;
                      return LiquidBottomTabs(
                        key: const Key('isolation_tabs'),
                        items: activeItems,
                        selectedIndex: selectedIndex,
                        onSelected: (int i) => setState(() => selectedIndex = i),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 1000.0),
            ],
          ),
        ),
      ),
    );

    final tabs = find.byKey(const Key('isolation_tabs'));
    final topLeft = tester.getTopLeft(tabs);

    final finger1 = await tester.startGesture(topLeft + const Offset(54.0, 32.0));
    await tester.pump(const Duration(milliseconds: 32));

    final finger2 = await tester.startGesture(topLeft + const Offset(254.0, 32.0));
    await tester.pump();
    await finger2.moveBy(const Offset(0.0, -40.0));
    await tester.pump();
    await finger2.moveBy(const Offset(0.0, -60.0));
    await tester.pump();
    expect(scrollController.offset, greaterThan(10.0));

    // 主指抬起后，副指继续斜向大距离移动应仅滚动列表，不应切换或拖拽指示器
    await finger1.up();
    await tester.pump();
    await finger2.moveBy(const Offset(-160.0, -40.0));
    await tester.pump();
    await finger2.up();
    await tester.pumpAndSettle();
    expect(selectedIndex, 0);

    // 3. 指示器按压拖拽过程中外部动态增减 items 数量，应安全重置拖拽态与高光
    final dragDuringRebuild =
        await tester.startGesture(topLeft + const Offset(54.0, 32.0));
    await tester.pump(const Duration(milliseconds: 32));
    hostSetState(() => activeItems = items4);
    await tester.pump();
    await dragDuringRebuild.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('GlassPlaygroundPage 初始参数、折叠面板、拖拽复位与色散开关正确', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412.0, 915.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const LiquidGlassCatalogApp());
    await tester.pumpAndSettle();

    final entry = find.text('玻璃游乐场 (Glass playground)');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    final lensBox = find.byKey(const Key('playground_lens_box'));
    final controlSheet = find.byKey(const Key('playground_control_sheet'));
    final toggleButton = find.byKey(const Key('playground_toggle_sheet_button'));
    final resetButton = find.byKey(const Key('playground_reset_button'));

    expect(lensBox, findsOneWidget);
    expect(controlSheet, findsOneWidget);
    expect(tester.getSize(lensBox), const Size(256.0, 256.0));

    // 验证初始玻璃透镜参数
    LiquidGlass readLensGlass() => tester.widget<LiquidGlass>(
          find.descendant(of: lensBox, matching: find.byType(LiquidGlass)),
        );

    final initialGlass = readLensGlass();
    expect(initialGlass.borderRadius, BorderRadius.circular(64.0));
    expect(initialGlass.effects.blur.radius, 0.0);
    expect(initialGlass.effects.lens.refractionHeight, closeTo(25.6, 1e-6));
    expect(initialGlass.effects.lens.refractionAmount, closeTo(51.2, 1e-6));
    expect(initialGlass.effects.lens.enableDepthEffect, isTrue);
    expect(initialGlass.effects.lens.enableChromaticAberration, isFalse);

    // 点击色散滑块非零位置，验证开启色散且色散系数恒为 1.0
    final sliders = find.descendant(
      of: controlSheet,
      matching: find.byType(LiquidSlider),
    );
    expect(sliders, findsNWidgets(5));
    final chromaticSlider = sliders.last;
    await tester.tapAt(tester.getTopLeft(chromaticSlider) + const Offset(60.0, 12.0));
    await tester.pumpAndSettle();
    final chromaticGlass = readLensGlass();
    expect(chromaticGlass.effects.lens.enableChromaticAberration, isTrue);
    expect(chromaticGlass.effects.lens.chromaticAberrationStrength, 1.0);

    // 折叠面板后再确认隐藏
    await tester.tap(toggleButton);
    await tester.pumpAndSettle();
    expect(controlSheet, findsNothing);
    expect(find.text('🔼'), findsOneWidget);

    // 拖拽透镜方块向下移动 120dp，确认位置变化且仍可再次拖拽
    final initialCenter = tester.getCenter(lensBox);
    await tester.drag(lensBox, const Offset(0.0, 120.0));
    await tester.pumpAndSettle();
    final draggedCenter = tester.getCenter(lensBox);
    expect(draggedCenter.dy, greaterThan(initialCenter.dy + 80.0));

    // 再次拖拽确认移出初始区域后仍能命中手势
    await tester.drag(lensBox, const Offset(40.0, 40.0));
    await tester.pumpAndSettle();
    final secondCenter = tester.getCenter(lensBox);
    expect(secondCenter.dx, greaterThan(draggedCenter.dx + 20.0));
    expect(secondCenter.dy, greaterThan(draggedCenter.dy + 20.0));

    // 点击重置按钮后应平滑弹簧复位至初始中心且色散关闭
    await tester.tap(resetButton);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    final resetCenter = tester.getCenter(lensBox);
    expect(resetCenter.dx, closeTo(initialCenter.dx, 0.5));
    expect(resetCenter.dy, closeTo(initialCenter.dy, 0.5));
    expect(readLensGlass().effects.lens.enableChromaticAberration, isFalse);
  });

  testWidgets('DialogPage 浅色与深色主题参数、正文溢出与按钮交互正确', (
    WidgetTester tester,
  ) async {
    Future<void> pumpDialog(Brightness brightness) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, useMaterial3: true),
          home: const DialogPage(),
        ),
      );
      await tester.pumpAndSettle();
    }

    // 浅色主题核验
    await pumpDialog(Brightness.light);
    final lightGlass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
    expect(lightGlass.borderRadius, BorderRadius.circular(48.0));
    expect(lightGlass.effects.blur.radius, 16.0);
    expect(lightGlass.effects.colorControls.brightness, 0.2);
    expect(lightGlass.effects.colorControls.saturation, 1.5);
    expect(lightGlass.effects.lens.refractionHeight, 24.0);
    expect(lightGlass.effects.lens.refractionAmount, 48.0);
    expect(lightGlass.effects.lens.enableDepthEffect, isTrue);
    expect(lightGlass.effects.lens.enableChromaticAberration, isFalse);
    expect(lightGlass.highlight, GlassHighlight.plain);
    expect(lightGlass.shadow, GlassShadow.standard);
    expect(
      lightGlass.surfaceColor,
      const Color(0xFFFAFAFA).withValues(alpha: 0.6),
    );

    final bodyText = tester.widget<Text>(
      find.textContaining('Excepteur sint occaecat cupidatat'),
    );
    expect(bodyText.maxLines, 5);
    expect(bodyText.overflow, TextOverflow.clip);

    // 按钮具备 InkWell 水波纹与 48dp 胶囊高度，点击停留在当前演示页
    expect(find.byType(InkWell), findsNWidgets(2));
    final cancelInk = find.ancestor(
      of: find.text('取消'),
      matching: find.byType(InkWell),
    );
    final confirmInk = find.ancestor(
      of: find.text('确定'),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(cancelInk).height, 48.0);
    expect(tester.getSize(confirmInk).height, 48.0);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('对话框标题'), findsOneWidget);

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('对话框标题'), findsOneWidget);

    // 深色主题核验
    await pumpDialog(Brightness.dark);
    final darkGlass = tester.widget<LiquidGlass>(find.byType(LiquidGlass));
    expect(darkGlass.effects.blur.radius, 8.0);
    expect(darkGlass.effects.colorControls.brightness, 0.0);
    expect(darkGlass.effects.colorControls.saturation, 1.5);
    expect(
      darkGlass.surfaceColor,
      const Color(0xFF121212).withValues(alpha: 0.4),
    );
    expect(find.text('对话框标题'), findsOneWidget);
  });

  testWidgets('MagnifierPage 初始隐藏放大镜，长按拖动选区时弹出液态玻璃放大镜并在松手后消失', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412.0, 915.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light, useMaterial3: true),
        home: const MagnifierPage(),
      ),
    );
    await tester.pumpAndSettle();

    final textFinder = find.byKey(const Key('magnifier_selectable_text'));
    final lensFinder = find.byKey(const Key('magnifier_lens'));

    // 验证完整正文存在且初始未加载放大镜
    expect(
      find.textContaining('Excepteur sint occaecat cupidatat non proident'),
      findsOneWidget,
    );
    expect(textFinder, findsOneWidget);
    expect(lensFinder, findsNothing);

    // 长按文本并拖动以触发系统文本选择放大镜
    final center = tester.getCenter(textFinder);
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(40.0, 0.0));
    await tester.pump();

    expect(lensFinder, findsOneWidget);
    expect(tester.getSize(lensFinder), const Size(128.0, 96.0));

    final glass = tester.widget<LiquidGlass>(lensFinder);
    expect(glass.borderRadius, BorderRadius.circular(48.0));
    expect(glass.backdropTransform.scale, 1.5);
    expect(glass.effects.blur, GlassBlur.none);
    expect(glass.effects.colorControls, GlassColorControls.identity);
    expect(glass.effects.lens.refractionHeight, 8.0);
    expect(glass.effects.lens.refractionAmount, 24.0);
    expect(glass.effects.lens.enableDepthEffect, isTrue);
    expect(glass.effects.lens.enableChromaticAberration, isTrue);
    expect(glass.highlight, GlassHighlight.standard);
    expect(glass.shadow, GlassShadow.standard);
    expect(
      glass.innerShadow,
      const GlassInnerShadow(radius: 16.0, offset: Offset(0.0, 16.0)),
    );

    // 松手后放大镜自动隐藏
    await gesture.up();
    await tester.pumpAndSettle();
    expect(lensFinder, findsNothing);
  });

  testWidgets('LiquidGlass 在路由转场与滚动容器滑动后保持全局坐标同步', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: <TargetPlatform, PageTransitionsBuilder>{
              TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
            },
          ),
        ),
        home: const CatalogHomePage(),
      ),
    );
    await tester.pumpAndSettle();

    // 从目录进入按钮页，在转场推进及结束后确认无异常且按钮正常渲染
    await tester.tap(find.text('按钮 (Buttons)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      ModalRoute.of(tester.element(find.text('全透明液态按钮')))?.allowSnapshotting,
      isFalse,
    );
    await tester.pumpAndSettle();
    expect(find.text('全透明液态按钮'), findsOneWidget);

    // 切回目录并进入懒加载滚动容器，滑动后确认所有卡片监听与清理正常
    Navigator.of(tester.element(find.text('全透明液态按钮'))).pop();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('懒加载滚动容器 (Lazy scroll container)'),
      200.0,
    );
    await tester.tap(find.text('懒加载滚动容器 (Lazy scroll container)'));
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlass), findsWidgets);

    await tester.drag(find.byType(ListView), const Offset(0.0, -300.0));
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlass), findsWidgets);
  });

  testWidgets('AdaptiveLuminanceGlassPage 入口导航、主题初态、光学参数与中央固定穿透滚动正确', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412.0, 915.0);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 1. 从目录首页可正常导航进入自适应亮度玻璃演示页
    await tester.pumpWidget(const LiquidGlassCatalogApp());
    await tester.pumpAndSettle();

    final entry = find.text('自适应亮度玻璃 (Adaptive luminance glass)');
    await tester.scrollUntilVisible(entry, 200.0);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    final listFinder = find.byKey(const Key('adaptive_luminance_list'));
    final glassFinder = find.byType(LiquidGlass);
    expect(listFinder, findsOneWidget);
    expect(glassFinder, findsOneWidget);
    expect(tester.getSize(glassFinder), const Size(160.0, 160.0));
    expect(find.byType(Image), findsNothing);

    // 2. 验证浅色主题初始状态与所有光学参数
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.light, useMaterial3: true),
        home: const AdaptiveLuminanceGlassPage(),
      ),
    );
    await tester.pumpAndSettle();

    final lightGlass = tester.widget<LiquidGlass>(glassFinder);
    expect(lightGlass.borderRadius, BorderRadius.circular(24.0));
    expect(lightGlass.effects.colorControls.brightness, closeTo(0.5, 1e-6));
    expect(lightGlass.effects.colorControls.contrast, closeTo(0.0, 1e-6));
    expect(lightGlass.effects.colorControls.saturation, closeTo(1.5, 1e-6));
    expect(lightGlass.effects.blur.radius, closeTo(16.0, 1e-6));
    expect(lightGlass.effects.lens.refractionHeight, 24.0);
    expect(lightGlass.effects.lens.refractionAmount, 80.0);
    expect(lightGlass.effects.lens.enableDepthEffect, isTrue);
    expect(lightGlass.effects.lens.enableChromaticAberration, isFalse);
    expect(lightGlass.highlight, GlassHighlight.plain);
    expect(lightGlass.shadow, GlassShadow.standard);

    expect(find.text('亮度:\n1.0'), findsOneWidget);
    expect(tester.widget<Text>(find.text('亮度:\n1.0')).style?.color, Colors.black);

    // 3. 验证从中央玻璃正上方滑动时，事件穿透到底层列表滚动且玻璃始终固定在屏幕正中央
    final initialGlassCenter = tester.getCenter(glassFinder);
    expect(initialGlassCenter.dx, closeTo(412.0 * 0.5, 1e-3));
    expect(initialGlassCenter.dy, closeTo(915.0 * 0.5, 1e-3));

    final scrollable = tester.widget<ListView>(listFinder);
    final initialScrollOffset = scrollable.controller?.offset ?? 0.0;
    await tester.dragFrom(initialGlassCenter, const Offset(0.0, -500.0));
    await tester.pumpAndSettle();

    expect(scrollable.controller!.offset, greaterThan(initialScrollOffset + 300.0));
    expect(tester.getCenter(glassFinder), initialGlassCenter);
    expect(tester.takeException(), isNull);

    // 4. 验证深色主题初始状态（0.0 亮度、2.0dp 模糊、-0.2 亮度偏移、白色文本）
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
        home: const AdaptiveLuminanceGlassPage(),
      ),
    );
    await tester.pumpAndSettle();

    final darkGlass = tester.widget<LiquidGlass>(glassFinder);
    expect(darkGlass.effects.colorControls.brightness, closeTo(-0.2, 1e-6));
    expect(darkGlass.effects.colorControls.contrast, closeTo(1.0, 1e-6));
    expect(darkGlass.effects.colorControls.saturation, closeTo(1.5, 1e-6));
    expect(darkGlass.effects.blur.radius, closeTo(2.0, 1e-6));
    expect(find.text('亮度:\n0.0'), findsOneWidget);
    expect(tester.widget<Text>(find.text('亮度:\n0.0')).style?.color, Colors.white);
  });
}
