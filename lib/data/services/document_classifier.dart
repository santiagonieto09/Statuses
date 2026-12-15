import 'dart:io';

import 'package:statuses/data/models/document_entry.dart';

class DocumentClassifier {
  DocumentClassifier._();

  static const _headerSize = 64;
  static const _pdfSignature = [0x25, 0x50, 0x44, 0x46, 0x2d];
  static const _pngSignature = [
    0x89,
    0x50,
    0x4e,
    0x47,
    0x0d,
    0x0a,
    0x1a,
    0x0a,
  ];
  static const _jpgSignature = [0xff, 0xd8, 0xff];
  static const _gifSignature = [0x47, 0x49, 0x46, 0x38];
  static const _bmpSignature = [0x42, 0x4d];
  static const _riffSignature = [0x52, 0x49, 0x46, 0x46];
  static const _id3Signature = [0x49, 0x44, 0x33];
  static const _oggSignature = [0x4f, 0x67, 0x67, 0x53];
  static const _flacSignature = [0x66, 0x4c, 0x61, 0x43];
  static const _mkvSignature = [0x1a, 0x45, 0xdf, 0xa3];
  static const _zipSignature = [0x50, 0x4b, 0x03, 0x04];
  static const _zipEmptySignature = [0x50, 0x4b, 0x05, 0x06];
  static const _zipSpannedSignature = [0x50, 0x4b, 0x07, 0x08];
  static const _compoundSignature = [
    0xd0,
    0xcf,
    0x11,
    0xe0,
    0xa1,
    0xb1,
    0x1a,
    0xe1,
  ];
  static const _rarSignature = [0x52, 0x61, 0x72, 0x21];
  static const _sevenZipSignature = [0x37, 0x7a, 0xbc, 0xaf, 0x27, 0x1c];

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

  static DocumentEntry inspectFile(File file, {FileStat? stat}) {
    final fileStat = stat ?? file.statSync();
    final name = file.uri.pathSegments.last;
    final extension = _extensionOf(name);
    final header = fileStat.size == 0 ? const <int>[] : _readHeader(file);
    final category = _classify(extension, header);
    return DocumentEntry(
      filePath: file.path,
      fileName: name,
      extension: extension,
      fileSize: fileStat.size,
      lastModified: fileStat.modified,
      category: category,
      mimeType: _mimeType(extension, category),
    );
  }

  static DocumentCategory _classify(String extension, List<int> header) {
    if (_startsWith(header, _pdfSignature)) {
      return DocumentCategory.pdf;
    }
    if (_isImage(header)) return DocumentCategory.image;
    if (_isAudio(header)) return DocumentCategory.audio;
    if (_isVideo(header, extension)) return DocumentCategory.video;
    if (_isZip(header)) {
      return _officeCategory(extension) ?? DocumentCategory.archive;
    }
    if (_startsWith(header, _compoundSignature)) {
      return _officeCategory(extension) ?? DocumentCategory.other;
    }
    if (_startsWith(header, _rarSignature)) {
      return DocumentCategory.archive;
    }
    if (_startsWith(header, _sevenZipSignature)) {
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
      _startsWith(bytes, _jpgSignature) ||
      _startsWith(bytes, _pngSignature) ||
      _startsWith(bytes, _gifSignature) ||
      (_startsWith(bytes, _riffSignature) && _matchesAscii(bytes, 8, 'WEBP')) ||
      _startsWith(bytes, _bmpSignature);

  static bool _isAudio(List<int> bytes) =>
      _startsWith(bytes, _id3Signature) ||
      _startsWith(bytes, _oggSignature) ||
      _startsWith(bytes, _flacSignature) ||
      (_startsWith(bytes, _riffSignature) && _matchesAscii(bytes, 8, 'WAVE'));

  static bool _isVideo(List<int> bytes, String extension) {
    if (extension == '.mkv' || extension == '.webm') {
      return _startsWith(bytes, _mkvSignature);
    }
    if (bytes.length >= 12 && _matchesAscii(bytes, 4, 'ftyp')) {
      return !_audioExtensions.contains(extension);
    }
    return false;
  }

  static bool _isZip(List<int> bytes) =>
      _startsWith(bytes, _zipSignature) ||
      _startsWith(bytes, _zipEmptySignature) ||
      _startsWith(bytes, _zipSpannedSignature);

  static List<int> _readHeader(File file) {
    final handle = file.openSync(mode: FileMode.read);
    try {
      return handle.readSync(_headerSize);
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

  static bool _matchesAscii(List<int> bytes, int offset, String text) {
    if (bytes.length < offset + text.length) return false;
    for (var index = 0; index < text.length; index++) {
      if (bytes[offset + index] != text.codeUnitAt(index)) return false;
    }
    return true;
  }

  static String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot).toLowerCase();
  }
}
