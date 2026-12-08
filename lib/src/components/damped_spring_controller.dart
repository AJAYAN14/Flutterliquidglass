import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// 物理弹簧动画控制器封装。
///
/// 使用 [SpringSimulation] 驱动无界浮点值，支持带初速度的阻尼弹性过渡。
final class DampedSpringController {
  /// 创建物理弹簧控制器。
  ///
  /// [vsync] 为帧同步器，[initialValue] 为初始值，[spring] 为弹簧物理参数。
  DampedSpringController({
    required TickerProvider vsync,
    double initialValue = 0.0,
    SpringDescription? spring,
  })  : spring = spring ??
            const SpringDescription(
              mass: 1.0,
              stiffness: 380.0,
              damping: 26.0,
            ),
        _controller = AnimationController.unbounded(
          vsync: vsync,
          value: initialValue,
        );

  /// 弹簧物理参数（质量、刚度、阻尼）。
  final SpringDescription spring;

  final AnimationController _controller;

  /// 对外暴露的可监听动画对象。
  Animation<double> get animation => _controller;

  /// 当前数值。
  double get value => _controller.value;

  /// 以弹簧物理曲线过渡至 [target]，可选传入当前 [velocity]。
  void animateTo(double target, {double velocity = 0.0}) {
    final simulation = SpringSimulation(
      spring,
      _controller.value,
      target,
      velocity,
    );
    _controller.animateWith(simulation);
  }

  /// 立即跳转到 [value] 并停止当前模拟。
  void jumpTo(double value) {
    _controller.stop();
    _controller.value = value;
  }

  /// 释放底层 [AnimationController]。
  void dispose() {
    _controller.dispose();
  }
}
