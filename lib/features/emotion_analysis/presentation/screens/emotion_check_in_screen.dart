import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/emotion_models.dart';
import '../../data/repositories/emotion_repository.dart';
import '../../services/emotion_analysis_service.dart';
import '../../services/emotion_trend_service.dart';
import '../../services/live_face_controller.dart';
import '../../services/voice_recorder.dart';
import '../widgets/emotion_widgets.dart';
import '../widgets/live_face_camera.dart';
import 'emotion_history_screen.dart';

/// Module 2: a mood check-in for the patient.
///
/// The patient may write, look at the live camera and/or record a short
/// voice note; any one is enough. The live camera reads the facial
/// expression continuously and the best frames of the last few seconds are
/// combined. The inputs are analysed and fused (FE-1..FE-4), a supportive
/// message is shown, and the result is saved to the emotion history (FE-5).
/// Camera frames and recordings are never stored.
class EmotionCheckInScreen extends StatefulWidget {
  const EmotionCheckInScreen({
    super.key,
    required this.patientId,
    this.patientName,
    this.analysisService,
    this.repository,
    this.recorderFactory,
    this.imagePicker,
    this.liveFaceController,
    this.useLiveCamera,
  });

  final String patientId;
  final String? patientName;
  final EmotionAnalysisService? analysisService;
  final EmotionRepository? repository;
  final VoiceRecorder Function()? recorderFactory;
  final ImagePicker? imagePicker;
  final LiveFaceController? liveFaceController;

  /// Overrides the platform check (tests). Null = live camera on Android,
  /// iOS and web; a photo elsewhere.
  final bool? useLiveCamera;

  @override
  State<EmotionCheckInScreen> createState() => _EmotionCheckInScreenState();
}

enum _SaveState { idle, saving, saved, failed }

class _EmotionCheckInScreenState extends State<EmotionCheckInScreen> {
  static const int maxRecordSeconds = 20;

  final _textController = TextEditingController();
  late final EmotionAnalysisService _service =
      widget.analysisService ?? EmotionAnalysisService();
  late final EmotionRepository _repository =
      widget.repository ?? FirestoreEmotionRepository();
  late final ImagePicker _picker = widget.imagePicker ?? ImagePicker();
  late final LiveFaceController _live =
      widget.liveFaceController ?? LiveFaceController();
  late final bool _liveCamera = widget.useLiveCamera ?? liveCameraSupported;
  VoiceRecorder? _recorder;

  /// Live camera open.
  bool _cameraOn = false;

  /// A photo, on devices without a live camera.
  Uint8List? _photoBytes;
  Uint8List? _audioBytes;
  bool _recording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  bool _analyzing = false;
  String? _error;
  EmotionAnalysisResult? _result;
  _SaveState _saveState = _SaveState.idle;

  @override
  void initState() {
    super.initState();
    _live.addListener(_onLive);
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _textController.dispose();
    _recorder?.dispose();
    _live.removeListener(_onLive);
    if (widget.liveFaceController == null) _live.dispose();
    super.dispose();
  }

  void _onLive() {
    if (mounted) setState(() {});
  }

  bool get _hasFace => _photoBytes != null || _live.goodFrames > 0;

  bool get _hasInput =>
      _textController.text.trim().isNotEmpty || _hasFace || _audioBytes != null;

  void _startCamera() {
    _live.reset();
    setState(() {
      _cameraOn = true;
      _error = null;
    });
  }

  void _stopCamera() => setState(() => _cameraOn = false);

  Future<void> _takePhoto() async {
    final useCamera =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    try {
      final file = await _picker.pickImage(
        source: useCamera ? ImageSource.camera : ImageSource.gallery,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 88,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _photoBytes = bytes;
        _error = null;
      });
    } catch (_) {
      setState(() => _error = 'The camera could not be opened.');
    }
  }

  Future<void> _toggleRecording() async {
    if (_recording) {
      await _stopRecording();
      return;
    }
    final recorder = _recorder ??=
        (widget.recorderFactory ?? WavVoiceRecorder.new)();
    try {
      if (!await recorder.hasPermission()) {
        setState(
          () => _error = 'Please allow the microphone to record your voice.',
        );
        return;
      }
      await recorder.start();
      setState(() {
        _recording = true;
        _recordSeconds = 0;
        _audioBytes = null;
        _error = null;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        setState(() => _recordSeconds++);
        if (_recordSeconds >= maxRecordSeconds) _stopRecording();
      });
    } catch (_) {
      setState(() => _error = 'The microphone could not be started.');
    }
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    _recordTimer = null;
    final recorder = _recorder;
    if (recorder == null) return;
    try {
      final bytes = await recorder.stop();
      if (!mounted) return;
      setState(() {
        _recording = false;
        _audioBytes = bytes;
        if (bytes == null) _error = 'Nothing was recorded. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recording = false;
        _error = 'The recording could not be saved.';
      });
    }
  }

  Future<void> _analyze() async {
    if (_recording) await _stopRecording();
    if (!mounted) return;
    if (!_hasInput) {
      setState(
        () => _error = _cameraOn
            ? 'Please look at the camera for a few seconds, so I can see your face.'
            : 'Please write a few words, show your face to the camera or record your voice.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    // The best frames of the last few seconds; the camera can close now.
    final frames = _photoBytes != null ? [_photoBytes!] : _live.bestFrames();
    setState(() {
      _cameraOn = false;
      _analyzing = true;
      _error = null;
    });
    try {
      final text = _textController.text.trim();
      final result = await _service.analyze(
        EmotionCheckInInput(
          text: text,
          faceFrames: frames,
          audioBytes: _audioBytes,
        ),
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _analyzing = false;
      });
      await _save(result, text);
    } on EmotionAnalysisException catch (e) {
      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  Future<void> _save(EmotionAnalysisResult result, String text) async {
    setState(() => _saveState = _SaveState.saving);
    try {
      await _repository.saveEntry(
        EmotionLogEntry.fromResult(
          patientId: widget.patientId,
          result: result,
          text: text,
        ),
      );
      if (mounted) setState(() => _saveState = _SaveState.saved);
    } catch (_) {
      if (mounted) setState(() => _saveState = _SaveState.failed);
    }
  }

  void _reset() {
    _live.reset();
    setState(() {
      _cameraOn = false;
      _textController.clear();
      _photoBytes = null;
      _audioBytes = null;
      _result = null;
      _error = null;
      _saveState = _SaveState.idle;
    });
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmotionHistoryScreen(
          patientId: widget.patientId,
          patientName: widget.patientName,
          repository: _repository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('How are you feeling?'),
      actions: [
        IconButton(
          tooltip: 'My mood history',
          icon: const Icon(Icons.insights_rounded),
          onPressed: _openHistory,
        ),
      ],
    ),
    body: SafeArea(
      child: _result == null ? _buildForm() : _buildResult(_result!),
    ),
  );

  Widget _buildForm() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      const Text(
        'Tell me how you feel in any way you like.\nOne is enough — two or three is even better.',
        style: TextStyle(
          fontSize: 18,
          height: 1.4,
          color: AppColors.textSecondary,
        ),
      ),
      const SizedBox(height: 18),
      EmotionSectionCard(
        icon: Icons.edit_note_rounded,
        title: 'Say it in words',
        child: TextField(
          key: const ValueKey('emotion-text-field'),
          controller: _textController,
          minLines: 2,
          maxLines: 5,
          maxLength: 1000,
          style: const TextStyle(fontSize: 19),
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Today I feel…',
            counterText: '',
          ),
        ),
      ),
      const SizedBox(height: 14),
      EmotionSectionCard(
        icon: Icons.face_retouching_natural_rounded,
        title: 'Show your face',
        subtitle: _liveCamera
            ? 'Look at the camera. I read your expression as you look.'
            : 'Face the camera in good light',
        accent: AppColors.brandTeal,
        child: _liveCamera ? _buildLiveFace() : _buildPhoto(),
      ),
      const SizedBox(height: 14),
      EmotionSectionCard(
        icon: Icons.mic_rounded,
        title: 'Speak to me',
        subtitle: 'Tell me about your day (up to $maxRecordSeconds seconds)',
        accent: const Color(0xFF9B6BD6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _bigButton(
              key: const ValueKey('emotion-record-button'),
              icon: _recording ? Icons.stop_rounded : Icons.mic_rounded,
              label: _recording
                  ? 'Stop  ·  ${_recordSeconds}s'
                  : (_audioBytes == null ? 'Record my voice' : 'Record again'),
              onPressed: _toggleRecording,
              color: _recording
                  ? const Color(0xFFE5484D)
                  : const Color(0xFF9B6BD6),
            ),
            if (_audioBytes != null && !_recording)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.brandTeal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Voice note ready ($_recordSeconds s)',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _audioBytes = null),
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (_error != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F0),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            _error!,
            style: const TextStyle(fontSize: 16, color: Color(0xFFB42318)),
          ),
        ),
      ],
      const SizedBox(height: 20),
      SizedBox(
        height: 64,
        child: ElevatedButton.icon(
          key: const ValueKey('emotion-analyze-button'),
          onPressed: _analyzing ? null : _analyze,
          icon: _analyzing
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.favorite_rounded, size: 28),
          label: Text(
            _analyzing ? 'Listening…' : 'Check my mood',
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Camera pictures and voice notes are only used for this check-in and are not saved.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: AppColors.textMuted),
      ),
    ],
  );

  Widget _buildLiveFace() {
    if (_cameraOn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiveFaceCamera(controller: _live),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('emotion-camera-stop'),
            onPressed: _stopCamera,
            icon: const Icon(Icons.videocam_off_rounded),
            label: const Text('Close camera'),
          ),
        ],
      );
    }
    final state = _live.state;
    if (_live.goodFrames > 0 && state != null) {
      return Row(
        children: [
          EmotionBadge(state: state, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Face read: ${state.label}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextButton.icon(
                  onPressed: _startCamera,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Look again'),
                ),
                TextButton.icon(
                  onPressed: () {
                    _live.reset();
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Do not use my face'),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return _bigButton(
      key: const ValueKey('emotion-camera-button'),
      icon: Icons.videocam_rounded,
      label: 'Open the camera',
      onPressed: _startCamera,
      color: AppColors.brandTeal,
    );
  }

  Widget _buildPhoto() => _photoBytes == null
      ? _bigButton(
          key: const ValueKey('emotion-photo-button'),
          icon: Icons.photo_camera_rounded,
          label: 'Choose a photo',
          onPressed: _takePhoto,
          color: AppColors.brandTeal,
        )
      : Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                _photoBytes!,
                width: 96,
                height: 96,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _takePhoto,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Choose again'),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _photoBytes = null),
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Remove photo'),
                  ),
                ],
              ),
            ),
          ],
        );

  Widget _bigButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required Color color,
  }) => SizedBox(
    height: 58,
    child: ElevatedButton.icon(
      key: key,
      onPressed: onPressed,
      icon: Icon(icon, size: 28),
      label: Text(
        label,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
      ),
      style: ElevatedButton.styleFrom(backgroundColor: color),
    ),
  );

  Widget _buildResult(EmotionAnalysisResult result) {
    final guidance = EmotionGuidance.forState(result.state);
    final heading = result.isUncertain
        ? 'You might be feeling ${result.state.label.toLowerCase()}'
        : 'You seem ${result.state.label.toLowerCase()}';
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Center(child: EmotionBadge(state: result.state, size: 120)),
        const SizedBox(height: 16),
        Text(
          heading,
          key: const ValueKey('emotion-result-heading'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: AppColors.titleNavy,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Confidence ${(result.confidence * 100).round()}%',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 18),
        EmotionSectionCard(
          icon: Icons.volunteer_activism_rounded,
          title: guidance.message,
          accent: result.state.color,
          child: Text(
            guidance.suggestion,
            style: const TextStyle(fontSize: 18, height: 1.4),
          ),
        ),
        const SizedBox(height: 14),
        EmotionSectionCard(
          icon: Icons.analytics_outlined,
          title: 'How I could tell',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final modality in result.modalities.values)
                ModalityResultTile(result: modality),
              if (result.transcript != null) ...[
                const SizedBox(height: 6),
                Text(
                  'I heard: “${result.transcript}”',
                  style: const TextStyle(
                    fontSize: 15,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const Divider(),
              EmotionDistributionBars(distribution: result.distribution),
              if (result.source == AnalysisSource.onDevice)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Offline mode: only your words were checked, on this phone.',
                    style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _saveStatus(),
        const SizedBox(height: 18),
        SizedBox(
          height: 60,
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text(
              'Done',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Check again'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _openHistory,
                icon: const Icon(Icons.insights_rounded),
                label: const Text('My history'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _saveStatus() {
    final (IconData icon, String text, Color color) = switch (_saveState) {
      _SaveState.saving => (
        Icons.cloud_upload_outlined,
        'Saving to your mood diary…',
        AppColors.textMuted,
      ),
      _SaveState.saved => (
        Icons.cloud_done_rounded,
        'Saved to your mood diary',
        AppColors.brandTeal,
      ),
      _SaveState.failed => (
        Icons.cloud_off_rounded,
        'Could not save this check-in. Please check the connection.',
        const Color(0xFFB42318),
      ),
      _SaveState.idle => (Icons.circle_outlined, '', Colors.transparent),
    };
    if (_saveState == _SaveState.idle) return const SizedBox.shrink();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(text, style: TextStyle(fontSize: 15, color: color)),
        ),
      ],
    );
  }
}
