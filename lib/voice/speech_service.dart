import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// خدمة التعرف على الصوت (تستعمل خدمة Google الموجودة على الجهاز).
class SpeechService {
  SpeechService._();

  static final SpeechService instance = SpeechService._();

  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  List<LocaleName> _locales = <LocaleName>[];

  void Function(String status)? onStatus;
  void Function(String error, bool permanent)? onError;

  bool get isReady => _ready;
  bool get isListening => _stt.isListening;

  Future<bool> init() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onStatus: (String s) => onStatus?.call(s),
        onError: (SpeechRecognitionError e) => onError?.call(e.errorMsg, e.permanent),
      );
    } catch (_) {
      _ready = false;
    }
    if (_ready) {
      try {
        _locales = await _stt.locales();
      } catch (_) {
        _locales = <LocaleName>[];
      }
    }
    return _ready;
  }

  /// اللغات العربية المتوفرة على الجهاز.
  List<LocaleName> get arabicLocales =>
      _locales.where((LocaleName l) => l.localeId.toLowerCase().startsWith('ar')).toList();

  /// (المعرّف، الاسم) لكل لغة عربية.
  List<(String, String)> get arabicLocaleNames =>
      <(String, String)>[for (final LocaleName l in arabicLocales) (l.localeId, l.name)];

  /// يختار لهجة عربية (الشامية أولاً).
  String pickLocale(String? preferred) {
    if (preferred != null && _locales.any((LocaleName l) => l.localeId == preferred)) return preferred;
    final List<LocaleName> ar = arabicLocales;
    const List<String> order = <String>['SY', 'LB', 'JO', 'PS', 'IQ', 'SA', 'AE', 'KW', 'EG'];
    for (final String region in order) {
      for (final LocaleName l in ar) {
        if (l.localeId.toUpperCase().replaceAll('-', '_').endsWith('_$region')) return l.localeId;
      }
    }
    if (ar.isNotEmpty) return ar.first.localeId;
    return preferred ?? 'ar_SA';
  }

  /// [phrases] أسماء وكلمات متوقعة (محجوزة لنسخة أحدث من خدمة الصوت تدعم تحيّز التعرف).
  Future<void> start({
    required void Function(List<String> alternatives, bool isFinal) onResult,
    void Function(double level)? onLevel,
    String? localeId,
    List<String> phrases = const <String>[],
  }) async {
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) {
        final List<String> alts = <String>[];
        void add(String s) {
          final String t = s.trim();
          if (t.isNotEmpty && !alts.contains(t)) alts.add(t);
        }

        add(r.recognizedWords);
        for (final SpeechRecognitionWords a in r.alternates) {
          add(a.recognizedWords);
        }
        onResult(alts, r.finalResult);
      },
      onSoundLevelChange: onLevel,
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(seconds: 45),
        localeId: localeId,
      ),
    );
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  Future<void> cancel() async {
    try {
      await _stt.cancel();
    } catch (_) {}
  }
}
