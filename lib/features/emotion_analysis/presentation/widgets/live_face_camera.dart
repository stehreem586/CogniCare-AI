import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../services/camera_frame_encoder.dart';
import '../../services/live_face_controller.dart';

/// True where the live camera is supported (camera plugin platforms).
bool get liveCameraSupported =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Live front-camera view that reads facial expressions as the patient
/// looks at it (Module 2, FE-1).
///
/// Opening this widget starts the camera and the [controller] loop; removing
/// it stops both. Frames are only kept in memory for the check-in.
class LiveFaceCamera extends StatefulWidget {
  const LiveFaceCamera({super.key, required this.controller, this.height = 380});

  final LiveFaceController controller;
  final double height;

  @override
  State<LiveFaceCamera> createState() => _LiveFaceCameraState();
}

class _LiveFaceCameraState extends State<LiveFaceCamera>
    with WidgetsBindingObserver {
  CameraController? _camera;
  _CameraFrameSource? _source;
  String? _error;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onReading);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onReading);
    _stopCamera();
    super.dispose();
  }

  void _onReading() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Release the camera while the app is in the background.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_camera != null && mounted) setState(_stopCamera);
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    _starting = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _fail('No camera was found on this device.');
        return;
      }
      final description = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final camera = CameraController(
        description,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: kIsWeb
            ? null
            : defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      final source = _CameraFrameSource(camera, description);
      await source.begin();
      if (!mounted) {
        // Closed while the camera was starting: release it now, or it would
        // stay on with nothing showing it.
        source.end();
        try {
          if (camera.value.isStreamingImages) await camera.stopImageStream();
        } catch (_) {}
        await camera.dispose();
        return;
      }
      setState(() {
        _camera = camera;
        _source = source;
        _error = null;
      });
      unawaited(widget.controller.start(source));
    } on CameraException catch (e) {
      _fail(
        e.code.contains('Access') || e.code.contains('ermission')
            ? 'Please allow the camera so I can see your expression.'
            : 'The camera could not be started.',
      );
    } catch (_) {
      _fail('The camera could not be started.');
    } finally {
      _starting = false;
    }
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  void _stopCamera() {
    widget.controller.stop();
    final camera = _camera;
    final source = _source;
    _camera = null;
    _source = null;
    source?.end();
    if (camera != null) {
      () async {
        try {
          if (camera.value.isStreamingImages) await camera.stopImageStream();
        } catch (_) {}
        await camera.dispose();
      }();
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    if (_error != null) {
      return _Message(icon: Icons.no_photography_rounded, text: _error!);
    }
    if (camera == null || !camera.value.isInitialized) {
      return SizedBox(
        height: widget.height,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final c = widget.controller;
    final reading = c.lastReading;
    final showBox =
        !kIsWeb &&
        reading != null &&
        reading.faceFound &&
        reading.faceBox != null &&
        reading.rotation == 0;
    final mirror = camera.description.lensDirection == CameraLensDirection.front;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.height),
            child: Center(
              child: AspectRatio(
                aspectRatio: 1 / camera.value.aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CameraPreview(camera),
                    if (showBox)
                      CustomPaint(
                        painter: _FaceBoxPainter(
                          box: reading.faceBox!,
                          mirror: mirror,
                          color: c.state?.color ?? Colors.white,
                        ),
                      ),
                    Positioned(
                      left: 10,
                      right: 10,
                      top: 10,
                      child: _LiveChip(controller: c),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _StatusLine(controller: c),
      ],
    );
  }
}

/// Captures frames: the image stream on Android/iOS (no shutter, low
/// latency), still pictures on the web.
class _CameraFrameSource extends FaceFrameSource {
  _CameraFrameSource(this.camera, CameraDescription description)
    : _rotation = uprightRotation(
        defaultTargetPlatform == TargetPlatform.android
            ? description.sensorOrientation
            : 0,
      );

  final CameraController camera;
  final CameraFrameEncoder _encoder = const CameraFrameEncoder();
  int _rotation;
  Completer<Uint8List?>? _waiting;
  bool _busy = false;
  bool _ended = false;

  bool get _streams => !kIsWeb && camera.supportsImageStreaming();

  Future<void> begin() async {
    if (_streams) await camera.startImageStream(_onImage);
  }

  void end() {
    _ended = true;
    _waiting?.complete(null);
    _waiting = null;
  }

  void _onImage(CameraImage image) {
    final waiting = _waiting;
    if (waiting == null || _busy || _ended) return;
    _waiting = null;
    _busy = true;
    _encoder
        .encode(RawCameraFrame.fromCameraImage(image, _rotation))
        .then(waiting.complete, onError: (_) => waiting.complete(null))
        .whenComplete(() => _busy = false);
  }

  @override
  Future<Uint8List?> nextFrame() async {
    if (_ended) return null;
    if (!_streams) {
      final file = await camera.takePicture();
      return file.readAsBytes();
    }
    final completer = Completer<Uint8List?>();
    _waiting = completer;
    return completer.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        if (identical(_waiting, completer)) _waiting = null;
        return null;
      },
    );
  }

  @override
  void correctRotation(int degrees) {
    // The service turned the frame [degrees] counter-clockwise to find the
    // face; turn later frames that much more before sending them.
    _rotation = (_rotation + 360 - degrees % 360) % 360;
  }
}

class _FaceBoxPainter extends CustomPainter {
  _FaceBoxPainter({required this.box, required this.mirror, required this.color});

  final Rect box;
  final bool mirror;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final left = mirror ? 1 - box.left - box.width : box.left;
    final rect = Rect.fromLTWH(
      left * size.width,
      box.top * size.height,
      box.width * size.width,
      box.height * size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FaceBoxPainter old) =>
      old.box != box || old.mirror != mirror || old.color != color;
}

class _LiveChip extends StatelessWidget {
  const _LiveChip({required this.controller});
  final LiveFaceController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final text = switch (controller.status) {
      LiveFaceStatus.idle || LiveFaceStatus.starting => 'Looking for your face…',
      LiveFaceStatus.offline => 'Not connected',
      LiveFaceStatus.noFace when state == null => 'Looking for your face…',
      _ when state != null =>
        '${state.emoji}  ${state.label}  ·  ${percent(controller.stateProbability)}%',
      _ => 'Looking for your face…',
    };
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        key: const ValueKey('live-emotion-chip'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.controller});
  final LiveFaceController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ready = c.isReady;
    final progress = (c.goodFrames / c.framesNeeded).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              ready ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
              color: ready ? AppColors.brandTeal : AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ready
                    ? 'I can see your expression. Keep looking for a moment, or tap "Check my mood".'
                    : 'Look at the screen for a few seconds…',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        if (!ready) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: progress, minHeight: 8),
          ),
        ],
        if (c.message != null) ...[
          const SizedBox(height: 8),
          Text(
            c.message!,
            key: const ValueKey('live-face-hint'),
            style: const TextStyle(fontSize: 16, color: AppColors.warningDark),
          ),
        ],
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.errorLight,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.errorDark),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, color: AppColors.errorDark),
          ),
        ),
      ],
    ),
  );
}
