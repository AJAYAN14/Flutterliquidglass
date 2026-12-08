import 'package:flutter/painting.dart';
import 'package:flutter_liquid_glass/flutter_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CornerRadii 与 RoundedRectMath', () {
    test('CornerRadii 钳制至最短边的一半并支持等比缩放', () {
      final radii = CornerRadii.fromBorderRadius(
        const BorderRadius.only(
          topLeft: Radius.circular(80.0),
          topRight: Radius.circular(12.0),
          bottomRight: Radius.circular(20.0),
          bottomLeft: Radius.circular(5.0),
        ),
        const Size(100.0, 60.0),
      );

      expect(radii.topLeft, 30.0);
      expect(radii.topRight, 12.0);
      expect(radii.bottomRight, 20.0);
      expect(radii.bottomLeft, 5.0);

      final physical = radii.scale(3.0);
      expect(physical.topLeft, 90.0);
      expect(physical.topRight, 36.0);
    });

    test('sdRoundedRect 中心为负值、边界为 0、外部为正值', () {
      const halfSize = Size(50.0, 30.0);
      const radius = 10.0;

      expect(
        RoundedRectMath.sdRoundedRect(Offset.zero, halfSize, radius),
        lessThan(0.0),
      );
      expect(
        RoundedRectMath.sdRoundedRect(const Offset(50.0, 0.0), halfSize, radius),
        closeTo(0.0, 1e-6),
      );
      expect(
        RoundedRectMath.sdRoundedRect(const Offset(60.0, 0.0), halfSize, radius),
        closeTo(10.0, 1e-6),
      );
    });

    test('circleMap 在边界处满足 0 -> 0 与 1 -> 1', () {
      expect(RoundedRectMath.circleMap(-0.5), closeTo(0.0, 1e-6));
      expect(RoundedRectMath.circleMap(0.0), closeTo(0.0, 1e-6));
      expect(RoundedRectMath.circleMap(1.0), closeTo(1.0, 1e-6));
      expect(RoundedRectMath.circleMap(1.5), closeTo(1.0, 1e-6));
    });
  });

  group('LensShaderParams 与色彩矩阵', () {
    test('toPhysicalUniformValues 按设备像素比换算且按色散开关输出槽位数', () {
      const baseParams = LensShaderParams(
        origin: Offset(10.0, 20.0),
        screenSize: Size(400.0, 800.0),
        rectSize: Size(200.0, 100.0),
        cornerRadii: CornerRadii.circular(20.0),
        refractionHeight: 16.0,
        refractionAmount: 24.0,
        devicePixelRatio: 2.0,
        enableDepthEffect: true,
        enableChromaticAberration: false,
      );

      final singleSampleValues = baseParams.toPhysicalUniformValues();
      expect(singleSampleValues.length, 14);
      expect(singleSampleValues[0], 20.0); // uOrigin.x
      expect(singleSampleValues[1], 40.0); // uOrigin.y
      expect(singleSampleValues[2], 400.0); // uRectSize.x
      expect(singleSampleValues[3], 200.0); // uRectSize.y
      expect(singleSampleValues[4], 40.0); // uCornerRadii.x
      expect(singleSampleValues[8], 32.0); // uRefractionHeight
      expect(singleSampleValues[9], -48.0); // uRefractionAmount（负值）
      expect(singleSampleValues[10], 1.0); // uDepthEffect
      expect(singleSampleValues[11], 800.0); // uScreenSize.x
      expect(singleSampleValues[12], 1600.0); // uScreenSize.y
      expect(singleSampleValues[13], 0.0); // uRotation

      const dispersionParams = LensShaderParams(
        screenSize: Size(400.0, 800.0),
        rectSize: Size(200.0, 100.0),
        cornerRadii: CornerRadii.circular(20.0),
        refractionHeight: 16.0,
        refractionAmount: 24.0,
        devicePixelRatio: 2.0,
        enableChromaticAberration: true,
        chromaticAberrationStrength: 1.25,
      );

      final dispersionValues = dispersionParams.toPhysicalUniformValues();
      expect(dispersionValues.length, 15);
      expect(dispersionValues[14], 1.25);
    });

    test('GlassColorControls 恒等矩阵与鲜艳增强矩阵维度正确', () {
      expect(GlassColorControls.identity.isEnabled, isFalse);
      expect(GlassColorControls.vibrancy.isEnabled, isTrue);

      final matrix = GlassColorControls.vibrancy.toColorMatrix();
      expect(matrix.length, 20);
      expect(matrix[18], 1.0);
    });

    test('配置类支持值相等比较与 copyWith', () {
      const a = GlassEffects.standard;
      final b = a.copyWith(blur: const GlassBlur(radius: 10.0));
      expect(a == b, isFalse);
      expect(b.blur.radius, 10.0);
      expect(b.blur.sigma, closeTo(5.0, 1e-6));
      expect(GlassBlur.none.sigma, 0.0);

      const s1 = GlassInnerShadow.standard;
      const s2 = GlassInnerShadow(radius: 40.0, offset: Offset(0.0, 40.0));
      final mid = GlassInnerShadow.lerp(s1, s2, 0.5);
      expect(mid.radius, closeTo(32.0, 1e-6));

      // 默认阴影偏移应自动随 radius 联动
      const autoInner = GlassInnerShadow(radius: 16.0);
      expect(autoInner.offset, const Offset(0.0, 16.0));
      const autoOuter = GlassShadow(radius: 18.0);
      expect(autoOuter.offset, const Offset(0.0, 3.0));
    });

    test('GlassBackdropTransform 矩阵将焦点映射至容器中心并按倍率放大', () {
      expect(GlassBackdropTransform.identity.isEnabled, isFalse);
      expect(
        GlassBackdropTransform.identity.toImageFilter(const Offset(64.0, 48.0)),
        isNull,
      );

      const transform = GlassBackdropTransform(
        scale: 1.5,
        focalPointOffset: Offset(0.0, 80.0),
      );
      expect(transform.isEnabled, isTrue);

      const center = Offset(200.0, 300.0);
      final matrix = transform.toMatrix(center);

      // 焦点（容器中心正下方 80dp）应精确映射回容器中心
      final focalPoint = center + transform.focalPointOffset;
      final mappedFocal = MatrixUtils.transformPoint(matrix, focalPoint);
      expect(mappedFocal.dx, closeTo(center.dx, 1e-6));
      expect(mappedFocal.dy, closeTo(center.dy, 1e-6));

      // 焦点周围偏移 (10, -6) 应被放大 1.5 倍至 (15, -9)
      const delta = Offset(10.0, -6.0);
      final mappedSample = MatrixUtils.transformPoint(
        matrix,
        focalPoint + delta,
      );
      expect(mappedSample.dx, closeTo(center.dx + 15.0, 1e-6));
      expect(mappedSample.dy, closeTo(center.dy - 9.0, 1e-6));

      final copied = transform.copyWith(scale: 2.0);
      expect(copied == transform, isFalse);
      expect(copied.scale, 2.0);
      expect(copied.focalPointOffset, const Offset(0.0, 80.0));
    });

    test('InteractiveHighlightShaderParams 正确执行预乘与坐标钳制', () {
      const params = InteractiveHighlightShaderParams(
        size: Size(200.0, 64.0),
        color: Color.fromRGBO(255, 255, 255, 0.15),
        radius: 96.0,
        position: Offset(260.0, -10.0),
      );

      final values = params.toUniformValues();
      expect(values.length, 9);
      expect(values[0], 200.0);
      expect(values[1], 64.0);
      expect(values[2], closeTo(0.15, 1e-3));
      expect(values[3], closeTo(0.15, 1e-3));
      expect(values[4], closeTo(0.15, 1e-3));
      expect(values[5], closeTo(0.15, 1e-3));
      expect(values[6], 96.0);
      expect(values[7], 200.0);
      expect(values[8], 0.0);
    });
  });
}
