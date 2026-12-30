import 'dart:async';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../voice/speech_service.dart';
import 'common.dart';

enum _VoiceState { starting, listening, error, typing }

/// نافذة التسجيل بالصوت. ترجع نصوص التعرف (الأفضل أولاً) أو null عند الإلغاء.
class VoiceSheet extends StatefulWidget {
  const VoiceSheet({super.key, this.phrases = const <String>[], this.startTyping = false});

  /// أسماء وكلمات تساعد التعرف على الصوت.
  final List<String> phrases;
  final bool startTyping;

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<VoiceSheet> with SingleTickerProviderStateMixin {
  final SpeechService _speech = SpeechService.instance;
  final TextEditingController _typed = TextEditingController();
  late final AnimationController _pulse;
  _VoiceState _state = _VoiceState.starting;
  String _text = '';
  List<String> _alts = const <String>[];
  String _error = '';
  double _level = 0;
  bool _finished = false;
  Timer? _silenceTimer;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
    if (widget.startTyping) {
      _state = _VoiceState.typing;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _speech.onStatus = null;
    _speech.onError = null;
    if (_speech.isListening) _speech.cancel();
    _pulse.dispose();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _state = _VoiceState.starting;
      _text = '';
      _alts = const <String>[];
      _finished = false;
    });
    _speech.onStatus = _onStatus;
    _speech.onError = _onError;
    final bool ok = await _speech.init();
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _state = _VoiceState.error;
        _error = 'التسجيل بالصوت مو متاح على هالجهاز، أو ما سمحت للتطبيق يستعمل المايك.\n'
            'تأكد إنو تطبيق Google موجود، أو اكتب العملية بالكتابة.';
      });
      return;
    }
    final AppController c = AppScope.read(context);
    final String locale = _speech.pickLocale(c.speechLocale);
    setState(() => _state = _VoiceState.listening);
    try {
      await _speech.start(
        localeId: locale,
        phrases: widget.phrases,
        onLevel: (double l) {
          if (mounted) setState(() => _level = l);
        },
        onResult: (List<String> alts, bool isFinal) {
          if (!mounted || _finished) return;
          setState(() {
            _alts = alts;
            _text = alts.isEmpty ? '' : alts.first;
          });
          if (isFinal && _text.trim().isNotEmpty) _finish();
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _VoiceState.error;
        _error = 'تعذر بدء التسجيل: $e';
      });
    }
  }

  void _onStatus(String status) {
    if (!mounted || _finished) return;
    if (status == 'done' || status == 'notListening') {
      // ننتظر لحظة لأن النتيجة النهائية قد تصل بعد الحالة
      _silenceTimer?.cancel();
      _silenceTimer = Timer(const Duration(milliseconds: 700), () {
        if (!mounted || _finished) return;
        if (_text.trim().isNotEmpty) {
          _finish();
        } else if (_state == _VoiceState.listening) {
          setState(() {
            _state = _VoiceState.error;
            _error = 'ما سمعت شي. اضغط «جرّب مرة تانية» واحكي بعد ما يظهر «عم اسمعك».';
          });
        }
      });
    }
  }

  void _onError(String error, bool permanent) {
    if (!mounted || _finished) return;
    if (_text.trim().isNotEmpty) {
      _finish();
      return;
    }
    String msg;
    if (error.contains('permission')) {
      msg = 'لازم تسمح للتطبيق يستعمل المايك من إعدادات الموبايل.';
    } else if (error.contains('network')) {
      msg = 'التعرف على الصوت محتاج إنترنت. اكتب العملية بالكتابة، أو نزّل اللغة العربية للتعرف بدون إنترنت من إعدادات Google.';
    } else if (error.contains('no_match') || error.contains('speech_timeout')) {
      msg = 'ما فهمت الكلام. احكي بصوت واضح وجرّب مرة تانية.';
    } else if (error.contains('busy')) {
      msg = 'خدمة الصوت مشغولة، جرّب بعد لحظة.';
    } else {
      msg = 'صار خطأ بالتعرف على الصوت ($error).';
    }
    setState(() {
      _state = _VoiceState.error;
      _error = msg;
    });
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _speech.stop();
    final List<String> result = _alts.isNotEmpty ? _alts : <String>[_text];
    Navigator.of(context).pop(result);
  }

  Future<void> _stopAndUse() async {
    if (_text.trim().isEmpty) {
      await _speech.cancel();
      if (mounted) Navigator.of(context).pop();
      return;
    }
    _finish();
  }

  void _switchToTyping() {
    _speech.cancel();
    setState(() {
      _state = _VoiceState.typing;
      _typed.text = _text;
    });
  }

  void _submitTyped() {
    final String t = _typed.text.trim();
    if (t.isEmpty) return;
    _finished = true;
    Navigator.of(context).pop(<String>[t]);
  }

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + keyboard),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              _state == _VoiceState.typing ? 'اكتب العملية' : 'احكي العملية',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy),
            ),
            const SizedBox(height: 14),
            if (_state == _VoiceState.typing) ..._buildTyping() else ..._buildListening(),
            const SizedBox(height: 14),
            const _Examples(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildListening() {
    final bool listening = _state == _VoiceState.listening;
    final double scale = 1 + ((_level.clamp(0, 10)) / 10) * 0.35;
    return <Widget>[
      Center(
        child: SizedBox(
          width: 150,
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              if (listening)
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (BuildContext context, Widget? child) {
                    final double t = _pulse.value;
                    return Container(
                      width: 96 + 54 * t,
                      height: 96 + 54 * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.orange.withAlpha(((1 - t) * 90).round()),
                      ),
                    );
                  },
                ),
              AnimatedScale(
                scale: listening ? scale : 1,
                duration: const Duration(milliseconds: 120),
                child: Material(
                  color: _state == _VoiceState.error ? AppColors.muted : AppColors.orange,
                  shape: const CircleBorder(),
                  elevation: 3,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: listening ? _stopAndUse : _start,
                    child: SizedBox(
                      width: 96,
                      height: 96,
                      child: Icon(
                        listening ? Icons.mic_rounded : (_state == _VoiceState.error ? Icons.mic_off_rounded : Icons.mic_none_rounded),
                        color: Colors.white,
                        size: 46,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        switch (_state) {
          _VoiceState.starting => 'لحظة...',
          _VoiceState.listening => _text.isEmpty ? 'عم اسمعك... احكي' : 'عم اسمعك',
          _VoiceState.error => '',
          _VoiceState.typing => '',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, color: AppColors.muted),
      ),
      if (_text.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(_text, style: const TextStyle(fontSize: 17, height: 1.5, color: AppColors.text)),
        ),
      if (_state == _VoiceState.error)
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.danger.withAlpha(20),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(_error, style: const TextStyle(fontSize: 14.5, height: 1.5, color: AppColors.danger)),
        ),
      const SizedBox(height: 14),
      Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _switchToTyping,
              icon: const Icon(Icons.keyboard_rounded),
              label: const Text('اكتب بدل الحكي'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.navy,
                minimumSize: const Size.fromHeight(50),
                side: const BorderSide(color: AppColors.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: listening ? _stopAndUse : _start,
              icon: Icon(listening ? Icons.check_rounded : Icons.refresh_rounded),
              label: Text(listening ? 'خلصت' : 'جرّب مرة تانية'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildTyping() {
    return <Widget>[
      TextField(
        controller: _typed,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        style: const TextStyle(fontSize: 17, height: 1.5),
        decoration: fieldDecoration(
          label: 'اكتب مثل ما بتحكي',
          hint: 'مثال: سلمت أبو خالد مليون ونص حق بحص',
        ),
        onSubmitted: (String _) => _submitTyped(),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _submitTyped,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('افهم العملية'),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      TextButton.icon(
        onPressed: _start,
        icon: const Icon(Icons.mic_rounded),
        label: const Text('رجوع للتسجيل بالصوت'),
      ),
    ];
  }
}

class _Examples extends StatelessWidget {
  const _Examples();

  static const List<String> _items = <String>[
    'سلّمت أبو خالد مليون ونص حق بحص',
    'قبضت من أبو محمود مليونين',
    'استلمت من معمل عدرا 100 كيس شمينتو بـ 4 مليون',
    'بعت أبو أحمد 1200 بلوك 12 القطعة بـ 2600',
    'أنتجنا اليوم 3000 بلوك 15',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('أمثلة:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.muted)),
          const SizedBox(height: 4),
          for (final String e in _items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('• $e', style: const TextStyle(fontSize: 13.5, color: AppColors.text)),
            ),
        ],
      ),
    );
  }
}
