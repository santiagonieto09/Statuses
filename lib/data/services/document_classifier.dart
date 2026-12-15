import 'dart:convert';
import 'dart:io';

import 'package:statuses/data/models/document_entry.dart';

class DocumentClassifier {
  DocumentClassifier._();

  static const _textExtensions = {
    '.doc',
    '.docx',
    '.odt',
    '.rtf',
    '.txt',
    '.md',
    '.csv',
  };
  static const _spreadsheetExtensions = {
    '.xls',
    '.xlsx',
    '.ods',
  };
  static const _presentationExtensions = {
    '.ppt',
    '.pptx',
    '.odp',
  };
  static const _imageExtensions = {
    '.bmp',
    '.gif',
    '.heic',
    '.heif',
    '.jpeg',
    '.jpg',
    '.png',
    '.tif',
    '.tiff',
    '.webp',
  };
  static const _videoExtensions = {
    '.3gp',
    '.avi',
    '.mkv',
    '.mov',
    '.mp4',
    '.mpeg',
    '.mpg',
    '.webm',
  };
  static const _audioExtensions = {
    '.aac',
    '.aiff',
    '.flac',
    '.m4a',
    '.mp3',
    '.oga',
    '.ogg',
    '.opus',
    '.wav',
    '.wma',
  };
  static const _archiveExtensions = {
    '.7z',
    '.bz2',
    '.gz',
    '.rar',
    '.tar',
    '.tgz',
    '.xz',
    '.zip',
    '.zst',
  };

  static DocumentEntry inspectFile(File file) {
    final stat = file.statSync();
    final name = file.uri.pathSegments.last;
    final extension = _extensionOf(name);
    final header = _readHeader(file);
    final category = _classify(extension, header);
    return DocumentEntry(
      filePath: file.path,
      fileName: name,
      extension: extension,
      fileSize: stat.size,
      lastModified: stat.modified,
      category: category,
      mimeType: _mimeType(extension, category),
    );
  }

  static DocumentCategory _classify(String extension, List<int> header) {
    if (_startsWith(header, [0x25, 0x50, 0x44, 0x46, 0x2d])) {
      return DocumentCategory.pdf;
    }
    if (_isImage(header)) return DocumentCategory.image;
    if (_isAudio(header)) return DocumentCategory.audio;
    if (_isVideo(header, extension)) return DocumentCategory.video;
    if (_isZip(header)) {
      return _officeCategory(extension) ?? DocumentCategory.archive;
    }
    if (_isCompoundFile(header)) {
      return _officeCategory(extension) ?? DocumentCategory.other;
    }
    if (_startsWith(header, [0x52, 0x61, 0x72, 0x21])) {
      return DocumentCategory.archive;
    }
    if (_startsWith(header, [0x37, 0x7a, 0xbc, 0xaf, 0x27, 0x1c])) {
      return DocumentCategory.archive;
    }
    return _categoryForExtension(extension);
  }

  static DocumentCategory _categoryForExtension(String extension) {
    if (extension == '.pdf') return DocumentCategory.pdf;
    if (_textExtensions.contains(extension)) return DocumentCategory.text;
    if (_spreadsheetExtensions.contains(extension)) {
      return DocumentCategory.spreadsheet;
    }
    if (_presentationExtensions.contains(extension)) {
      return DocumentCategory.presentation;
    }
    if (_imageExtensions.contains(extension)) return DocumentCategory.image;
    if (_videoExtensions.contains(extension)) return DocumentCategory.video;
    if (_audioExtensions.contains(extension)) return DocumentCategory.audio;
    if (_archiveExtensions.contains(extension)) return DocumentCategory.archive;
    return DocumentCategory.other;
  }

  static DocumentCategory? _officeCategory(String extension) {
    if (_textExtensions.contains(extension)) return DocumentCategory.text;
    if (_spreadsheetExtensions.contains(extension)) {
      return DocumentCategory.spreadsheet;
    }
    if (_presentationExtensions.contains(extension)) {
      return DocumentCategory.presentation;
    }
    return null;
  }

  static String _mimeType(String extension, DocumentCategory category) {
    switch (extension) {
      case '.pdf':
        return 'application/pdf';
      case '.doc':
        return 'application/msword';
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case '.xls':
        return 'application/vnd.ms-excel';
      case '.xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case '.ppt':
        return 'application/vnd.ms-powerpoint';
      case '.pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case '.zip':
        return 'application/zip';
      case '.rar':
        return 'application/vnd.rar';
      case '.7z':
        return 'application/x-7z-compressed';
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.mp4':
        return 'video/mp4';
      case '.mkv':
        return 'video/x-matroska';
      case '.mp3':
        return 'audio/mpeg';
      case '.wav':
        return 'audio/wav';
      case '.txt':
        return 'text/plain';
      case '.csv':
        return 'text/csv';
    }
    return switch (category) {
      DocumentCategory.image => 'image/*',
      DocumentCategory.video => 'video/*',
      DocumentCategory.audio => 'audio/*',
      _ => 'application/octet-stream',
    };
  }

  static bool _isImage(List<int> bytes) =>
      _startsWith(bytes, [0xff, 0xd8, 0xff]) ||
      _startsWith(bytes, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) ||
      _startsWith(bytes, [0x47, 0x49, 0x46, 0x38]) ||
      (_startsWith(bytes, [0x52, 0x49, 0x46, 0x46]) &&
          bytes.length >= 12 &&
          ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP') ||
      (_startsWith(bytes, [0x42, 0x4d]));

  static bool _isAudio(List<int> bytes) =>
      _startsWith(bytes, [0x49, 0x44, 0x33]) ||
      _startsWith(bytes, [0x4f, 0x67, 0x67, 0x53]) ||
      _startsWith(bytes, [0x66, 0x4c, 0x61, 0x43]) ||
      (_startsWith(bytes, [0x52, 0x49, 0x46, 0x46]) &&
          bytes.length >= 12 &&
          ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WAVE');

  static bool _isVideo(List<int> bytes, String extension) {
    if (extension == '.mkv' || extension == '.webm') {
      return _startsWith(bytes, [0x1a, 0x45, 0xdf, 0xa3]);
    }
    if (bytes.length >= 12 &&
        ascii.decode(bytes.sublist(4, 8), allowInvalid: true) == 'ftyp') {
      return !_audioExtensions.contains(extension);
    }
    return false;
  }

  static bool _isZip(List<int> bytes) =>
      _startsWith(bytes, [0x50, 0x4b, 0x03, 0x04]) ||
      _startsWith(bytes, [0x50, 0x4b, 0x05, 0x06]) ||
      _startsWith(bytes, [0x50, 0x4b, 0x07, 0x08]);

  static bool _isCompoundFile(List<int> bytes) => _startsWith(bytes, [
        0xd0,
        0xcf,
        0x11,
        0xe0,
        0xa1,
        0xb1,
        0x1a,
        0xe1,
      ]);

  static List<int> _readHeader(File file) {
    final handle = file.openSync(mode: FileMode.read);
    try {
      return handle.readSync(4096);
    } finally {
      handle.closeSync();
    }
  }

  static bool _startsWith(List<int> bytes, List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var index = 0; index < signature.length; index++) {
      if (bytes[index] != signature[index]) return false;
    }
    return true;
  }

  static String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot).toLowerCase();
  }
}
