import 'package:flutter/services.dart';

class DocumentActionService {
  static const _channel = MethodChannel('com.statuses.statuses/saf');

  Future<void> open(String filePath, {required String mimeType}) async {
    await _channel.invokeMethod<bool>(
      'openLocalDocument',
      {'path': filePath, 'mimeType': mimeType},
    );
  }
}
