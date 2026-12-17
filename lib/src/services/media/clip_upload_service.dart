import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/post/clip_model.dart';
import '../api/clips_api.dart';

class ClipUploadService extends ChangeNotifier {
  ClipUploadService._();
  static final ClipUploadService instance = ClipUploadService._();

  bool _uploading = false;
  bool _completed = false;
  double _progress = 0.0;
  String? _coverPath;
  String? _videoPath;
  String? _title;
  String? _error;
  String? _lastPublishedClipId;
  int _completedCounter = 0;

  // Retry payload
  XFile? _lastVideoFile;
  XFile? _lastCoverFile;
  ClipEdit? _lastEdit;
  String? _lastCaption;
  String? _lastRequestId;
  Timer? _hideTimer;

  bool get isUploading => _uploading;
  bool get isCompleted => _completed;
  bool get isVisible => _uploading || _completed || _error != null;
  double get progress => _progress;
  int get percent => (_progress * 100).round().clamp(0, 100);
  String? get coverPath => _coverPath;
  String? get videoPath => _videoPath;
  String? get title => _title;
  String? get error => _error;
  String? get lastPublishedClipId => _lastPublishedClipId;
  int get completedCounter => _completedCounter;

  void startUpload({
    required XFile videoFile,
    XFile? coverFile,
    required ClipEdit edit,
    required String caption,
    required String requestId,
  }) {
    _hideTimer?.cancel();
    _lastVideoFile = videoFile;
    _lastCoverFile = coverFile;
    _lastEdit = edit;
    _lastCaption = caption;
    _lastRequestId = requestId;

    _uploading = true;
    _completed = false;
    _error = null;
    _progress = 0.02;
    _videoPath = videoFile.path;
    _coverPath = coverFile?.path;
    _title = (edit.title?.trim().isNotEmpty == true)
        ? edit.title!.trim()
        : (caption.trim().isNotEmpty ? caption.trim() : 'Nuevo clip');
    notifyListeners();

    unawaited(_runUpload());
  }

  Future<void> _runUpload() async {
    final videoFile = _lastVideoFile;
    final edit = _lastEdit;
    final caption = _lastCaption ?? '';
    final requestId = _lastRequestId;
    if (videoFile == null || edit == null || requestId == null) return;

    try {
      final clipId = await ClipsApi.publish(
        videoFile,
        edit,
        caption,
        requestId,
        coverFile: _lastCoverFile,
        onProgress: (p) {
          final next = p.clamp(0.0, 1.0);
          if ((next - _progress).abs() >= 0.01 || next >= 1.0) {
            _progress = next;
            notifyListeners();
          }
        },
      );
      _uploading = false;
      _completed = true;
      _progress = 1.0;
      _error = null;
      _lastPublishedClipId = clipId;
      _completedCounter++;
      notifyListeners();

      _hideTimer?.cancel();
      _hideTimer = Timer(const Duration(seconds: 4), () {
        if (!_uploading && _error == null) {
          _completed = false;
          notifyListeners();
        }
      });
    } catch (e) {
      _uploading = false;
      _completed = false;
      _error = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
      if (_error == null || _error!.isEmpty) {
        _error = 'No se pudo subir el clip.';
      }
      notifyListeners();
    }
  }

  void retry() {
    if (_uploading || _lastVideoFile == null || _lastEdit == null) return;
    _uploading = true;
    _completed = false;
    _error = null;
    _progress = 0.02;
    notifyListeners();
    unawaited(_runUpload());
  }

  void dismiss() {
    _hideTimer?.cancel();
    if (_uploading) return;
    _completed = false;
    _error = null;
    notifyListeners();
  }
}
