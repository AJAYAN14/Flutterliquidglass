import 'package:flutter/material.dart';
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
}
