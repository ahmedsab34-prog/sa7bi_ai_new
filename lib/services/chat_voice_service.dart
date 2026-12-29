import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../audio_player_service.dart';
import 'audio_focus_coordinator.dart';

/// خدمة تحويل الكلام إلى نص وتحويل النص إلى كلام.
class ChatVoiceService {
  ChatVoiceService({
    SpeechToText? speechToText,
    FlutterTts? textToSpeech,
  })  : _speech = speechToText ?? SpeechToText(),
        _tts = textToSpeech ?? FlutterTts() {
    AudioFocusCoordinator.registerSpeechController(
      this,
      _stopTtsForAudioFocus,
    );
  }

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _speechInitialized = false;
  bool _ttsInitialized = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  bool _nativeTtsActive = false;
  bool _microphoneCaptureStarted = false;
  bool _disposed = false;

  Future<bool>? _speechInitializationFuture;
  Future<bool>? _ttsInitializationFuture;
  Future<void>? _disposeFuture;
  int _speechSessionGeneration = 0;

  String _ttsLanguage = 'ar-EG';

  bool get isListening => _isListening;
  bool get isSpeaking => _isSpeaking;
  bool get isSpeechInitialized => _speechInitialized;
  bool get isTtsInitialized => _ttsInitialized;

  // ============================================================
  // SPEECH TO TEXT
  // ============================================================

  Future<bool> initializeSpeech() {
    if (_disposed) return Future<bool>.value(false);
    if (_speechInitialized) return Future<bool>.value(true);

    final pending = _speechInitializationFuture;
    if (pending != null) return pending;

    final initialization = _initializeSpeech();
    _speechInitializationFuture = initialization;

    return initialization.whenComplete(() {
      if (identical(_speechInitializationFuture, initialization)) {
        _speechInitializationFuture = null;
      }
    });
  }

  Future<bool> _initializeSpeech() async {
    try {
      final available = await _speech.initialize(
        onStatus: _handleSpeechStatus,
        onError: _handleSpeechError,
        debugLogging: false,
      );

      if (_disposed) return false;

      _speechInitialized = available;
      if (!available) _isListening = false;

      return available;
    } catch (error, stackTrace) {
      debugPrint('Speech initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      _speechInitialized = false;
      _isListening = false;
      return false;
    }
  }

  void _handleSpeechStatus(String status) {
    if (_disposed) return;

    final normalized = status.trim().toLowerCase();

    if (normalized == 'listening') {
      _isListening = true;
    } else if (normalized == 'notlistening' ||
        normalized == 'not listening' ||
        normalized == 'done') {
      _isListening = false;
    }
  }

  void _handleSpeechError(dynamic error) {
    if (_disposed) return;

    debugPrint('Speech recognition error: $error');

    _isListening = false;

    unawaited(_finishMicrophoneCapture());
  }

  Future<bool> startListening({
    required void Function(String text, bool isFinal) onResult,
    String localeId = 'ar-EG',
  }) async {
    if (_disposed) return false;

    var sessionGeneration = ++_speechSessionGeneration;

    try {
      if (_isListening || _speech.isListening) {
        await stopListening();
        sessionGeneration = _speechSessionGeneration;
      }

      if (_disposed || sessionGeneration != _speechSessionGeneration) {
        return false;
      }

      await AudioFocusCoordinator.stopAllSpeech();

      if (_disposed || sessionGeneration != _speechSessionGeneration) {
        return false;
      }

      await AudioController.beginMicrophoneCapture();

      if (_disposed || sessionGeneration != _speechSessionGeneration) {
        await AudioController.endMicrophoneCapture();
        return false;
      }

      final handler = AudioController.handler;

      _microphoneCaptureStarted =
          handler != null &&
          handler.isMicrophoneCaptureActive;

      final initialized = await initializeSpeech();

      if (!initialized ||
          _disposed ||
          sessionGeneration != _speechSessionGeneration) {
        await _finishMicrophoneCapture();
        return false;
      }

      if (_speech.isListening) {
        await _speech.stop();
      }

      if (_disposed || sessionGeneration != _speechSessionGeneration) {
        await _finishMicrophoneCapture();
        return false;
      }

      _isListening = true;

      var finalResultHandled = false;

      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
          pauseFor: const Duration(seconds: 10),
          listenFor: const Duration(seconds: 60),
        ),
        onResult: (result) {
          final recognized = result.recognizedWords.trim();

          if (_disposed ||
              sessionGeneration != _speechSessionGeneration) {
            return;
          }

          if (!result.finalResult) {
            onResult(recognized, false);
            return;
          }

          if (finalResultHandled) return;

          finalResultHandled = true;

          unawaited(
            _deliverFinalResult(
              text: recognized,
              onResult: onResult,
            ),
          );
        },
      );

      if (_disposed || sessionGeneration != _speechSessionGeneration) {
        await stopListening();
        return false;
      }

      return true;
    } catch (error, stackTrace) {
      debugPrint('Starting speech recognition failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      _isListening = false;

      await _finishMicrophoneCapture();

      return false;
    }
  }

  Future<void> _deliverFinalResult({
    required String text,
    required void Function(String text, bool isFinal) onResult,
  }) async {
    await stopListening();

    if (_disposed) return;

    onResult(text, true);
  }

  Future<void> stopListening() async {
    _speechSessionGeneration++;

    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (error) {
      debugPrint('Stopping speech recognition failed: $error');
    } finally {
      _isListening = false;
      await _finishMicrophoneCapture();
    }
  }

  Future<void> cancelListening() async {
    _speechSessionGeneration++;

    try {
      if (_speech.isListening) {
        await _speech.cancel();
      }
    } catch (error) {
      debugPrint('Cancelling speech recognition failed: $error');
    } finally {
      _isListening = false;
      await _finishMicrophoneCapture();
    }
  }

  Future<void> _finishMicrophoneCapture() async {
    if (!_microphoneCaptureStarted) return;

    _microphoneCaptureStarted = false;

    try {
      await AudioController.endMicrophoneCapture();
    } catch (error) {
      debugPrint(
        'Resuming audio after microphone capture failed: $error',
      );
    }
  }

  Future<bool> toggleListening({
    required void Function(String text, bool isFinal) onResult,
    String localeId = 'ar-EG',
  }) async {
    if (_isListening || _speech.isListening) {
      await stopListening();
      return false;
    }

    return startListening(
      onResult: onResult,
      localeId: localeId,
    );
  }

  // ============================================================
  // TEXT TO SPEECH
  // ============================================================

  Future<bool> initializeTts() {
    if (_disposed) return Future<bool>.value(false);
    if (_ttsInitialized) return Future<bool>.value(true);

    final pending = _ttsInitializationFuture;
    if (pending != null) return pending;

    final initialization = _initializeTts();
    _ttsInitializationFuture = initialization;

    return initialization.whenComplete(() {
      if (identical(_ttsInitializationFuture, initialization)) {
        _ttsInitializationFuture = null;
      }
    });
  }

  Future<bool> _initializeTts() async {
    try {
      await _tts.awaitSpeakCompletion(false);
      if (_disposed) return false;

      await _tts.setLanguage(_ttsLanguage);
      if (_disposed) return false;

      await _tts.setSpeechRate(0.48);
      if (_disposed) return false;

      await _tts.setPitch(1.0);
      if (_disposed) return false;

      await _tts.setVolume(1.0);
      if (_disposed) return false;

      _tts.setStartHandler(() {
        if (_disposed) return;
        _nativeTtsActive = true;
        _isSpeaking = true;
      });

      _tts.setCompletionHandler(() {
        _nativeTtsActive = false;
        _isSpeaking = false;
      });

      _tts.setCancelHandler(() {
        _nativeTtsActive = false;
        _isSpeaking = false;
      });

      _tts.setErrorHandler((error) {
        debugPrint('Text-to-speech engine error: $error');

        _nativeTtsActive = false;
        _isSpeaking = false;
      });

      _ttsInitialized = true;

      return true;
    } catch (error, stackTrace) {
      debugPrint('TTS initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      _ttsInitialized = false;
      _isSpeaking = false;
      _nativeTtsActive = false;

      return false;
    }
  }

  Future<bool> setLanguage(String language) async {
    final clean = language.trim();

    if (clean.isEmpty || _disposed || !await initializeTts()) {
      return false;
    }

    if (_disposed) return false;

    try {
      await _tts.setLanguage(clean);

      if (_disposed) return false;

      _ttsLanguage = clean;
      return true;
    } catch (error) {
      debugPrint('Setting TTS language failed: $error');
      return false;
    }
  }

  /// يختار صوتًا عربيًا رجاليًا فقط إذا أعلن محرك الجهاز
  /// صراحةً عن gender=male. لا يعتمد على تخمين اسم الصوت.
  ///
  /// عند عدم وجود بيانات موثوقة، يعود إلى اختيار المحرك الافتراضي.
  Future<void> _configureTtsVoice({
    required bool preferMaleVoice,
    required String language,
  }) async {
    try {
      if (!preferMaleVoice) {
        await _tts.clearVoice();
        return;
      }

      final dynamic voicesResult = await _tts.getVoices;

      if (voicesResult is! List) {
        await _tts.clearVoice();
        return;
      }

      Map<String, String>? selectedVoice;

      for (final dynamic entry in voicesResult) {
        if (entry is! Map) continue;

        final voice = <String, String>{};

        entry.forEach((dynamic key, dynamic value) {
          if (key != null && value != null) {
            voice[key.toString()] = value.toString();
          }
        });

        final gender = (voice['gender'] ?? '').trim().toLowerCase();
        final locale = (voice['locale'] ?? '').trim().toLowerCase();

        final isExplicitlyMale =
            gender == 'male' || gender == 'gender.male';

        final normalizedLanguage = language.toLowerCase();
        final isArabicVoice =
            locale == normalizedLanguage ||
            locale.startsWith('ar-') ||
            locale == 'ar';

        if (isExplicitlyMale && isArabicVoice) {
          selectedVoice = voice;
          break;
        }
      }

      if (selectedVoice == null) {
        await _tts.clearVoice();
        return;
      }

      await _tts.setVoice(selectedVoice);
    } catch (error) {
      // فشل تحديد الصوت لا يمنع القراءة نفسها.
      debugPrint('Configuring preferred TTS voice failed: $error');

      try {
        await _tts.clearVoice();
      } catch (clearError) {
        debugPrint('Clearing preferred TTS voice failed: $clearError');
      }
    }
  }

  Future<bool> speak(
    String text, {
    String? language,
    double? rate,
    double? pitch,
    double? volume,
    bool preferMaleVoice = false,
  }) async {
    final cleaned = text.trim();

    if (cleaned.isEmpty || _disposed) {
      return false;
    }

    try {
      if (_isListening || _speech.isListening) {
        await stopListening();
      }

      if (!await initializeTts() || _disposed) {
        return false;
      }

      if (language != null && language.trim().isNotEmpty) {
        final cleanLanguage = language.trim();

        try {
          await _tts.setLanguage(cleanLanguage);

          if (_disposed) return false;

          _ttsLanguage = cleanLanguage;
        } catch (error) {
          debugPrint(
            'Requested TTS language unavailable: $error',
          );
        }
      }

      if (_disposed) return false;

      await _configureTtsVoice(
        preferMaleVoice: preferMaleVoice,
        language: _ttsLanguage,
      );

      if (_disposed) return false;

      if (rate != null) {
        await _tts.setSpeechRate(
          rate.clamp(0.1, 1.0).toDouble(),
        );
      }

      if (_disposed) return false;

      if (pitch != null) {
        await _tts.setPitch(
          pitch.clamp(0.5, 2.0).toDouble(),
        );
      }

      if (_disposed) return false;

      if (volume != null) {
        await _tts.setVolume(
          volume.clamp(0.0, 1.0).toDouble(),
        );
      }

      if (_disposed) return false;

      final result =
          await AudioFocusCoordinator.runWithSpeechFocus(
        stopMediaPlayback: () async {
          final handler = AudioController.handler;

          if (handler != null) {
            await handler.stop();
          }
        },
        startSpeech: () async {
          if (_disposed) return false;

          _nativeTtsActive = true;
          _isSpeaking = true;

          return await _tts.speak(
            cleaned,
            focus: true,
          );
        },
      );

      if (result is bool && !result) {
        _nativeTtsActive = false;
        _isSpeaking = false;
        return false;
      }

      if (result is int && result != 1) {
        _nativeTtsActive = false;
        _isSpeaking = false;
        return false;
      }

      return true;
    } catch (error, stackTrace) {
      debugPrint('ChatVoiceService speak failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      _isSpeaking = false;
      _nativeTtsActive = false;

      return false;
    }
  }

  /// إيقاف كل محركات القراءة النشطة في التطبيق.
  Future<void> stopSpeaking() async {
    await AudioFocusCoordinator.stopAllSpeech();
  }

  Future<void> _stopTtsForAudioFocus() async {
    if (!_ttsInitialized ||
        (!_nativeTtsActive && !_isSpeaking)) {
      return;
    }

    try {
      await _tts.stop();
    } catch (error) {
      debugPrint('Stopping TTS for audio focus failed: $error');
    } finally {
      _nativeTtsActive = false;
      _isSpeaking = false;
    }
  }

  Future<bool> toggleSpeaking(
    String text, {
    String? language,
    double? rate,
    double? pitch,
    double? volume,
  }) async {
    if (_nativeTtsActive || _isSpeaking) {
      await stopSpeaking();
      return false;
    }

    return speak(
      text,
      language: language,
      rate: rate,
      pitch: pitch,
      volume: volume,
    );
  }

  // ============================================================
  // GENERAL
  // ============================================================

  Future<void> stopAll() async {
    await stopListening();
    await stopSpeaking();
  }

  /// مغادرة الشاشة توقف الميكروفون والقراءة التابعة لهذه الخدمة،
  /// لكنها لا توقف مشغل الخلفية المركزي.
  Future<void> dispose() {
    final pending = _disposeFuture;
    if (pending != null) return pending;

    if (_disposed) return Future<void>.value();

    _disposed = true;
    _speechSessionGeneration++;

    AudioFocusCoordinator.unregisterSpeechController(this);

    final disposal = _disposeResources();
    _disposeFuture = disposal;

    return disposal;
  }

  Future<void> _disposeResources() async {
    await stopListening();
    await _stopTtsForAudioFocus();

    _speechInitialized = false;
    _ttsInitialized = false;

    _speechInitializationFuture = null;
    _ttsInitializationFuture = null;

    _isListening = false;
    _isSpeaking = false;
    _nativeTtsActive = false;
  }
}
