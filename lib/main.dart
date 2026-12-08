import 'package:flutter/material.dart';

import 'catalog/home_page.dart';
import 'flutter_liquid_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassShaderCache.preloadAll();
  runApp(const LiquidGlassCatalogApp());
}

/// 液态玻璃演示应用入口。
class LiquidGlassCatalogApp extends StatelessWidget {
  /// 创建液态玻璃演示应用。
  const LiquidGlassCatalogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Liquid Glass',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0088FF),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0091FF),
      ),
      home: const CatalogHomePage(),
    );
  }
}
