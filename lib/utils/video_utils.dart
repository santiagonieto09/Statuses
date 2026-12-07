class VideoUtils {
  const VideoUtils._();

  /// Relación de aspecto (ancho / alto) que debe ocupar un video en pantalla.
  ///
  /// `VideoPlayerValue.aspectRatio` devuelve `size.width / size.height` sin
  /// tener en cuenta `rotationCorrection`, pero `VideoPlayer` sí rota la
  /// textura (`RotatedBox`). Cuando el decodificador no aplica la rotación del
  /// contenedor, el tamaño reportado es el crudo del frame: para un video
  /// rotado 90°/270° hay que invertir la relación para que la caja calculada
  /// coincida con la imagen ya rotada. Si no, el video se encoge al pasar del
  /// thumbnail (correctamente orientado) al reproductor.
  static double effectiveAspectRatio({
    required double width,
    required double height,
    int rotationCorrection = 0,
  }) {
    if (width <= 0 || height <= 0) return 1.0;
    final rotated = rotationCorrection % 180 != 0;
    return rotated ? height / width : width / height;
  }
}
