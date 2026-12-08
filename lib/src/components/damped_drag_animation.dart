import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// 单通道精确解析阻尼弹簧（质量恒为 `1.0`）。
///
/// 底层使用 Flutter 内置 [SpringSimulation] 求解二阶阻尼振子解析解，
/// 目标值变更时保留当前位置与瞬时速度无缝接续，消除数值积分漂移。
final class _SpringChannel {
  _SpringChannel({
    required double initialValue,
    required double stiffness,
    required double dampingRatio,
    required this.visibilityThreshold,
  })  : _description = SpringDescription.withDampingRatio(
          mass: 1.0,
          stiffness: stiffness,
          ratio: dampingRatio,
        ),
        _tolerance = Tolerance(
          distance: visibilityThreshold,
          velocity: visibilityThreshold * 10.0,
        ),
        _value = initialValue,
        _target = initialValue;

  final SpringDescription _description;
  final Tolerance _tolerance;

  /// 收敛判定阈值。
  final double visibilityThreshold;

  SpringSimulation? _simulation;
  double _elapsed = 0.0;
  double _value;
  double _velocity = 0.0;
  double _target;

  /// 当前弹簧位置。
  double get value => _value;

  /// 当前弹簧速度。
  double get velocity => _velocity;

  /// 当前目标位置。
  double get target => _target;

  /// 是否已收敛至静止态。
  bool get isSettled => _simulation == null;

  /// 设置新目标值，保留当前位置与速度无缝重启解析模拟。
  void setTarget(double nextTarget) {
    if (_target == nextTarget && _simulation != null) {
      return;
    }
    _target = nextTarget;
    if ((_value - _target).abs() <= _tolerance.distance &&
        _velocity.abs() <= _tolerance.velocity) {
      _value = _target;
      _velocity = 0.0;
      _simulation = null;
      _elapsed = 0.0;
      return;
    }
    _elapsed = 0.0;
    _simulation = SpringSimulation(
      _description,
      _value,
      _target,
      _velocity,
      tolerance: _tolerance,
    );
  }

  /// 按时间增量 [dtSeconds] 推进一步。
  void step(double dtSeconds) {
    final sim = _simulation;
    if (sim == null) {
      return;
    }
    _elapsed += dtSeconds;
    if (sim.isDone(_elapsed)) {
      _value = _target;
      _velocity = 0.0;
      _simulation = null;
      _elapsed = 0.0;
    } else {
      _value = sim.x(_elapsed);
      _velocity = sim.dx(_elapsed);
    }
  }
}

/// 五通道物理弹簧阻尼拖拽动效控制器。
///
/// 通过单一 [Ticker] 驱动独立的数值、速度、按压进度与各向异性缩放弹簧：
/// - `value`: 阻尼比 `1.0`，刚度 `1000.0`
/// - `velocity`: 阻尼比 `0.5`，刚度 `300.0`
/// - `pressProgress`: 阻尼比 `1.0`，刚度 `1000.0`
/// - `scaleX`: 阻尼比 `0.6`，刚度 `250.0`
/// - `scaleY`: 阻尼比 `0.7`，刚度 `250.0`
final class DampedDragAnimation extends ChangeNotifier {
  /// 创建阻尼拖拽控制器。
  DampedDragAnimation({
    required TickerProvider vsync,
    required double initialValue,
    required this.minValue,
    required this.maxValue,
    this.visibilityThreshold = 0.001,
    this.initialScale = 1.0,
    this.pressedScale = 1.5,
  })  : assert(maxValue > minValue),
        _valueSpring = _SpringChannel(
          initialValue: initialValue.clamp(minValue, maxValue),
          stiffness: 1000.0,
          dampingRatio: 1.0,
          visibilityThreshold: visibilityThreshold,
        ),
        _velocitySpring = _SpringChannel(
          initialValue: 0.0,
          stiffness: 300.0,
          dampingRatio: 0.5,
          visibilityThreshold: visibilityThreshold * 10.0,
        ),
        _pressSpring = _SpringChannel(
          initialValue: 0.0,
          stiffness: 1000.0,
          dampingRatio: 1.0,
          visibilityThreshold: 0.001,
        ),
        _scaleXSpring = _SpringChannel(
          initialValue: initialScale,
          stiffness: 250.0,
          dampingRatio: 0.6,
          visibilityThreshold: 0.001,
        ),
        _scaleYSpring = _SpringChannel(
          initialValue: initialScale,
          stiffness: 250.0,
          dampingRatio: 0.7,
          visibilityThreshold: 0.001,
        ) {
    _ticker = vsync.createTicker(_onTick);
  }

  /// 数值下界。
  final double minValue;

  /// 数值上界。
  final double maxValue;

  /// 数值弹簧收敛阈值（默认 `0.001`）。
  final double visibilityThreshold;

  /// 静止时的基础缩放比。
  final double initialScale;

  /// 按下或拖拽时的目标放大比例。
  final double pressedScale;

  final _SpringChannel _valueSpring;
  final _SpringChannel _velocitySpring;
  final _SpringChannel _pressSpring;
  final _SpringChannel _scaleXSpring;
  final _SpringChannel _scaleYSpring;

  VelocityTracker _velocityTracker =
      VelocityTracker.withKind(PointerDeviceKind.touch);

  late final Ticker _ticker;
  Duration? _lastElapsed;
  Duration _totalClock = Duration.zero;
  bool _trackVelocityOnValueChange = false;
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

  /// 当前平滑归一化速度（单位：`range / s`，用于驱动液态拉伸变形）。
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
        : ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.001, 0.05);
    _totalClock += Duration(microseconds: (dt * 1000000.0).round());

    final wasValueSettled = _valueSpring.isSettled;
    _valueSpring.step(dt);

    // 仅在交互拖拽更新期间通过多项式速度追踪器更新速度弹簧目标
    final range = maxValue - minValue;
    if (_trackVelocityOnValueChange && !wasValueSettled) {
      _velocityTracker.addPosition(
        _totalClock,
        Offset(_valueSpring.value, 0.0),
      );
      if (_valueSpring.isSettled) {
        _velocitySpring.setTarget(0.0);
        _trackVelocityOnValueChange = false;
      } else {
        final trackedVelocity =
            _velocityTracker.getVelocity().pixelsPerSecond.dx / range;
        _velocitySpring.setTarget(trackedVelocity);
      }
    } else if (_valueSpring.isSettled && _velocitySpring.target != 0.0) {
      _velocitySpring.setTarget(0.0);
    }
    _velocitySpring.step(dt);

    _pressSpring.step(dt);
    _scaleXSpring.step(dt);
    _scaleYSpring.step(dt);

    if (_pendingRelease) {
      final threshold = range * 0.025;
      if ((_valueSpring.value - _valueSpring.target).abs() < threshold) {
        _pendingRelease = false;
        _triggerReleaseTargets();
      }
    }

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
    _pressSpring.setTarget(0.0);
    _scaleXSpring.setTarget(initialScale);
    _scaleYSpring.setTarget(initialScale);
  }

  /// 进入按压态：重置速度追踪器并立即驱动按压进度与各向异性缩放弹簧放大。
  void press() {
    if (_disposed) return;
    _velocityTracker = VelocityTracker.withKind(PointerDeviceKind.touch);
    _pendingRelease = false;
    _pressSpring.setTarget(1.0);
    _scaleXSpring.setTarget(pressedScale);
    _scaleYSpring.setTarget(pressedScale);
    _ensureTickerRunning();
  }

  /// 退出按压态：等待至少一帧并在数值到达目标附近（`2.5%` 区间）后回弹缩放。
  void release() {
    if (_disposed) return;
    _pendingRelease = true;
    _ensureTickerRunning();
  }

  /// 在拖拽过程中更新目标值，启用速度追踪且不中断弹簧连续性。
  void updateValue(double nextValue) {
    if (_disposed) return;
    _trackVelocityOnValueChange = true;
    _valueSpring.setTarget(nextValue.clamp(minValue, maxValue));
    _ensureTickerRunning();
  }

  /// 以完整“按压放大 → 飞向目标 → 落地回弹”序列切换至外部目标值。
  void animateToValue(double nextValue) {
    if (_disposed) return;
    press();
    _trackVelocityOnValueChange = false;
    _valueSpring.setTarget(nextValue.clamp(minValue, maxValue));
    if (_velocitySpring.value != 0.0 || _velocitySpring.target != 0.0) {
      _velocitySpring.setTarget(0.0);
    }
    release();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}
