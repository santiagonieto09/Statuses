import 'package:statuses/utils/file_utils.dart';

class StatusFile {
  final String filePath;
  final String fileName;
  final String extension;
  final int fileSize;
  final DateTime lastModified;
  final MediaType mediaType;

  StatusFile({
    required this.filePath,
    required this.fileName,
    required this.extension,
    required this.fileSize,
    required this.lastModified,
    required this.mediaType,
  });

  Map<String, Object?> toCacheJson() => {
        'filePath': filePath,
        'fileName': fileName,
        'extension': extension,
        'fileSize': fileSize,
        'lastModified': lastModified.millisecondsSinceEpoch,
        'mediaType': mediaType.name,
      };

  factory StatusFile.fromCacheJson(Map<String, dynamic> json) {
    final filePath = json['filePath'];
    final fileName = json['fileName'];
    final extension = json['extension'];
    final fileSize = json['fileSize'];
    final lastModified = json['lastModified'];
    final mediaTypeName = json['mediaType'];

    if (filePath is! String ||
        fileName is! String ||
        extension is! String ||
        fileSize is! int ||
        lastModified is! int ||
        mediaTypeName is! String) {
      throw const FormatException('Invalid status metadata cache entry.');
    }

    MediaType? mediaType;
    for (final candidate in MediaType.values) {
      if (candidate.name == mediaTypeName) {
        mediaType = candidate;
        break;
      }
    }
    if (mediaType == null) {
      throw const FormatException('Unknown media type in status cache.');
    }

    return StatusFile(
      filePath: filePath,
      fileName: fileName,
      extension: extension,
      fileSize: fileSize,
      lastModified: DateTime.fromMillisecondsSinceEpoch(lastModified),
      mediaType: mediaType,
    );
  }

  String get fileNameWithoutExtension => fileName.endsWith(extension)
      ? fileName.substring(0, fileName.length - extension.length)
      : fileName;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StatusFile &&
          runtimeType == other.runtimeType &&
          filePath == other.filePath &&
          lastModified == other.lastModified;

  @override
  int get hashCode => filePath.hashCode ^ lastModified.hashCode;
}
