import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// Renders the photo uploaded for a memory (file, base64 or URL), or a
/// plain "no photo" placeholder when there is none.
class MemoryIllustration extends StatelessWidget {
  final String? illustrationKey;
  final String? localImagePath;
  final String? photoBase64;
  final String? photoUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  static final Map<String, Uint8List> _bytesCache = {};

  static Uint8List _decode(String data) {
    final cached = _bytesCache[data];
    if (cached != null) return cached;
    if (_bytesCache.length >= 40) _bytesCache.remove(_bytesCache.keys.first);
    return _bytesCache[data] = base64Decode(data);
  }

  const MemoryIllustration({
    super.key,
    this.illustrationKey,
    this.localImagePath,
    this.photoBase64,
    this.photoUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    Widget child;

    // 1. Local Image Path if exists
    if (localImagePath != null && localImagePath!.isNotEmpty) {
      if (kIsWeb) {
        child = Image.network(
          localImagePath!,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallbackIllustration(),
        );
      } else {
        final file = File(localImagePath!);
        if (file.existsSync()) {
          child = Image.file(
            file,
            fit: fit,
            width: width,
            height: height,
            errorBuilder: (context, error, stackTrace) =>
                _buildFallbackIllustration(),
          );
        } else {
          child = _buildFallbackIllustration();
        }
      }
    }
    // 2. Base64 Photo
    else if (photoBase64 != null && photoBase64!.isNotEmpty) {
      try {
        final bytes = _decode(photoBase64!);
        child = Image.memory(
          bytes,
          gaplessPlayback: true,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (context, error, stackTrace) =>
              _buildFallbackIllustration(),
        );
      } catch (_) {
        child = _buildFallbackIllustration();
      }
    }
    // 3. Network URL
    else if (photoUrl != null && photoUrl!.isNotEmpty) {
      child = Image.network(
        photoUrl!,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) =>
            _buildFallbackIllustration(),
      );
    }
    // 4. Illustrated scene preset from the designs
    else {
      child = _buildFallbackIllustration();
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: SizedBox(width: width, height: height, child: child),
      );
    }

    return SizedBox(width: width, height: height, child: child);
  }

  /// No photo (or it failed to load): a calm placeholder, never a made-up
  /// picture. Memories show only photos the caregiver uploaded.
  Widget _buildFallbackIllustration() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final iconSize = (side.isFinite ? side * 0.32 : 40.0).clamp(20.0, 56.0);
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primaryLight, AppColors.successLight],
            ),
          ),
          child: SizedBox(
            width: width ?? double.infinity,
            height: height ?? double.infinity,
            child: Center(
              child: Icon(
                Icons.photo_outlined,
                size: iconSize,
                color: AppColors.primary.withValues(alpha: 0.55),
              ),
            ),
          ),
        );
      },
    );
  }
}
