import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/utils/file_utils.dart';

enum DocumentCategory {
  pdf,
  text,
  spreadsheet,
  presentation,
  image,
  video,
  audio,
  archive,
  other,
}

class DocumentEntry {
  const DocumentEntry({
    required this.filePath,
    required this.fileName,
    required this.extension,
    required this.fileSize,
    required this.lastModified,
    required this.category,
    required this.mimeType,
  });

  final String filePath;
  final String fileName;
  final String extension;
  final int fileSize;
  final DateTime lastModified;
  final DocumentCategory category;
  final String mimeType;

  Map<String, Object?> toCacheJson() => {
        'filePath': filePath,
        'fileName': fileName,
        'extension': extension,
        'fileSize': fileSize,
        'lastModified': lastModified.millisecondsSinceEpoch,
        'category': category.name,
        'mimeType': mimeType,
      };

  factory DocumentEntry.fromCacheJson(Map<String, dynamic> json) {
    final filePath = json['filePath'];
    final fileName = json['fileName'];
    final extension = json['extension'];
    final fileSize = json['fileSize'];
    final lastModified = json['lastModified'];
    final categoryName = json['category'];
    final mimeType = json['mimeType'];

    if (filePath is! String ||
        fileName is! String ||
        extension is! String ||
        fileSize is! int ||
        lastModified is! int ||
        categoryName is! String ||
        mimeType is! String) {
      throw const FormatException('Invalid document metadata cache entry.');
    }

    final category = _enumValue(DocumentCategory.values, categoryName);
    if (category == null) {
      throw const FormatException('Unknown document metadata cache value.');
    }

    return DocumentEntry(
      filePath: filePath,
      fileName: fileName,
      extension: extension,
      fileSize: fileSize,
      lastModified: DateTime.fromMillisecondsSinceEpoch(lastModified),
      category: category,
      mimeType: mimeType,
    );
  }

  StatusFile toStatusFile() {
    final mediaType = switch (category) {
      DocumentCategory.image => MediaType.image,
      DocumentCategory.video => MediaType.video,
      _ => MediaType.unknown,
    };
    return StatusFile(
      filePath: filePath,
      fileName: fileName,
      extension: extension,
      fileSize: fileSize,
      lastModified: lastModified,
      mediaType: mediaType,
    );
  }
}

T? _enumValue<T extends Enum>(List<T> values, String name) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
