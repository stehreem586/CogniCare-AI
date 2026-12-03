import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// A compressed JPEG ready to be stored in Firestore as base64.
class CompressedImage {
  const CompressedImage({
    required this.base64,
    required this.bytes,
    required this.width,
    required this.height,
  });

  final String base64;
  final int bytes;
  final int width;
  final int height;

  String get sizeLabel => '${(bytes / 1024).round()} KB';
}

class _CompressRequest {
  const _CompressRequest(this.data, this.maxSide, this.maxBytes);
  final Uint8List data;
  final int maxSide;
  final int maxBytes;
}

/// Shrinks photos so they are small enough to store directly in Firestore
/// (documents are limited to 1 MiB) and cheap to download.
///
/// * Fixes phone-camera rotation.
/// * Resizes so the longest side is at most [maxSide] pixels.
/// * Re-encodes as JPEG, lowering quality (then size) until the file is at
///   most [maxBytes].
class ImageCompressor {
  ImageCompressor._();

  /// Memory photos: up to 1024 px and 180 KB.
  static Future<CompressedImage> compressMemoryPhoto(Uint8List original) =>
      compress(original, maxSide: 1024, maxBytes: 180 * 1024);

  /// Profile pictures: up to 400 px and 60 KB.
  static Future<CompressedImage> compressProfilePhoto(Uint8List original) =>
      compress(original, maxSide: 400, maxBytes: 60 * 1024);

  static Future<CompressedImage> compress(
    Uint8List original, {
    int maxSide = 1024,
    int maxBytes = 180 * 1024,
  }) {
    return compute(_compressSync, _CompressRequest(original, maxSide, maxBytes));
  }
}

CompressedImage _compressSync(_CompressRequest request) {
  final decoded = img.decodeImage(request.data);
  if (decoded == null) {
    throw const FormatException('This image format is not supported.');
  }

  var image = img.bakeOrientation(decoded);
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > request.maxSide) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: request.maxSide,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: request.maxSide,
            interpolation: img.Interpolation.average,
          );
  }

  var quality = 80;
  var bytes = img.encodeJpg(image, quality: quality);
  while (bytes.length > request.maxBytes && quality > 40) {
    quality -= 10;
    bytes = img.encodeJpg(image, quality: quality);
  }
  while (bytes.length > request.maxBytes && image.width > 240) {
    image = img.copyResize(
      image,
      width: (image.width * 0.8).round(),
      interpolation: img.Interpolation.average,
    );
    bytes = img.encodeJpg(image, quality: quality);
  }

  return CompressedImage(
    base64: base64Encode(bytes),
    bytes: bytes.length,
    width: image.width,
    height: image.height,
  );
}
