class VideoUtils {
  const VideoUtils._();

  /// Relación de aspecto (ancho / alto) que debe ocupar un video en pantalla.
  ///
  /// [VideoPlayerValue.aspectRatio] devuelve `size.width / size.height` sin
  /// tener en cuenta `rotationCorrection`, pero [VideoPlayer] sí rota la
  /// textura (`RotatedBox`). Cuando el decodificador no aplica la rotación del
  /// contenedor, el tamaño reportado es el crudo del frame: para un video
  /// rotado 90°/270° hay que invertir la relación para que la caja calculada
  /// coincida con la imagen ya rotada.
  static double effectiveAspectRatio({
    required double width,
    required double height,
    int rotationCorrection = 0,
  }) {
    if (width <= 0 || height <= 0) return 1.0;
    final rotated = rotationCorrection % 180 != 0;
    return rotated ? height / width : width / height;
  }

  /// Resuelve el aspecto final de la caja del reproductor.
  ///
  /// Se prioriza el aspecto de la miniatura porque `MediaMetadataRetriever` sí
  /// aplica la rotación del contenedor. El tamaño que reporta `video_player`
  /// puede ser el crudo (p. ej. 1024x576 para un video que se ve como
  /// 576x1024) cuando la superficie de render ya rotó la textura, lo que hacía
  /// que la caja del reproductor fuera apaisada y el video se encogiera al
  /// reemplazar el thumbnail.
  ///
  /// Si no hay miniatura disponible se usa el tamaño del controlador como
  /// respaldo, considerando `rotationCorrection`.
  static double resolveAspectRatio({
    double? thumbnailAspectRatio,
    required double width,
    required double height,
    int rotationCorrection = 0,
    double fallback = 16 / 9,
  }) {
    if (thumbnailAspectRatio != null &&
        thumbnailAspectRatio.isFinite &&
        thumbnailAspectRatio > 0) {
      return thumbnailAspectRatio;
    }
    if (width <= 0 || height <= 0) return fallback;
    return effectiveAspectRatio(
      width: width,
      height: height,
      rotationCorrection: rotationCorrection,
    );
  }
}
