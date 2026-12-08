import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../shaders/interactive_highlight_shader.dart';

/// 交互式径向发光高光控制器。
///
/// 通过物理弹簧（阻尼比 `0.5`，刚度 `300.0`）驱动按压发光强度与发光中心位置，
/// 在指针按下及拖拽时以加法混合（[BlendMode.plus]）在玻璃表面渲染随动高光。
final class InteractiveHighlightController extends ChangeNotifier {
  /// 创建交互式高光控制器。
  InteractiveHighlightController({
    required TickerProvider vsync,
  }) {
    _ticker = vsync.createTicker(_onTick);
  }

  static final SpringDescription _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 300.0,
    ratio: 0.5,
  );

  static const Tolerance _progressTolerance = Tolerance(
    distance: 0.001,
    velocity: 0.01,
  );

  static const Tolerance _positionTolerance = Tolerance(
    distance: 0.5,
    velocity: 5.0,
  );

  late final Ticker _ticker;
  Duration? _lastElapsed;
  bool _disposed = false;

  SpringSimulation? _progressSim;
  double _progressElapsed = 0.0;
  double _pressProgress = 0.0;
  double _progressVelocity = 0.0;
  double _progressTarget = 0.0;

  SpringSimulation? _posXSim;
  SpringSimulation? _posYSim;
  double _posXElapsed = 0.0;
  double _posYElapsed = 0.0;
  double _posX = 0.0;
  double _posY = 0.0;
  double _posXVelocity = 0.0;
  double _posYVelocity = 0.0;
  double _posXTarget = 0.0;
  double _posYTarget = 0.0;

  Offset _startPosition = Offset.zero;

  /// 当前按压高光强度（`0.0..1.0`）。
  double get pressProgress => _pressProgress.clamp(0.0, 1.0);

  /// 当前平滑后的发光中心坐标（逻辑像素）。
  Offset get position => Offset(_posX, _posY);

  /// 相对于落指起点的位移偏移量（逻辑像素）。
  Offset get offset => position - _startPosition;

  void _ensureTickerRunning() {
    if (_disposed) return;
    if (!_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    }
  }

  void _setProgressTarget(double nextTarget) {
    _progressTarget = nextTarget;
    if ((_pressProgress - nextTarget).abs() <= _progressTolerance.distance &&
        _progressVelocity.abs() <= _progressTolerance.velocity) {
      _pressProgress = nextTarget;
      _progressVelocity = 0.0;
      _progressSim = null;
      _progressElapsed = 0.0;
      return;
    }
    _progressElapsed = 0.0;
    _progressSim = SpringSimulation(
      _spring,
      _pressProgress,
      nextTarget,
      _progressVelocity,
      tolerance: _progressTolerance,
    );
  }

  void _animatePositionTo(Offset target) {
    _posXTarget = target.dx;
    _posYTarget = target.dy;

    if ((_posX - target.dx).abs() <= _positionTolerance.distance &&
        _posXVelocity.abs() <= _positionTolerance.velocity) {
      _posX = target.dx;
      _posXVelocity = 0.0;
      _posXSim = null;
      _posXElapsed = 0.0;
    } else {
      _posXElapsed = 0.0;
      _posXSim = SpringSimulation(
        _spring,
        _posX,
        target.dx,
        _posXVelocity,
        tolerance: _positionTolerance,
      );
    }

    if ((_posY - target.dy).abs() <= _positionTolerance.distance &&
        _posYVelocity.abs() <= _positionTolerance.velocity) {
      _posY = target.dy;
      _posYVelocity = 0.0;
      _posYSim = null;
      _posYElapsed = 0.0;
    } else {
      _posYElapsed = 0.0;
      _posYSim = SpringSimulation(
        _spring,
        _posY,
        target.dy,
        _posYVelocity,
        tolerance: _positionTolerance,
      );
    }
  }

  void _onTick(Duration elapsed) {
    if (_disposed) return;

    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final dt = prev == null
        ? (1.0 / 60.0)
        : ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.001, 0.05);

    if (_progressSim != null) {
      _progressElapsed += dt;
      if (_progressSim!.isDone(_progressElapsed)) {
        _pressProgress = _progressTarget;
        _progressVelocity = 0.0;
        _progressSim = null;
        _progressElapsed = 0.0;
      } else {
        _pressProgress = _progressSim!.x(_progressElapsed);
        _progressVelocity = _progressSim!.dx(_progressElapsed);
      }
    }

    if (_posXSim != null) {
      _posXElapsed += dt;
      if (_posXSim!.isDone(_posXElapsed)) {
        _posX = _posXTarget;
        _posXVelocity = 0.0;
        _posXSim = null;
        _posXElapsed = 0.0;
      } else {
        _posX = _posXSim!.x(_posXElapsed);
        _posXVelocity = _posXSim!.dx(_posXElapsed);
      }
    }

    if (_posYSim != null) {
      _posYElapsed += dt;
      if (_posYSim!.isDone(_posYElapsed)) {
        _posY = _posYTarget;
        _posYVelocity = 0.0;
        _posYSim = null;
        _posYElapsed = 0.0;
      } else {
        _posY = _posYSim!.x(_posYElapsed);
        _posYVelocity = _posYSim!.dx(_posYElapsed);
      }
    }

    notifyListeners();

    if (_progressSim == null && _posXSim == null && _posYSim == null) {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  /// 指针按下时记录起点并立即启动高光显现弹簧。
  void press(Offset startPosition) {
    if (_disposed) return;
    _startPosition = startPosition;
    _posX = startPosition.dx;
    _posY = startPosition.dy;
    _posXTarget = startPosition.dx;
    _posYTarget = startPosition.dy;
    _posXVelocity = 0.0;
    _posYVelocity = 0.0;
    _posXSim = null;
    _posYSim = null;
    _setProgressTarget(1.0);
    _ensureTickerRunning();
    notifyListeners();
  }

  /// 指针移动时即时同步发光中心位置。
  void updatePosition(Offset nextPosition) {
    if (_disposed) return;
    _posX = nextPosition.dx;
    _posY = nextPosition.dy;
    _posXTarget = nextPosition.dx;
    _posYTarget = nextPosition.dy;
    _posXVelocity = 0.0;
    _posYVelocity = 0.0;
    _posXSim = null;
    _posYSim = null;
    notifyListeners();
  }

  /// 指针抬起或取消时平滑淡出高光并将中心位置回弹至起点。
  void release() {
    if (_disposed) return;
    _setProgressTarget(0.0);
    _animatePositionTo(_startPosition);
    _ensureTickerRunning();
  }

  /// 在指定画布与尺寸区域内绘制交互式径向发光高光。
  ///
  /// 若传入 [overridePosition]，则优先使用该坐标作为发光中心。
  void paint(
    Canvas canvas,
    Size size, {
    Offset? overridePosition,
  }) {
    final progress = pressProgress;
    if (progress <= 0.0 || size.isEmpty) {
      return;
    }

    final rect = Offset.zero & size;
    final center = overridePosition ?? position;
    final shader = InteractiveHighlightShader.create(
      InteractiveHighlightShaderParams(
        size: size,
        color: const ui.Color(0xFFFFFFFF).withValues(alpha: 0.15 * progress),
        radius: size.shortestSide * 1.5,
        position: center,
      ),
    );

    if (shader != null) {
      canvas.drawRect(
        rect,
        Paint()
          ..color =
              const ui.Color(0xFFFFFFFF).withValues(alpha: 0.08 * progress)
          ..blendMode = BlendMode.plus,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = shader
          ..blendMode = BlendMode.plus,
      );
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..color =
              const ui.Color(0xFFFFFFFF).withValues(alpha: 0.25 * progress)
          ..blendMode = BlendMode.plus,
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}
