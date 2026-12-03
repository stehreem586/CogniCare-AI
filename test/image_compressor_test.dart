import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:cognicare_ai/core/utils/image_compressor.dart';

void main() {
  test('large photo is resized and compressed under the size limit', () async {
    final source = img.Image(width: 2400, height: 1600);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, (x * 255) ~/ source.width,
            (y * 255) ~/ source.height, ((x + y) * 255) ~/ 4000);
      }
    }
    final original = img.encodePng(source);

    final result = await ImageCompressor.compressMemoryPhoto(original);

    expect(result.bytes, lessThanOrEqualTo(180 * 1024));
    expect(result.bytes, lessThan(original.length));
    expect(result.width, lessThanOrEqualTo(1024));
    expect(result.height, lessThanOrEqualTo(1024));
    final decoded = img.decodeImage(base64Decode(result.base64));
    expect(decoded, isNotNull);
  });

  test('profile photo is small', () async {
    final source = img.Image(width: 1200, height: 1200);
    img.fill(source, color: img.ColorRgb8(30, 120, 200));
    final result = await ImageCompressor.compressProfilePhoto(
      img.encodePng(source),
    );
    expect(result.bytes, lessThanOrEqualTo(60 * 1024));
    expect(result.width, lessThanOrEqualTo(400));
  });

  test('invalid data throws a FormatException', () async {
    expect(
      ImageCompressor.compress(base64Decode('AAAA')),
      throwsA(isA<FormatException>()),
    );
  });
}
