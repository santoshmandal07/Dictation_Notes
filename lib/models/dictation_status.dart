enum DictationStatus {
  idle,
  initializing,
  listening,
  paused,
  unavailable,
  error,
}

extension DictationStatusLabel on DictationStatus {
  String get label {
    switch (this) {
      case DictationStatus.idle:
        return 'Ready';
      case DictationStatus.initializing:
        return 'Starting…';
      case DictationStatus.listening:
        return 'Listening';
      case DictationStatus.paused:
        return 'Paused';
      case DictationStatus.unavailable:
        return 'Speech unavailable';
      case DictationStatus.error:
        return 'Needs attention';
    }
  }
}

enum DictationStartResult {
  started,
  permissionDenied,
  permissionPermanentlyDenied,
  unavailable,
  error,
}

enum SpeechStatusEvent { listening, notListening, done }

class SpeechFailure {
  const SpeechFailure({
    required this.code,
    required this.permanent,
    this.message,
  });

  final String code;
  final bool permanent;
  final String? message;

  bool get isTransient =>
      code == 'error_no_match' ||
      code == 'error_speech_timeout' ||
      code == 'error_network_timeout' ||
      code == 'error_retry';

  bool get isPermission => code == 'error_permission';

  bool get isAudio => code == 'error_audio_error';

  bool get isNetwork =>
      code == 'error_network' ||
      code == 'error_network_timeout' ||
      code == 'error_server' ||
      code == 'error_server_disconnected' ||
      code == 'error_too_many_requests';

  bool get isBusy => code == 'error_busy';

  String get friendlyMessage {
    if (isPermission) {
      return 'Microphone or speech recognition permission is blocked. '
          'Open device settings and allow access.';
    }
    if (isAudio) {
      return 'The microphone is unavailable. Check that no other app is '
          'using it, then resume listening.';
    }
    if (isNetwork) {
      return 'The speech service lost its connection. Check your internet '
          'connection or download an offline speech pack.';
    }
    if (code == 'error_language_not_supported' ||
        code == 'error_language_unavailable') {
      return 'The selected speech language is unavailable. Install its '
          'offline speech pack or choose another language.';
    }
    if (code == 'error_speech_recognizer_disabled') {
      return 'Speech recognition is turned off for this device. Enable it in '
          'settings and try again.';
    }
    if (isBusy) {
      return 'The speech recognizer is busy. Listening will retry shortly.';
    }
    if (isTransient) {
      return 'No speech was detected. Listening again…';
    }
    return message?.isNotEmpty == true
        ? message!
        : 'Speech recognition stopped unexpectedly.';
  }
}

class SpeechLocale {
  const SpeechLocale({required this.id, required this.name});

  final String id;
  final String name;
}

enum PermissionOutcome { granted, denied, permanentlyDenied, restricted }
