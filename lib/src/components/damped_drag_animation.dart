import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// 单通道阻尼弹簧物理状态（质量恒为 `1.0`）。
final class _SpringChannel {
  _SpringChannel({
    required double initialValue,
    required this.stiffness,
    required double dampingRatio,
    required this.tolerance,
  })  : value = initialValue,
        target = initialValue,
        damping = 2.0 * dampingRatio * math.sqrt(stiffness);

  final double stiffness;
  final double damping;
  final double tolerance;

  double value;
  double velocity = 0.0;
  double target;

  /// 是否已收敛至静止态。
  bool get isSettled =>
      (value - target).abs() <= tolerance && velocity.abs() <= tolerance * 2.0;

  /// 以 4 次半隐式欧拉子步推进弹簧状态，确保高刚度（如 `k = 1000`）下数值绝对稳定。
  void step(double dtSeconds) {
    if (isSettled) {
      value = target;
      velocity = 0.0;
      return;
    }

    const subSteps = 4;
    final h = dtSeconds / subSteps;
    for (var i = 0; i < subSteps; i++) {
      final acceleration = -stiffness * (value - target) - damping * velocity;
      velocity += acceleration * h;
      value += velocity * h;
    }

    if (isSettled) {
      value = target;
      velocity = 0.0;
    }
  }
}

/// 五通道物理弹簧阻尼拖拽动效控制器。
///
/// 通过单一 [Ticker] 推进独立的数值、速度、按压进度与各向异性缩放弹簧
/// （`scaleX` 阻尼比 `0.6`，`scaleY` 阻尼比 `0.7`），高频拖拽更新目标值时
/// 不重置时钟，确保 60/120fps 丝滑跟手与果冻回弹手感。
final class DampedDragAnimation extends ChangeNotifier {
  /// 创建阻尼拖拽控制器。
  DampedDragAnimation({
    required TickerProvider vsync,
    required double initialValue,
    required this.minValue,
    required this.maxValue,
    this.initialScale = 1.0,
    this.pressedScale = 1.5,
  })  : assert(maxValue > minValue),
        _valueSpring = _SpringChannel(
          initialValue: initialValue.clamp(minValue, maxValue),
          stiffness: 1000.0,
          dampingRatio: 1.0,
          tolerance: (maxValue - minValue) * 0.0005,
        ),
        _velocitySpring = _SpringChannel(
          initialValue: 0.0,
          stiffness: 300.0,
          dampingRatio: 0.5,
          tolerance: 0.005,
        ),
        _pressSpring = _SpringChannel(
          initialValue: 0.0,
          stiffness: 1000.0,
          dampingRatio: 1.0,
          tolerance: 0.001,
        ),
        _scaleXSpring = _SpringChannel(
          initialValue: initialScale,
          stiffness: 250.0,
          dampingRatio: 0.6,
          tolerance: 0.001,
        ),
        _scaleYSpring = _SpringChannel(
          initialValue: initialScale,
          stiffness: 250.0,
          dampingRatio: 0.7,
          tolerance: 0.001,
        ) {
    _ticker = vsync.createTicker(_onTick);
  }

  /// 数值下界。
  final double minValue;

  /// 数值上界。
  final double maxValue;

  /// 静止时的基础缩放比。
  final double initialScale;

  /// 按下或拖拽时的目标放大比例。
  final double pressedScale;

  final _SpringChannel _valueSpring;
  final _SpringChannel _velocitySpring;
  final _SpringChannel _pressSpring;
  final _SpringChannel _scaleXSpring;
  final _SpringChannel _scaleYSpring;

  late final Ticker _ticker;
  Duration? _lastElapsed;
  bool _pendingRelease = false;
  bool _disposed = false;

  /// 当前平滑数值。
  double get value => _valueSpring.value;

  /// 当前目标数值。
  double get targetValue => _valueSpring.target;

  /// 当前归一化进度（`0.0..1.0`）。
  double get progress =>
      ((_valueSpring.value - minValue) / (maxValue - minValue)).clamp(0.0, 1.0);

  /// 当前按压进度（`0.0..1.0`）。
  double get pressProgress => _pressSpring.value.clamp(0.0, 1.0);

  /// 当前水平缩放比。
  double get scaleX => _scaleXSpring.value;

  /// 当前垂直缩放比。
  double get scaleY => _scaleYSpring.value;

  /// 当前平滑归一化速度（用于驱动液态拉伸变形）。
  double get velocity => _velocitySpring.value;

  void _ensureTickerRunning() {
    if (_disposed) return;
    if (!_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    if (_disposed) return;

    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = prev == null
        ? (1.0 / 60.0)
        : ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.001, 0.033);

    final prevValue = _valueSpring.value;
    _valueSpring.step(dt);

    // 计算归一化瞬时速度并作为速度弹簧目标，静止时自动归零
    final range = maxValue - minValue;
    final instantNormVelocity =
        ((_valueSpring.value - prevValue) / dt) / range;
    _velocitySpring.target = instantNormVelocity.clamp(-25.0, 25.0);
    _velocitySpring.step(dt);

    if (_pendingRelease) {
      final threshold = range * 0.025;
      if ((_valueSpring.value - _valueSpring.target).abs() <= threshold) {
        _pendingRelease = false;
        _triggerReleaseTargets();
      }
    }

    _pressSpring.step(dt);
    _scaleXSpring.step(dt);
    _scaleYSpring.step(dt);

    notifyListeners();

    final allSettled = !_pendingRelease &&
        _valueSpring.isSettled &&
        _velocitySpring.isSettled &&
        _pressSpring.isSettled &&
        _scaleXSpring.isSettled &&
        _scaleYSpring.isSettled;
    if (allSettled) {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  void _triggerReleaseTargets() {
    _pressSpring.target = 0.0;
    _scaleXSpring.target = initialScale;
    _scaleYSpring.target = initialScale;
  }

  /// 进入按压态：立即驱动按压进度与各向异性缩放弹簧放大。
  void press() {
    if (_disposed) return;
    _pendingRelease = false;
    _pressSpring.target = 1.0;
    _scaleXSpring.target = pressedScale;
    _scaleYSpring.target = pressedScale;
    _ensureTickerRunning();
  }

  /// 退出按压态：若数值仍在追随目标则等待接近目标阈值后再回弹缩放。
  void release() {
    if (_disposed) return;
    final threshold = (maxValue - minValue) * 0.025;
    if ((_valueSpring.value - _valueSpring.target).abs() > threshold) {
      _pendingRelease = true;
    } else {
      _pendingRelease = false;
      _triggerReleaseTargets();
    }
    _ensureTickerRunning();
  }

  /// 在拖拽或外部联动过程中更新目标值，不重置弹簧时钟。
  void updateValue(double nextValue) {
    if (_disposed) return;
    _valueSpring.target = nextValue.clamp(minValue, maxValue);
    _ensureTickerRunning();
  }

  /// 以完整“按压放大 → 飞向目标 → 落地回弹”序列切换至目标值。
  void animateToValue(double nextValue) {
    if (_disposed) return;
    press();
    _valueSpring.target = nextValue.clamp(minValue, maxValue);
    release();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}
