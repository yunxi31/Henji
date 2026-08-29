import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// 插图处理工具（PRD 2.3.4）：
/// 客户端压缩 → Base64 嵌入 Quill Delta 文档流。
///
/// 规范：长边 ≤ 1080px，JPEG 质量 80%，单张体积约 100KB~300KB，
/// 保障大文档（10+ 图）加载 ≤ 300ms 与列表 60fps 滑动。
class ImageEncoder {
  ImageEncoder._();

  static const int maxLongEdge = 1080;
  static const int jpegQuality = 80;

  /// 从文件路径压缩并转 Base64（`data:image/jpeg;base64,...`）。
  Future<String> compressFileToBase64(String filePath) async {
    final target = await _computeTargetSizeFromFile(filePath);
    final bytes = await FlutterImageCompress.compressWithFile(
      filePath,
      minWidth: target.$1,
      minHeight: target.$2,
      quality: jpegQuality,
      format: CompressFormat.jpeg,
    );
    if (bytes == null) {
      throw StateError('图片压缩失败: $filePath');
    }
    return encodeBytesToDataUrl(bytes);
  }

  /// 从字节流压缩并转 Base64（相册 picker 的 XFile 可直接读 bytes）。
  Future<String> compressBytesToBase64(Uint8List raw) async {
    final target = await _computeTargetSizeFromBytes(raw);
    final bytes = await FlutterImageCompress.compressWithList(
      raw,
      minWidth: target.$1,
      minHeight: target.$2,
      quality: jpegQuality,
      format: CompressFormat.jpeg,
    );
    return encodeBytesToDataUrl(bytes);
  }

  /// 统一 dataURL 封装，供 Quill 图片 embed 直接消费。
  String encodeBytesToDataUrl(List<int> bytes) =>
      'data:image/jpeg;base64,${base64Encode(bytes)}';

  /// 解析 Delta 中的 dataURL 为字节（导出 Markdown/HTML 时还原图片用）。
  Uint8List? decodeDataUrl(String dataUrl) {
    const marker = 'base64,';
    final index = dataUrl.indexOf(marker);
    if (index < 0) return null;
    try {
      return base64Decode(dataUrl.substring(index + marker.length));
    } on FormatException {
      return null;
    }
  }

  Future<(int, int)> _computeTargetSizeFromFile(String path) async {
    final bytes = await ui.ImmutableBuffer.fromFilePath(path);
    final descriptor = await ui.ImageDescriptor.encodedBuffer(bytes);
    return _scale(descriptor.width, descriptor.height);
  }

  Future<(int, int)> _computeTargetSizeFromBytes(Uint8List raw) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(raw);
    final descriptor = await ui.ImageDescriptor.encodedBuffer(buffer);
    return _scale(descriptor.width, descriptor.height);
  }

  /// 等比缩放，保证长边 ≤ [maxLongEdge]（已小于则保持原尺寸）。
  (int, int) _scale(int width, int height) {
    final longEdge = width > height ? width : height;
    if (longEdge <= maxLongEdge || longEdge == 0) return (width, height);
    final ratio = maxLongEdge / longEdge;
    return ((width * ratio).round(), (height * ratio).round());
  }
}
