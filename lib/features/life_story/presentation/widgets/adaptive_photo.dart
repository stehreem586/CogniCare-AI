import 'dart:ui';

import 'package:flutter/material.dart';

import 'memory_illustration.dart';

/// Shows a real photo completely (never cropped) on top of a blurred copy of
/// itself, so portrait and landscape photos of any size fit the frame and look
/// good. Illustrated presets fill the frame as before.
class AdaptivePhoto extends StatelessWidget {
  const AdaptivePhoto({
    super.key,
    this.illustrationKey,
    this.localImagePath,
    this.photoBase64,
    this.photoUrl,
    this.height = 240,
    this.borderRadius = 22,
  });

  final String? illustrationKey;
  final String? localImagePath;
  final String? photoBase64;
  final String? photoUrl;
  final double height;
  final double borderRadius;

  bool get _hasRealPhoto =>
      (localImagePath?.isNotEmpty ?? false) ||
      (photoBase64?.isNotEmpty ?? false) ||
      (photoUrl?.isNotEmpty ?? false);

  Widget _image(BoxFit fit) => MemoryIllustration(
    illustrationKey: illustrationKey,
    localImagePath: localImagePath,
    photoBase64: photoBase64,
    photoUrl: photoUrl,
    fit: fit,
  );

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: !_hasRealPhoto
            ? _image(BoxFit.cover)
            : Stack(
                fit: StackFit.expand,
                children: [
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: _image(BoxFit.cover),
                  ),
                  Container(color: Colors.black.withValues(alpha: 0.18)),
                  _image(BoxFit.contain),
                ],
              ),
      ),
    );
  }
}
