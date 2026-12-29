import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'services/audio_volume_ducker.dart';

/// مشغّل الصوت المركزي لتطبيق صاحبي AI.
class Sa7biAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer(
    handleInterruptions: false,
  );

  /// يحفظ مستوى الصوت الذي اختاره المستخدم،
  /// ويحسب المستوى الفعلي أثناء المقاطعات.
  final AudioVolumeDucker _volumeDucker = AudioVolumeDucker();

  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  StreamSubscription<AudioInterruptionEvent>?
      _interruptionSubscription;
  StreamSubscription<ProcessingState>? _processingSubscription;
  StreamSubscription<SequenceState?>? _sequenceSubscription;

  Future<void>? _initializationFuture;

  bool _initialized = false;
  bool _disposed = false;
  bool _disposing = false;

  Future<void> _operationTail = Future<void>.value();
  Future<void>? _disposeFuture;

  bool _interruptionActive = false;
  bool _resumeAfterInterruption = false;

  static const String _snapshotKey =
      'sa7bi_audio_playback_snapshot_v1';

  Timer? _snapshotTimer;
  bool _restoringSnapshot = false;

  bool _microphoneCaptureActive = false;
  bool _resumeAfterMicrophone = false;

  Sa7biAudioHandler() {
    // نبدأ التهيئة المشتركة؛ وأي فشل سيُتاح للمحاولة التالية
    // إعادة التهيئة بدل الاحتفاظ بـ Future فاشلة للأبد.
    unawaited(
      _beginInitialization().then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          debugPrint(
            'Initial audio setup failed: $error',
          );
          debugPrintStack(stackTrace: stackTrace);
        },
      ),
    );
  }

  // ============================================================
  // SERIALIZED OPERATIONS
  // ============================================================

  Future<T> _runExclusive<T>(
    Future<T> Function() operation,
  ) {
    if (_disposed || _disposing) {
      return Future<T>.error(
        StateError('Audio handler is disposing or disposed'),
      );
    }

    final previous = _operationTail;

    final next = previous
        .catchError((_) {})
        .then<T>((_) => operation());

    _operationTail = next.then<void>(
      (_) {},
      onError: (_) {},
    );

    return next;
  }

  // ============================================================
  // INITIALIZATION
  // ============================================================

  Future<void> _beginInitialization() {
    if (_disposed || _disposing) {
      return Future<void>.error(
        StateError('Audio handler has been disposed'),
      );
    }

    if (_initialized) {
      return Future<void>.value();
    }

    // كل المستدعين أثناء التهيئة ينتظرون نفس العملية.
    final pending = _initializationFuture;
    if (pending != null) {
      return pending;
    }

    final future = _initialize();
    _initializationFuture = future;

    // عند الفشل نسمح بمحاولة جديدة لاحقًا.
    // لا نغيّر Future أحدث بدأت بعد هذه المحاولة.
    unawaited(
      future.then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (identical(_initializationFuture, future)) {
            _initializationFuture = null;
          }
        },
      ),
    );

    return future;
  }

  Future<void> _cancelInitializationSubscriptions() async {
    final subscriptions = <StreamSubscription<dynamic>?>[
      _playerStateSubscription,
      _positionSubscription,
      _durationSubscription,
      _processingSubscription,
      _sequenceSubscription,
      _interruptionSubscription,
    ];

    // تصفير المراجع أولًا يمنع إعادة إلغاء الاشتراك نفسه
    // إذا تداخل التنظيف مع disposeHandler.
    _playerStateSubscription = null;
    _positionSubscription = null;
    _durationSubscription = null;
    _processingSubscription = null;
    _sequenceSubscription = null;
    _interruptionSubscription = null;

    for (final subscription in subscriptions) {
      if (subscription == null) continue;

      try {
        await subscription.cancel();
      } catch (error, stackTrace) {
        debugPrint(
          'Audio subscription cancellation failed: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<void> _initialize() async {
    if (_initialized) return;

    if (_disposed || _disposing) {
      throw StateError('Audio handler has been disposed');
    }

    try {
      final session = await AudioSession.instance;

      if (_disposed || _disposing) {
        throw StateError(
          'Audio handler disposed during initialization',
        );
      }

      await session.configure(
        const AudioSessionConfiguration.music(),
      );

      if (_disposed || _disposing) {
        throw StateError(
          'Audio handler disposed during initialization',
        );
      }

      _interruptionSubscription =
          session.interruptionEventStream.listen(
        (event) {
          if (!_disposed && !_disposing) {
            unawaited(_handleInterruption(event));
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Audio interruption stream error: $error');
          debugPrintStack(stackTrace: stackTrace);
        },
      );

      _playerStateSubscription =
          _player.playerStateStream.listen(
        (_) => _broadcastState(),
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Audio player state error: $error');
          debugPrintStack(stackTrace: stackTrace);
        },
      );

      _positionSubscription =
          _player.positionStream.listen(
        (_) => _broadcastState(),
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Audio position stream error: $error');
        },
      );

      _durationSubscription =
          _player.durationStream.listen(
        (_) {
          _updateCurrentMediaItemDuration();
          _broadcastState();
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Audio duration stream error: $error');
        },
      );

      _processingSubscription =
          _player.processingStateStream.listen(
        (state) {
          if (state == ProcessingState.completed) {
            _broadcastState();
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Audio processing stream error: $error');
        },
      );

      _sequenceSubscription =
          _player.sequenceStateStream.listen(
        (sequence) {
          _updateCurrentMediaItem(sequence);
          _broadcastState();
        },
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Audio sequence stream error: $error');
        },
      );

      if (_disposed || _disposing) {
        throw StateError(
          'Audio handler disposed during initialization',
        );
      }

      _initialized = true;

      await _restorePlaybackSnapshot();

      if (_disposed || _disposing) {
        throw StateError(
          'Audio handler disposed during initialization',
        );
      }

      _broadcastState();
    } catch (error, stackTrace) {
      _initialized = false;

      await _cancelInitializationSubscriptions();

      debugPrint(
        'Sa7biAudioHandler initialization failed: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> _ensureInitialized() async {
    if (_disposed || _disposing) {
      throw StateError('Audio handler has been disposed');
    }

    if (_initialized) return;

    await _beginInitialization();

    if (_disposed || _disposing) {
      throw StateError('Audio handler has been disposed');
    }

    if (!_initialized) {
      throw StateError(
        'Audio handler initialization failed',
      );
    }
  }

  // ============================================================
  // PLAYBACK STATE
  // ============================================================

  PlaybackState _buildPlaybackState() {
    final processingState = _player.processingState;

    final AudioProcessingState audioProcessingState;

    switch (processingState) {
      case ProcessingState.idle:
        audioProcessingState = AudioProcessingState.idle;
        break;
      case ProcessingState.loading:
        audioProcessingState = AudioProcessingState.loading;
        break;
      case ProcessingState.buffering:
        audioProcessingState = AudioProcessingState.buffering;
        break;
      case ProcessingState.ready:
        audioProcessingState = AudioProcessingState.ready;
        break;
      case ProcessingState.completed:
        audioProcessingState = AudioProcessingState.completed;
        break;
    }

    final controls = <MediaControl>[
      MediaControl.skipToPrevious,
      if (_player.playing)
        MediaControl.pause
      else
        MediaControl.play,
      MediaControl.stop,
      MediaControl.skipToNext,
    ];

    return PlaybackState(
      controls: controls,
      systemActions: const <MediaAction>{
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
      },
      androidCompactActionIndices: const <int>[0, 1, 2],
      processingState: audioProcessingState,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: _player.currentIndex,
    );
  }

  void _broadcastState() {
    if (_disposed || _disposing) {
      return;
    }

    playbackState.add(_buildPlaybackState());
    _schedulePlaybackSnapshotSave();
  }

  // ============================================================
  // PLAYBACK PERSISTENCE
  // ============================================================
      void _schedulePlaybackSnapshotSave({
    bool immediate = false,
  }) {
    if (_disposed || _disposing || _restoringSnapshot) return;

    if (immediate) {
      _snapshotTimer?.cancel();
      _snapshotTimer = null;
      unawaited(_persistPlaybackSnapshot());
      return;
    }

    if (_snapshotTimer?.isActive == true) return;

    _snapshotTimer = Timer(
      const Duration(seconds: 3),
      () {
        _snapshotTimer = null;
        if (!_disposed && !_disposing) {
          unawaited(_persistPlaybackSnapshot());
        }
      },
    );
  }

  Future<void> _persistPlaybackSnapshot() async {
    if (_disposed || _restoringSnapshot) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final items = queue.value;

      if (items.isEmpty) {
        await prefs.remove(_snapshotKey);
        return;
      }

      final currentIndex = _player.currentIndex ?? 0;
      final safeIndex =
          currentIndex.clamp(0, items.length - 1).toInt();

      final positionMs = _player.position.inMilliseconds;

      final serializedItems = items.map((item) {
        return <String, dynamic>{
          'id': item.id,
          'title': item.title,
          'artist': item.artist,
          'album': item.album,
          'durationMs': item.duration?.inMilliseconds,
          'artUri': item.artUri?.toString(),
        };
      }).toList(growable: false);

      await prefs.setString(
        _snapshotKey,
        jsonEncode({
          'version': 1,
          'items': serializedItems,
          'index': safeIndex,
          'positionMs': positionMs < 0 ? 0 : positionMs,
          'savedAt': DateTime.now().millisecondsSinceEpoch,
        }),
      );
    } catch (error) {
      debugPrint('Audio playback snapshot save failed: $error');
    }
  }

  Future<void> _restorePlaybackSnapshot() async {
    if (_disposed || _disposing) return;

    _restoringSnapshot = true;

    try {
      final prefs = await SharedPreferences.getInstance();

      if (_disposed || _disposing) return;

      final encoded = prefs.getString(_snapshotKey);

      if (encoded == null || encoded.trim().isEmpty) return;

      final decoded = jsonDecode(encoded);

      if (decoded is! Map) {
        await prefs.remove(_snapshotKey);
        return;
      }

      final rawItems = decoded['items'];

      if (rawItems is! List || rawItems.isEmpty) {
        await prefs.remove(_snapshotKey);
        return;
      }

      final items = <MediaItem>[];

      for (final raw in rawItems) {
        if (raw is! Map) continue;

        final id = raw['id']?.toString().trim() ?? '';
        final title = raw['title']?.toString().trim() ?? '';

        if (id.isEmpty || title.isEmpty) continue;

        if (!id.startsWith('https://') &&
            !id.startsWith('http://')) {
          try {
            if (!await File(id).exists()) continue;
          } catch (_) {
            continue;
          }
        }

        items.add(
          MediaItem(
            id: id,
            title: title,
            artist: raw['artist']?.toString(),
            album: raw['album']?.toString(),
            duration: raw['durationMs'] is num &&
                    (raw['durationMs'] as num) >= 0
                ? Duration(
                    milliseconds:
                        (raw['durationMs'] as num).toInt(),
                  )
                : null,
            artUri: (raw['artUri']?.toString().trim().isEmpty ??
                    true)
                ? null
                : Uri.tryParse(raw['artUri'].toString()),
          ),
        );
      }

      if (items.isEmpty) {
        await prefs.remove(_snapshotKey);
        return;
      }

      if (_disposed || _disposing) return;

      final rawIndex = decoded['index'];
      final requestedIndex =
          rawIndex is num ? rawIndex.toInt() : 0;

      final safeIndex =
          requestedIndex.clamp(0, items.length - 1).toInt();

      final rawPosition = decoded['positionMs'];

      final positionMs = rawPosition is num
          ? rawPosition.toInt().clamp(
                0,
                24 * 60 * 60 * 1000,
              )
          : 0;

      await _setQueueSource(
        items: items,
        initialIndex: safeIndex,
        initialPosition: Duration(milliseconds: positionMs),
        autoplay: false,
      );
    } catch (error, stackTrace) {
      debugPrint('Audio playback snapshot restore failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _restoringSnapshot = false;
      if (!_disposed && !_disposing) {
        _schedulePlaybackSnapshotSave(immediate: true);
      }
    }
  }

  // ============================================================
  // MEDIA ITEM
  // ============================================================

  void _updateCurrentMediaItem(
    SequenceState? sequence,
  ) {
    if (sequence == null || _disposed || _disposing) {
      return;
    }

    final index = sequence.currentIndex;
    final items = queue.value;

    if (index < 0 || index >= items.length) {
      return;
    }

    final item = items[index];
    final duration = _player.duration;

    mediaItem.add(
      duration != null && item.duration != duration
          ? item.copyWith(duration: duration)
          : item,
    );
  }

  void _updateCurrentMediaItemDuration() {
    if (_disposed || _disposing) {
      return;
    }

    final currentIndex = _player.currentIndex;

    if (currentIndex == null) {
      return;
    }

    final items = queue.value;

    if (currentIndex < 0 || currentIndex >= items.length) {
      return;
    }

    final item = items[currentIndex];
    final duration = _player.duration;

    if (duration == null || item.duration == duration) {
      return;
    }

    mediaItem.add(item.copyWith(duration: duration));
  }

  bool get _hasPlayableItem {
    return !_disposed &&
        !_disposing &&
        queue.value.isNotEmpty &&
        mediaItem.value != null;
  }
      // ============================================================
  // VOLUME MANAGEMENT
  // ============================================================

  Future<void> _applyEffectiveVolume() async {
    if (_disposed || _disposing) return;

    await _player.setVolume(
      _volumeDucker.effectiveVolume,
    );
  }

  // ============================================================
  // NON-BLOCKING PLAY
  // ============================================================

  void _startPlayback(String contextLabel) {
    if (_disposed || _disposing || !_hasPlayableItem) {
      return;
    }

    if (_interruptionActive) {
      _resumeAfterInterruption = true;
      return;
    }

    if (_microphoneCaptureActive) {
      _resumeAfterMicrophone = true;
      return;
    }

    unawaited(
      _player.play().then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('$contextLabel failed: $error');
          debugPrintStack(stackTrace: stackTrace);
          _broadcastState();
        },
      ),
    );

    _broadcastState();
  }

  // ============================================================
  // PHONE CALLS / AUDIO INTERRUPTIONS
  // ============================================================

  Future<void> _handleInterruption(
    AudioInterruptionEvent event,
  ) {
    return _runExclusive<void>(() async {
      try {
        if (_disposed || _disposing) {
          return;
        }

        if (event.begin) {
          _interruptionActive = true;

          if (event.type == AudioInterruptionType.duck) {
            if (_player.playing) {
              _resumeAfterInterruption = true;

              _volumeDucker.beginDuck();
              await _applyEffectiveVolume();
            } else if (_microphoneCaptureActive &&
                _resumeAfterMicrophone) {
              _resumeAfterInterruption = true;
            }

            _broadcastState();
            return;
          }

          if (_volumeDucker.isDucked) {
            _volumeDucker.endDuck();
            await _applyEffectiveVolume();
          }

          _resumeAfterInterruption =
              _player.playing ||
              (_microphoneCaptureActive &&
                  _resumeAfterMicrophone) ||
              _resumeAfterInterruption;

          if (_player.playing) {
            await _player.pause();
          }

          _broadcastState();
          return;
        }

        _interruptionActive = false;

        if (_volumeDucker.isDucked) {
          _volumeDucker.endDuck();
          await _applyEffectiveVolume();
        }

        final shouldResume =
            _resumeAfterInterruption ||
            (_microphoneCaptureActive &&
                _resumeAfterMicrophone);

        _resumeAfterInterruption = false;

        if (_microphoneCaptureActive) {
          _resumeAfterMicrophone = shouldResume;
          _broadcastState();
          return;
        }

        if (shouldResume &&
            _hasPlayableItem &&
            !_player.playing &&
            _player.processingState !=
                ProcessingState.completed) {
          _startPlayback(
            'Resume after audio interruption',
          );
        }

        _resumeAfterMicrophone = false;
        _broadcastState();
      } catch (error, stackTrace) {
        debugPrint('Audio interruption error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
  }

  // ============================================================
  // MICROPHONE / VOICE INPUT
      // ============================================================

  Future<void> beginMicrophoneCapture() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing ||
          _microphoneCaptureActive) {
        return;
      }

      _resumeAfterMicrophone =
          _player.playing ||
          (_interruptionActive &&
              _resumeAfterInterruption);

      _microphoneCaptureActive = true;

      if (_player.playing) {
        await _player.pause();
      }

      _broadcastState();
    });
  }

  Future<void> endMicrophoneCapture() async {
    if (_disposed || _disposing) {
      return;
    }

    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing ||
          !_microphoneCaptureActive) {
        return;
      }

      _microphoneCaptureActive = false;

      final shouldResume =
          _resumeAfterMicrophone ||
          _resumeAfterInterruption;

      _resumeAfterMicrophone = false;

      if (_interruptionActive) {
        _resumeAfterInterruption = shouldResume;
        _broadcastState();
        return;
      }

      if (shouldResume &&
          _hasPlayableItem &&
          !_player.playing &&
          _player.processingState !=
              ProcessingState.completed) {
        _startPlayback(
          'Resume after microphone capture',
        );
      }

      _broadcastState();
    });
  }

  // ============================================================
  // AUDIO SOURCE
  // ============================================================

  AudioSource _audioSourceForItem(MediaItem item) {
    final id = item.id.trim();

    if (id.isEmpty) {
      throw Exception('Audio URL/path is empty');
    }

    if (id.startsWith('http://') ||
        id.startsWith('https://')) {
      return AudioSource.uri(
        Uri.parse(id),
        tag: item,
      );
    }

    return AudioSource.file(
      id,
      tag: item,
    );
  }

  Future<void> _setQueueSource({
    required List<MediaItem> items,
    required int initialIndex,
    Duration initialPosition = Duration.zero,
    bool autoplay = false,
  }) async {
    if (items.isEmpty || _disposed || _disposing) {
      return;
    }

    final safeIndex =
        initialIndex.clamp(0, items.length - 1).toInt();

    final previousItems =
        List<MediaItem>.unmodifiable(queue.value);

    final previousIndex = _player.currentIndex ?? 0;
    final previousPosition = _player.position;
    final wasPlaying = _player.playing;

    final nextItems =
        List<MediaItem>.unmodifiable(items);

    final selectedDuration = nextItems[safeIndex].duration;

    final safePosition = selectedDuration != null &&
            initialPosition > selectedDuration
        ? selectedDuration
        : initialPosition;

    final nextSource = ConcatenatingAudioSource(
      children: nextItems
          .map(_audioSourceForItem)
          .toList(growable: false),
      useLazyPreparation: true,
    );

    try {
      await _player.setAudioSource(
        nextSource,
        initialIndex: safeIndex,
        initialPosition: safePosition,
      );

      if (_disposed || _disposing) {
        return;
      }

      queue.add(nextItems);
      mediaItem.add(nextItems[safeIndex]);

      _broadcastState();
      _schedulePlaybackSnapshotSave(immediate: true);

      if (autoplay) {
        _startPlayback('Autoplay queue source');
      }
    } catch (error, stackTrace) {
      debugPrint('Audio source switch failed: $error');

      if (!_disposed &&
          !_disposing &&
          previousItems.isNotEmpty) {
        try {
          final safePreviousIndex = previousIndex
              .clamp(0, previousItems.length - 1)
              .toInt();

          final previousSource = ConcatenatingAudioSource(
            children: previousItems
                .map(_audioSourceForItem)
                .toList(growable: false),
            useLazyPreparation: true,
          );

          await _player.setAudioSource(
            previousSource,
            initialIndex: safePreviousIndex,
            initialPosition: previousPosition,
          );

          if (!_disposed && !_disposing) {
            queue.add(previousItems);
            mediaItem.add(previousItems[safePreviousIndex]);

            _broadcastState();
            _schedulePlaybackSnapshotSave(immediate: true);

            if (wasPlaying) {
              _startPlayback(
                'Resume previous source after switch failure',
              );
            }
          }
        } catch (restoreError, restoreStackTrace) {
          debugPrint(
            'Restoring previous audio source failed: $restoreError',
          );
          debugPrintStack(stackTrace: restoreStackTrace);
        }
      }

      _broadcastState();
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
      // ============================================================
  // AUDIO SERVICE CONTROLS
  // ============================================================

  @override
  Future<void> play() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        if (_microphoneCaptureActive) {
          _resumeAfterMicrophone = true;
          _resumeAfterInterruption = false;
          return;
        }

        if (_interruptionActive) {
          _resumeAfterInterruption = true;
          return;
        }

        if (!_hasPlayableItem) {
          return;
        }

        _resumeAfterInterruption = false;

        if (_player.processingState ==
            ProcessingState.completed) {
          await _player.seek(Duration.zero);
        }

        _startPlayback('Audio play');
      } catch (error, stackTrace) {
        debugPrint('Audio play failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> pause() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        _resumeAfterMicrophone = false;
        _resumeAfterInterruption = false;

        await _player.pause();

        _broadcastState();
        _schedulePlaybackSnapshotSave(immediate: true);
      } catch (error, stackTrace) {
        debugPrint('Audio pause failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> stop() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        _resumeAfterMicrophone = false;
        _resumeAfterInterruption = false;

        await _player.stop();

        _broadcastState();
        _schedulePlaybackSnapshotSave(immediate: true);

        await super.stop();
      } catch (error, stackTrace) {
        debugPrint('Audio stop failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> seek(Duration position) async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        await _player.seek(position);

        _broadcastState();
        _schedulePlaybackSnapshotSave(immediate: true);
      } catch (error, stackTrace) {
        debugPrint('Audio seek failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> skipToNext() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        final items = queue.value;

        if (items.isEmpty) return;

        final currentIndex = _player.currentIndex ?? 0;

        if (currentIndex + 1 >= items.length) {
          return;
        }

        await _player.seekToNext();
        _startPlayback('Audio next');
      } catch (error, stackTrace) {
        debugPrint('Audio next failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> skipToPrevious() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        final items = queue.value;

        if (items.isEmpty) return;

        final currentIndex = _player.currentIndex ?? 0;

        if (currentIndex > 0) {
          await _player.seekToPrevious();
          _startPlayback('Audio previous');
        } else {
          await _player.seek(Duration.zero);
          _startPlayback('Replay first queue item');
        }
      } catch (error, stackTrace) {
        debugPrint('Audio previous failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    await _ensureInitialized();
          return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        final items = queue.value;

        if (index < 0 || index >= items.length) {
          return;
        }

        await _player.seek(
          Duration.zero,
          index: index,
        );

        _startPlayback('Audio queue selection');
      } catch (error, stackTrace) {
        debugPrint('Audio queue selection failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> fastForward() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        final target =
            _player.position + const Duration(seconds: 15);

        final duration = _player.duration;

        await _player.seek(
          duration != null && target > duration
              ? duration
              : target,
        );

        _broadcastState();
      } catch (error, stackTrace) {
        debugPrint('Audio fast-forward failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> rewind() async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        final target =
            _player.position - const Duration(seconds: 15);

        await _player.seek(
          target.isNegative ? Duration.zero : target,
        );

        _broadcastState();
      } catch (error, stackTrace) {
        debugPrint('Audio rewind failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> playMediaItem(MediaItem item) async {
    await _ensureInitialized();

    if (item.id.trim().isEmpty) {
      throw Exception('Audio URL/path is empty');
    }

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        _resumeAfterInterruption = false;

        await _setQueueSource(
          items: <MediaItem>[item],
          initialIndex: 0,
          autoplay: true,
        );
      } catch (error, stackTrace) {
        debugPrint('Audio media item failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> addQueueItem(MediaItem item) async {
    await _ensureInitialized();

    if (item.id.trim().isEmpty) return;

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      final oldQueue = List<MediaItem>.from(queue.value);
      final wasPlaying = _player.playing;
      final currentIndex = _player.currentIndex ?? 0;
      final currentPosition = _player.position;

      final newQueue = <MediaItem>[
        ...oldQueue,
        item,
      ];

      try {
        await _setQueueSource(
          items: newQueue,
          initialIndex: oldQueue.isEmpty ? 0 : currentIndex,
          initialPosition: oldQueue.isEmpty
              ? Duration.zero
              : currentPosition,
          autoplay: wasPlaying,
        );
      } catch (error, stackTrace) {
        debugPrint('Adding audio queue item failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> addQueueItems(List<MediaItem> items) async {
    await _ensureInitialized();

    final validItems = items
        .where((item) => item.id.trim().isNotEmpty)
        .toList();

    if (validItems.isEmpty) return;

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      final oldQueue = List<MediaItem>.from(queue.value);
      final wasPlaying = _player.playing;
      final currentIndex = _player.currentIndex ?? 0;
      final currentPosition = _player.position;

      final newQueue = <MediaItem>[
        ...oldQueue,
        ...validItems,
      ];

      try {
        await _setQueueSource(
          items: newQueue,
          initialIndex: oldQueue.isEmpty ? 0 : currentIndex,
          initialPosition: oldQueue.isEmpty
              ? Duration.zero
              : currentPosition,
          autoplay: wasPlaying,
        );
      } catch (error, stackTrace) {
        debugPrint('Adding audio queue items failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  Future<void> replaceQueueAndPlay({
    required List<MediaItem> items,
    int initialIndex = 0,
  }) async {
    await _ensureInitialized();

    final validItems = items
        .where((item) => item.id.trim().isNotEmpty)
        .toList(growable: false);

    if (validItems.isEmpty) {
      throw ArgumentError(
        'Audio queue must contain at least one valid item',
      );
    }

    final safeIndex =
        initialIndex.clamp(0, validItems.length - 1).toInt();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      try {
        await _setQueueSource(
          items: validItems,
          initialIndex: safeIndex,
          autoplay: true,
        );
      } catch (error, stackTrace) {
        debugPrint('Replacing audio queue failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      final oldQueue = List<MediaItem>.from(queue.value);

      if (index < 0 || index >= oldQueue.length) {
        return;
      }

      final currentIndex = _player.currentIndex ?? 0;
      final currentPosition = _player.position;
      final wasPlaying = _player.playing;

      oldQueue.removeAt(index);

      if (oldQueue.isEmpty) {
        await _player.stop();

        if (_disposed || _disposing) return;

        queue.add(const <MediaItem>[]);
        mediaItem.add(null);

        _broadcastState();
        _schedulePlaybackSnapshotSave(immediate: true);
        return;
      }

      final newIndex = index < currentIndex
          ? currentIndex - 1
          : currentIndex.clamp(0, oldQueue.length - 1).toInt();

      try {
        await _setQueueSource(
          items: oldQueue,
          initialIndex: newIndex,
          initialPosition: index == currentIndex
              ? Duration.zero
              : currentPosition,
          autoplay: wasPlaying,
        );
      } catch (error, stackTrace) {
        debugPrint('Removing audio queue item failed: $error');
        debugPrintStack(stackTrace: stackTrace);
        _broadcastState();
        rethrow;
      }
    });
  }
      // ============================================================
  // PUBLIC HELPERS
  // ============================================================

  Future<void> playUrl({
    required String url,
    String title = 'صوت من صاحبي AI',
    String? artist,
    String? album,
    Uri? artUri,
  }) async {
    final cleanUrl = url.trim();

    if (cleanUrl.isEmpty) {
      throw Exception('Audio URL is empty');
    }

    await playMediaItem(
      MediaItem(
        id: cleanUrl,
        title: title,
        artist: artist ?? 'صاحبي AI',
        album: album ?? 'صاحبي AI',
        artUri: artUri,
      ),
    );
  }

  Future<void> playLocalFile({
    required String path,
    String title = 'ملف صوتي',
    String? artist,
  }) async {
    await _ensureInitialized();

    final cleanPath = path.trim();

    if (cleanPath.isEmpty) {
      throw Exception('Audio file path is empty');
    }

    final file = File(cleanPath);

    if (!await file.exists()) {
      throw Exception('Audio file does not exist');
    }

    await playMediaItem(
      MediaItem(
        id: cleanPath,
        title: title,
        artist: artist ?? 'صاحبي AI',
        album: 'ملفات صوتية',
      ),
    );
  }

  Future<void> setSpeed(double speed) async {
    if (!speed.isFinite || speed <= 0) {
      return;
    }

    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      await _player.setSpeed(speed);
      _broadcastState();
    });
  }

  /// يغيّر مستوى صوت المستخدم.
  ///
  /// إذا كانت المقاطعة نشطة، يتغير المستوى المحفوظ
  /// ويظل الخفض المؤقت مطبقًا حتى انتهاء المقاطعة.
  Future<void> setVolume(double volume) async {
    await _ensureInitialized();

    return _runExclusive<void>(() async {
      if (_disposed || _disposing) return;

      final safeVolume =
          _volumeDucker.setUserVolume(volume);

      await _player.setVolume(safeVolume);
      _broadcastState();
    });
  }

  Duration get position => _player.position;
  Duration? get duration => _player.duration;

  bool get isPlaying => _player.playing;

  ProcessingState get processingState =>
      _player.processingState;

  bool get isInterruptionActive => _interruptionActive;

  bool get isMicrophoneCaptureActive =>
      _microphoneCaptureActive;

  /// مستوى الصوت الذي اختاره المستخدم.
  double get volume => _volumeDucker.userVolume;

  /// مستوى الصوت الفعلي بعد احتساب الخفض المؤقت.
  double get effectiveVolume =>
      _volumeDucker.effectiveVolume;

  @override
  Future<void> onTaskRemoved() async {
    // لا نوقف الصوت عند إزالة التطبيق من شاشة التطبيقات الأخيرة.
  }
      Future<void> disposeHandler() {
    final pendingDispose = _disposeFuture;

    if (pendingDispose != null) {
      return pendingDispose;
    }

    if (_disposed) {
      return Future<void>.value();
    }

    // يمنع استقبال عمليات جديدة أثناء الإغلاق.
    // جميع الاستدعاءات المتزامنة تنتظر نفس Future للتنظيف.
    _disposing = true;

    final future = _disposeInternal();
    _disposeFuture = future;
    return future;
  }

  Future<void> _disposeInternal() async {
    _snapshotTimer?.cancel();
    _snapshotTimer = null;

    // ننتظر التهيئة الحالية أولًا؛ فقد تكون تستعيد قائمة التشغيل
    // وتتعامل مع AudioPlayer خارج طابور العمليات المعتاد.
    final pendingInitialization = _initializationFuture;

    if (pendingInitialization != null) {
      try {
        await pendingInitialization;
      } catch (error, stackTrace) {
        debugPrint(
          'Audio initialization while disposing failed: $error',
        );
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    // لا نتخلص من AudioPlayer بينما توجد عملية تشغيل أو إيقاف
    // أو تغيير قائمة ما زالت تعمل داخل الطابور المتسلسل.
    final pendingOperations = _operationTail;

    try {
      await pendingOperations;
    } catch (error, stackTrace) {
      debugPrint(
        'Audio operations while disposing failed: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }

    // نحفظ أحدث حالة بعد اكتمال العمليات السابقة.
    await _persistPlaybackSnapshot();

    _disposed = true;
    _initialized = false;

    await _cancelInitializationSubscriptions();

    try {
      await _player.stop();
    } catch (error, stackTrace) {
      debugPrint('Audio stop during dispose failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    try {
      await _player.dispose();
    } catch (error, stackTrace) {
      debugPrint('Audio player dispose failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    _initializationFuture = null;
  }
}

// ============================================================
// AUDIO CONTROLLER
// ============================================================

class AudioController {
  AudioController._();

  static Sa7biAudioHandler? _handler;
  static bool _initialized = false;

  static final ValueNotifier<bool> isPlayingNotifier =
      ValueNotifier<bool>(false);

  static ValueNotifier<bool> get isPlaying =>
      isPlayingNotifier;

  static final ValueNotifier<Duration> position =
      ValueNotifier<Duration>(Duration.zero);

  static final ValueNotifier<Duration?> duration =
      ValueNotifier<Duration?>(null);

  static Stream<PlaybackState> get playbackStateStream {
    final currentHandler = _handler;

    if (currentHandler != null) {
      return currentHandler.playbackState;
    }

    return const Stream<PlaybackState>.empty();
  }

  static StreamSubscription<PlaybackState>?
      _playbackSubscription;

  static Future<Sa7biAudioHandler>? _initializationFuture;

  static Future<Sa7biAudioHandler> initialize() {
    final currentHandler = _handler;

    if (currentHandler != null && _initialized) {
      return Future<Sa7biAudioHandler>.value(currentHandler);
    }

    final pending = _initializationFuture;

    if (pending != null) {
      return pending;
    }

    final future = _initializeInternal();
    _initializationFuture = future;

    return future;
  }

  static Future<Sa7biAudioHandler> _initializeInternal() async {
    try {
      final handler = await AudioService.init(
        builder: () => Sa7biAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.sa7bi.ai.audio',
          androidNotificationChannelName: 'صاحبي AI - الصوت',
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          androidNotificationIcon: 'drawable/ic_audio_notification',
        ),
      );

      _handler = handler;
      _initialized = true;

      await _playbackSubscription?.cancel();

      _playbackSubscription =
          handler.playbackState.listen((state) {
        isPlayingNotifier.value = state.playing;
        position.value = state.updatePosition;

        final item = handler.mediaItem.value;

        if (item?.duration != null) {
          duration.value = item!.duration;
        } else {
          duration.value = handler.duration;
        }
      });

      return handler;
    } catch (error, stackTrace) {
      _handler = null;
      _initialized = false;

      debugPrint(
        'AudioController initialization failed: $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      rethrow;
    } finally {
      _initializationFuture = null;
    }
  }

  static Future<void> playUrl({
    required String url,
    String title = 'صوت من صاحبي AI',
    String? artist,
    String? album,
    Uri? artUri,
  }) async {
    final handler = await initialize();

    await handler.playUrl(
      url: url,
      title: title,
      artist: artist,
      album: album,
      artUri: artUri,
    );
  }

  static Future<void> playLocalFile({
    required String path,
    String title = 'ملف صوتي',
    String? artist,
  }) async {
    final handler = await initialize();

    await handler.playLocalFile(
      path: path,
      title: title,
      artist: artist,
    );
  }

  static Future<void> replaceQueueAndPlay(
    List<MediaItem> items, {
    int initialIndex = 0,
  }) async {
    final handler = await initialize();

    await handler.replaceQueueAndPlay(
      items: items,
      initialIndex: initialIndex,
    );
  }

  static Future<void> play() async {
    final handler = await initialize();
    await handler.play();
  }

  static Future<void> pause() async {
    final handler = await initialize();
    await handler.pause();
  }

  static Future<void> stop() async {
    final handler = await initialize();
    await handler.stop();
  }

  static Future<void> seek(Duration position) async {
    final handler = await initialize();
    await handler.seek(position);
  }

  static Future<void> fastForward() async {
    final handler = await initialize();
    await handler.fastForward();
  }

  static Future<void> rewind() async {
    final handler = await initialize();
    await handler.rewind();
  }

  static Future<void> next() async {
    final handler = await initialize();
    await handler.skipToNext();
  }

  static Future<void> previous() async {
    final handler = await initialize();
    await handler.skipToPrevious();
  }

  static Future<void> setSpeed(double speed) async {
    final handler = await initialize();
    await handler.setSpeed(speed);
  }

  static Future<void> setVolume(double volume) async {
    final handler = await initialize();
    await handler.setVolume(volume);
  }

  /// لا ننشئ مشغّلًا جديدًا لمجرد فتح الميكروفون.
  static Future<void> beginMicrophoneCapture() async {
    final currentHandler = _handler;

    if (currentHandler == null) {
      return;
    }

    await currentHandler.beginMicrophoneCapture();
  }

  static Future<void> endMicrophoneCapture() async {
    final currentHandler = _handler;

    if (currentHandler == null) {
      return;
    }

    await currentHandler.endMicrophoneCapture();
  }

  static Sa7biAudioHandler? get handler => _handler;
}

// ============================================================
// BACKWARD-COMPATIBLE WRAPPER
// ============================================================

class Sa7biAudioService {
  Sa7biAudioService._();

  static Future<Sa7biAudioHandler> initialize() {
    return AudioController.initialize();
  }

  static Future<void> playUrl({
    required String url,
    String title = 'صوت من صاحبي AI',
    String? artist,
    String? album,
    Uri? artUri,
  }) {
    return AudioController.playUrl(
      url: url,
      title: title,
      artist: artist,
      album: album,
      artUri: artUri,
    );
  }

  static Future<void> playLocalFile({
    required String path,
    String title = 'ملف صوتي',
    String? artist,
  }) {
    return AudioController.playLocalFile(
      path: path,
      title: title,
      artist: artist,
    );
  }

  static Future<void> play() => AudioController.play();

  static Future<void> pause() => AudioController.pause();

  static Future<void> stop() => AudioController.stop();

  static Future<void> seek(Duration position) {
    return AudioController.seek(position);
  }
}
