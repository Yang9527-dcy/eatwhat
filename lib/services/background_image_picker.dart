import 'package:flutter/services.dart';

class ImagePickException implements Exception {
  const ImagePickException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class BackgroundImagePicker {
  /// Returns a cached local image path, or null when the user cancelled.
  Future<String?> pick();
}

/// Bridges to MainActivity's photo picker (ActivityResultContracts.GetContent).
/// No storage permission is needed: Android grants access to the chosen URI.
class PlatformBackgroundImagePicker implements BackgroundImagePicker {
  const PlatformBackgroundImagePicker();

  static const MethodChannel _channel = MethodChannel('daily/image_picker');

  @override
  Future<String?> pick() async {
    try {
      return await _channel.invokeMethod<String>('pickImage');
    } on PlatformException catch (error) {
      throw ImagePickException(error.message ?? '打开相册失败，请再试一次');
    } on MissingPluginException {
      throw const ImagePickException('当前设备不支持从相册选择');
    }
  }
}
