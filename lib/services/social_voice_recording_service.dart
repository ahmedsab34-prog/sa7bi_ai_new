import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../audio_player_service.dart';
import 'audio_focus_coordinator.dart';

/// Records a short AAC voice note for Sa7bi Connect.
class SocialVoiceRecordingService {
  SocialVoiceRecordingService._();

  static final SocialVoiceRecordingService instance =
      SocialVoiceRecordingService._();

  static const Duration maximumDuration = Duration(minutes: 2);
  static const int maximumFileBytes = 5 * 1024 * 1024;

  final AudioRecorder _recorder = AudioRecorder();

  bool _isRecording = false;
  bool _audioFocusHeld = false;
  bool _disposing = false;
  bool _disposed = false;

  String? _activePath;
  DateTime? _startedAt;

  Future<void> _operationTail = Future<void>.value();
  Future<void>? _disposeFuture;

  bool get isRecording => _isRecording;

  Duration get elapsed => _startedAt == null
      ? Duration.zero
      : DateTime.now().difference(_startedAt!);

  /// Adds an operation to the recorder's serial queue.
  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final next = _operationTail
        .catchError((_) {})
        .then<T>((_) => operation());

    _operationTail = next.then<void>(
      (_) {},
      onError: (_) {},
    );

    return next;
  }

  Future<T> _runExclusive<T>(
    Future<T> Function() operation,
  ) {
    if (_disposing || _disposed) {
      return Future<T>.error(
        StateError('Voice recorder is disposing or disposed.'),
      );
    }

    return _enqueue<T>(operation);
  }

  /// Starts a new voice-note capture.
  Future<void> start() {
    return _runExclusive<void>(_startInternal);
  }

  Future<void> _startInternal() async {
    if (_isRecording) {
      throw const SocialVoiceRecordingException(
        'RECORDING_ALREADY_ACTIVE',
        'التسجيل الصوتي شغال بالفعل.',
      );
    }

    String? attemptedPath;

    try {
      await AudioFocusCoordinator.stopAllSpeech();

      final hasPermission = await _recorder.hasPermission();

      if (!hasPermission) {
        throw const SocialVoiceRecordingException(
          'MICROPHONE_PERMISSION_DENIED',
          'اسمح لصاحبي AI باستخدام الميكروفون لتسجيل الرسالة الصوتية.',
        );
      }

      await AudioController.beginMicrophoneCapture();

      _audioFocusHeld =
          AudioController.handler?.isMicrophoneCaptureActive == true;

      final temporaryDirectory = await getTemporaryDirectory();

      final voiceDirectory = Directory(
        '${temporaryDirectory.path}/sa7bi_voice_messages',
      );

      await voiceDirectory.create(recursive: true);

      attemptedPath =
          '${voiceDirectory.path}/voice_${DateTime.now().microsecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 24000,
          numChannels: 1,
        ),
        path: attemptedPath,
      );

      _activePath = attemptedPath;
      _startedAt = DateTime.now();
      _isRecording = true;
    } on SocialVoiceRecordingException {
      await _cleanupFailedStart(attemptedPath);
      rethrow;
    } catch (error) {
      await _cleanupFailedStart(attemptedPath);

      throw SocialVoiceRecordingException(
        'RECORDING_START_FAILED',
        'تعذر بدء التسجيل الصوتي. تأكد من الميكروفون وحاول مرة أخرى ($error).',
      );
    }
  }

  /// Cleans up a recorder that may have started partially.
  Future<void> _cleanupFailedStart(String? attemptedPath) async {
    try {
      await _recorder.cancel();
    } catch (_) {
      // The native recorder may not have started.
    } finally {
      _isRecording = false;
      _startedAt = null;
      _activePath = null;

      await _releaseAudioFocus();
    }

    if (attemptedPath != null) {
      await _deleteQuietly(File(attemptedPath));
    }
  }

  /// Stops capture and returns the temporary audio file.
  Future<File> stop() {
    return _runExclusive<File>(_stopInternal);
  }

  Future<File> _stopInternal() async {
    if (!_isRecording) {
      throw const SocialVoiceRecordingException(
        'RECORDING_NOT_ACTIVE',
        'لا يوجد تسجيل صوتي جارٍ لإيقافه.',
      );
    }

    final startedAt = _startedAt;
    String? stoppedPath;
    Object? stopError;

    try {
      stoppedPath = await _recorder.stop();
    } catch (error) {
      stopError = error;
    } finally {
      _isRecording = false;
      _startedAt = null;
      await _releaseAudioFocus();
    }

    final path = stoppedPath ?? _activePath;
    _activePath = null;

    if (stopError != null || path == null || path.trim().isEmpty) {
      throw SocialVoiceRecordingException(
        'RECORDING_STOP_FAILED',
        'تعذر إنهاء التسجيل الصوتي بصورة صحيحة ($stopError).',
      );
    }

    final file = File(path);

    if (!await file.exists()) {
      throw const SocialVoiceRecordingException(
        'RECORDING_FILE_MISSING',
        'ملف التسجيل لم يتم حفظه على الجهاز.',
      );
    }

    final recordingDuration = startedAt == null
        ? Duration.zero
        : DateTime.now().difference(startedAt);

    if (recordingDuration > maximumDuration) {
      await _deleteQuietly(file);

      throw const SocialVoiceRecordingException(
        'RECORDING_TOO_LONG',
        'الحد الأقصى للرسالة الصوتية دقيقتان.',
      );
    }

    final size = await file.length();

    if (size <= 0 || size > maximumFileBytes) {
      await _deleteQuietly(file);

      throw const SocialVoiceRecordingException(
        'RECORDING_FILE_TOO_LARGE',
        'حجم الرسالة الصوتية أكبر من المسموح. حاول تسجيلها مرة أخرى.',
      );
    }

    return file;
  }

  /// Cancels capture and deletes any unfinished recording.
  Future<void> cancel() {
    return _runExclusive<void>(_cancelInternal);
  }

  Future<void> _cancelInternal() async {
    final path = _activePath;

    try {
      if (_isRecording) {
        await _recorder.cancel();
      }
    } catch (_) {
      // Continue cleanup if the native recorder already stopped.
    } finally {
      _isRecording = false;
      _startedAt = null;
      _activePath = null;
      await _releaseAudioFocus();
    }

    if (path != null) {
      await _deleteQuietly(File(path));
    }
  }

  /// Disposes the recorder after all previously queued work completes.
  Future<void> dispose() {
    final pending = _disposeFuture;
    if (pending != null) return pending;

    _disposing = true;

    final future = _enqueue<void>(() async {
      try {
        await _cancelInternal();
        await _recorder.dispose();
      } finally {
        _disposed = true;
      }
    });

    _disposeFuture = future;
    return future;
  }

  Future<void> _releaseAudioFocus() async {
    final handler = AudioController.handler;

    if (!_audioFocusHeld &&
        handler?.isMicrophoneCaptureActive != true) {
      return;
    }

    _audioFocusHeld = false;

    try {
      await AudioController.endMicrophoneCapture();
    } catch (_) {
      // Do not leave the recording service locked.
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}

class SocialVoiceRecordingException implements Exception {
  const SocialVoiceRecordingException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() =>
      'SocialVoiceRecordingException($code): $message';
}
