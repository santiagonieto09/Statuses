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
