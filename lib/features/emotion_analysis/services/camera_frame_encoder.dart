import 'dart:isolate';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;

/// Raw pixels of one camera frame, copied out of a [CameraImage] so they can
/// be sent to a background isolate.
class RawCameraFrame {
  const RawCameraFrame({
    required this.width,
    required this.height,
    required this.format,
    required this.planes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
    required this.rotation,
  });

  /// Copies what is needed from [image]. [rotation] is the clockwise turn
  /// (0, 90, 180, 270) that makes the frame upright.
  factory RawCameraFrame.fromCameraImage(CameraImage image, int rotation) =>
      RawCameraFrame(
        width: image.width,
        height: image.height,
        format: image.format.group,
        planes: [for (final p in image.planes) p.bytes],
        bytesPerRow: [for (final p in image.planes) p.bytesPerRow],
        bytesPerPixel: [for (final p in image.planes) p.bytesPerPixel ?? 1],
        rotation: rotation,
      );

  final int width;
  final int height;
  final ImageFormatGroup format;
  final List<Uint8List> planes;
  final List<int> bytesPerRow;
  final List<int> bytesPerPixel;
  final int rotation;
}

/// Converts live camera frames to small upright JPEGs for the emotion
/// service. Runs in a background isolate so the preview stays smooth.
class CameraFrameEncoder {
  const CameraFrameEncoder({this.maxSide = 640, this.quality = 85});

  /// Frames are downscaled so the longest side is at most this. 640 px keeps
  /// a face at arm's length well above the 64 px the service needs.
  final int maxSide;
  final int quality;

  Future<Uint8List?> encode(RawCameraFrame frame) {
    final maxSide = this.maxSide;
    final quality = this.quality;
    return Isolate.run(() => encodeSync(frame, maxSide: maxSide, quality: quality));
  }

  /// Synchronous version (used by [encode] and by tests).
  static Uint8List? encodeSync(
    RawCameraFrame frame, {
    int maxSide = 640,
    int quality = 85,
  }) {
    final rgb = switch (frame.format) {
      ImageFormatGroup.yuv420 || ImageFormatGroup.nv21 => _fromYuv(frame, maxSide),
      ImageFormatGroup.bgra8888 => _fromBgra(frame, maxSide),
      ImageFormatGroup.jpeg => img.decodeJpg(frame.planes.first),
      _ => null,
    };
    if (rgb == null) return null;
    final upright = frame.rotation % 360 == 0
        ? rgb
        : img.copyRotate(rgb, angle: frame.rotation % 360);
    return Uint8List.fromList(img.encodeJpg(upright, quality: quality));
  }

  static int _step(int width, int height, int maxSide) {
    var step = 1;
    while ((width > height ? width : height) ~/ step > maxSide) {
      step++;
    }
    return step;
  }

  static img.Image? _fromYuv(RawCameraFrame f, int maxSide) {
    if (f.planes.isEmpty) return null;
    final step = _step(f.width, f.height, maxSide);
    final outW = f.width ~/ step;
    final outH = f.height ~/ step;
    final out = img.Image(width: outW, height: outH);
    final y = f.planes[0];
    final yRow = f.bytesPerRow[0];

    // NV21 / single-plane: Y followed by interleaved V,U at half resolution.
    final interleaved = f.planes.length == 1;
    final Uint8List u;
    final Uint8List v;
    final int uvRow;
    final int uvPixel;
    int uOffset = 0;
    int vOffset = 0;
    if (interleaved) {
      u = y;
      v = y;
      uvRow = yRow;
      uvPixel = 2;
      vOffset = yRow * f.height;
      uOffset = vOffset + 1;
    } else {
      if (f.planes.length < 3) return null;
      u = f.planes[1];
      v = f.planes[2];
      uvRow = f.bytesPerRow[1];
      uvPixel = f.bytesPerPixel[1];
    }

    for (var oy = 0; oy < outH; oy++) {
      final sy = oy * step;
      final yBase = sy * yRow;
      final uvBase = (sy >> 1) * uvRow;
      for (var ox = 0; ox < outW; ox++) {
        final sx = ox * step;
        final yIndex = yBase + sx;
        final uvIndex = uvBase + (sx >> 1) * uvPixel;
        if (yIndex >= y.length ||
            uOffset + uvIndex >= u.length ||
            vOffset + uvIndex >= v.length) {
          continue;
        }
        final yy = y[yIndex];
        final uu = u[uOffset + uvIndex] - 128;
        final vv = v[vOffset + uvIndex] - 128;
        out.setPixelRgb(
          ox,
          oy,
          (yy + 1.402 * vv).round().clamp(0, 255),
          (yy - 0.344136 * uu - 0.714136 * vv).round().clamp(0, 255),
          (yy + 1.772 * uu).round().clamp(0, 255),
        );
      }
    }
    return out;
  }

  static img.Image? _fromBgra(RawCameraFrame f, int maxSide) {
    if (f.planes.isEmpty) return null;
    final step = _step(f.width, f.height, maxSide);
    final outW = f.width ~/ step;
    final outH = f.height ~/ step;
    final out = img.Image(width: outW, height: outH);
    final p = f.planes[0];
    final row = f.bytesPerRow[0];
    for (var oy = 0; oy < outH; oy++) {
      final base = oy * step * row;
      for (var ox = 0; ox < outW; ox++) {
        final i = base + ox * step * 4;
        if (i + 2 >= p.length) continue;
        out.setPixelRgb(ox, oy, p[i + 2], p[i + 1], p[i]);
      }
    }
    return out;
  }
}
