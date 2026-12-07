import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/utils/video_utils.dart';

void main() {
  group('VideoUtils.effectiveAspectRatio', () {
    test('usa ancho/alto cuando no hay rotación', () {
      expect(
        VideoUtils.effectiveAspectRatio(width: 720, height: 1280),
        closeTo(0.5625, 1e-9),
      );
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 720,
          height: 1280,
          rotationCorrection: 0,
        ),
        closeTo(0.5625, 1e-9),
      );
    });

    test('invierte la relación con rotación de 90° o 270°', () {
      // Frame crudo 1280x720 con rotación 90° se muestra como 720x1280.
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 1280,
          height: 720,
          rotationCorrection: 90,
        ),
        closeTo(0.5625, 1e-9),
      );
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 1024,
          height: 576,
          rotationCorrection: 270,
        ),
        closeTo(0.5625, 1e-9),
      );
    });

    test('no invierte la relación con rotación de 180°', () {
      expect(
        VideoUtils.effectiveAspectRatio(
          width: 1280,
          height: 720,
          rotationCorrection: 180,
        ),
        closeTo(1.7777777, 1e-6),
      );
    });

    test('devuelve 1.0 cuando el tamaño todavía no es válido', () {
      expect(
        VideoUtils.effectiveAspectRatio(width: 0, height: 0),
        1.0,
      );
      expect(
        VideoUtils.effectiveAspectRatio(width: 0, height: 720),
        1.0,
      );
    });
  });

  group('VideoUtils.resolveAspectRatio', () {
    test('prioriza el aspecto de la miniatura sobre el del controlador', () {
      // El controlador reporta 1024x576 (crudo) con rotación 0, pero la
      // miniatura ya viene rotada como 300x533.
      expect(
        VideoUtils.resolveAspectRatio(
          thumbnailAspectRatio: 300 / 533,
          width: 1024,
          height: 576,
          rotationCorrection: 0,
        ),
        closeTo(300 / 533, 1e-9),
      );
    });

    test('usa el tamaño del controlador si no hay miniatura', () {
      expect(
        VideoUtils.resolveAspectRatio(
          width: 1280,
          height: 720,
          rotationCorrection: 90,
        ),
        closeTo(0.5625, 1e-9),
      );
    });

    test('usa el aspecto por defecto si tampoco hay tamaño válido', () {
      expect(
        VideoUtils.resolveAspectRatio(width: 0, height: 0),
        closeTo(16 / 9, 1e-9),
      );
    });

    test('ignora un aspecto de miniatura inválido', () {
      expect(
        VideoUtils.resolveAspectRatio(
          thumbnailAspectRatio: 0,
          width: 1280,
          height: 720,
        ),
        closeTo(1280 / 720, 1e-9),
      );
      expect(
        VideoUtils.resolveAspectRatio(
          thumbnailAspectRatio: double.nan,
          width: 1280,
          height: 720,
        ),
        closeTo(1280 / 720, 1e-9),
      );
    });
  });
}
