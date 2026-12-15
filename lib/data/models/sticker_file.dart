class StickerFile {
  final String filePath;
  final String fileName;
  final int fileSize;
  final DateTime lastModified;
  final bool isAnimated;
  final String contentHash;

  const StickerFile({
    required this.filePath,
    required this.fileName,
    required this.fileSize,
    required this.lastModified,
    required this.isAnimated,
    required this.contentHash,
  });

  Map<String, Object?> toCacheJson() => {
        'filePath': filePath,
        'fileName': fileName,
        'fileSize': fileSize,
        'lastModified': lastModified.millisecondsSinceEpoch,
        'isAnimated': isAnimated,
        'contentHash': contentHash,
      };

  factory StickerFile.fromCacheJson(Map<String, dynamic> json) {
    final filePath = json['filePath'];
    final fileName = json['fileName'];
    final fileSize = json['fileSize'];
    final lastModified = json['lastModified'];
    final isAnimated = json['isAnimated'];
    final contentHash = json['contentHash'];

    if (filePath is! String ||
        fileName is! String ||
        fileSize is! int ||
        lastModified is! int ||
        isAnimated is! bool ||
        contentHash is! String) {
      throw const FormatException('Invalid sticker metadata cache entry.');
    }

    return StickerFile(
      filePath: filePath,
      fileName: fileName,
      fileSize: fileSize,
      lastModified: DateTime.fromMillisecondsSinceEpoch(lastModified),
      isAnimated: isAnimated,
      contentHash: contentHash,
    );
  }

  String get fileNameWithoutExtension {
    final extensionIndex = fileName.lastIndexOf('.');
    return extensionIndex > 0
        ? fileName.substring(0, extensionIndex)
        : fileName;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StickerFile &&
          filePath == other.filePath &&
          fileSize == other.fileSize &&
          lastModified == other.lastModified &&
          isAnimated == other.isAnimated &&
          contentHash == other.contentHash;

  @override
  int get hashCode =>
      Object.hash(filePath, fileSize, lastModified, isAnimated, contentHash);
}
