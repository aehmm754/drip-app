import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/number_input_formatter.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../voice/speech_service.dart';
import 'common.dart';
import 'dialogs.dart';

/// الإعدادات: العملة، أسعار البلوك، لغة الصوت، والنسخ الاحتياطي.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final Map<String, TextEditingController> _cost = <String, TextEditingController>{};
  final Map<String, TextEditingController> _price = <String, TextEditingController>{};
  final Map<String, TextEditingController> _cap = <String, TextEditingController>{};
  final TextEditingController _tripFee = TextEditingController();
  bool _busy = false;
  bool _loaded = false;
  List<(String, String)> _locales = const <(String, String)>[];
  bool _speechChecked = false;

  @override
  void initState() {
    super.initState();
    for (final BlockProduct b in BlockProduct.all) {
      _cost[b.key] = TextEditingController();
      _price[b.key] = TextEditingController();
      _cap[b.key] = TextEditingController();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadDefaults();
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      ..._cost.values,
      ..._price.values,
      ..._cap.values,
      _tripFee,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadDefaults() async {
    final AppController c = AppScope.read(context);
    String fmt(double? v) => v == null || v <= 0 ? '' : formatNumber(v);
    for (final BlockProduct b in BlockProduct.all) {
      final SaleDefaults d = await c.saleDefaults(b.key);
      _cost[b.key]!.text = fmt(d.cost);
      _price[b.key]!.text = fmt(d.price);
      _cap[b.key]!.text = d.capacity == null ? '' : formatNumber(d.capacity!.toDouble());
      if (b == BlockProduct.b12) _tripFee.text = fmt(d.tripFee);
    }
    if (mounted) setState(() {});
  }

  Future<void> _saveDefaults() async {
    final AppController c = AppScope.read(context);
    Future<void> put(String key, String text) async {
      final double? v = parseAmount(text);
      await c.database.setSetting(key, v == null || v <= 0 ? null : v.toString());
    }

    for (final BlockProduct b in BlockProduct.all) {
      await put('sale_cost_${b.key}', _cost[b.key]!.text);
      await put('sale_price_${b.key}', _price[b.key]!.text);
      await put('sale_truck_${b.key}', _cap[b.key]!.text);
    }
    await put('sale_trip_fee', _tripFee.text);
    if (mounted) showSnack(context, 'تم حفظ الأسعار');
  }

  Future<void> _checkSpeech() async {
    final SpeechService s = SpeechService.instance;
    final bool ok = await s.init();
    if (!mounted) return;
    setState(() {
      _speechChecked = true;
      _locales = ok ? s.arabicLocaleNames : const <(String, String)>[];
    });
    if (!ok) showSnack(context, 'التسجيل بالصوت مو متاح على هالجهاز');
  }

  // ------------------------------------------------------ النسخ الاحتياطي

  Future<void> _backup() async {
    final AppController c = AppScope.read(context);
    setState(() => _busy = true);
    try {
      final Map<String, Object?> data = await c.database.exportAll();
      final String json = const JsonEncoder.withIndent('  ').convert(data);
      final Directory dir = await getTemporaryDirectory();
      final DateTime now = DateTime.now();
      final String fileName =
          'makbas_alsahn_backup_${now.year}-${two(now.month)}-${two(now.day)}_${two(now.hour)}${two(now.minute)}.json';
      final File file = File(p.join(dir.path, fileName));
      await file.writeAsString(json, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'application/json')],
          subject: 'نسخة احتياطية - مكبس الصحن',
          text: 'نسخة احتياطية من بيانات تطبيق مكبس الصحن',
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر إنشاء النسخة الاحتياطية: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final AppController c = AppScope.read(context);
    final bool ok = await showConfirmDialog(
      context,
      title: 'استعادة نسخة احتياطية',
      message: 'رح تنحذف كل البيانات الحالية وتنحط مكانها بيانات النسخة اللي بتختارها.\n'
          'بتقدر تستعيد نسخ التطبيق القديمة كمان.\n\nمتأكد؟',
      confirmText: 'اختيار الملف',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
      if (result == null || result.files.isEmpty) return;
      final List<int>? bytes = result.files.single.bytes;
      if (bytes == null) throw const FormatException('تعذرت قراءة الملف');
      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(bytes));
      } catch (_) {
        throw const FormatException('هذا الملف ليس نسخة احتياطية صالحة');
      }
      if (decoded is! Map<String, dynamic>) throw const FormatException('ملف النسخة الاحتياطية غير صالح');
      final int count = await c.database.importAll(decoded);
      await c.reloadFromDatabase();
      await _loadDefaults();
      if (mounted) showSnack(context, 'تمت الاستعادة: $count عملية');
    } on FormatException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (e) {
      if (mounted) showSnack(context, 'تعذرت الاستعادة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------ الواجهة

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    return Scaffold(
      appBar: plainAppBar('الإعدادات'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          const SectionHeader('العملة الافتراضية'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    for (final String code in AppCurrency.all)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoicePill(
                          label: '${AppCurrency.label(code)} (${AppCurrency.symbol(code)})',
                          selected: c.currency == code,
                          onTap: () => c.setCurrency(code),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'بتقدر تغيّر العملة لكل عملية وقت التسجيل. المجاميع بتنحسب لكل عملة لحال.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
                ),
              ],
            ),
          ),
          const SectionHeader('أسعار البلوك الافتراضية'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'بتنعبّى لحالها بالبيع (وبتتحدّث من آخر بيعة).',
                  style: TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                for (final BlockProduct b in BlockProduct.all) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(b.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: b.color)),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Expanded(child: _num(_price[b.key]!, 'سعر القطعة')),
                      const SizedBox(width: 8),
                      Expanded(child: _num(_cost[b.key]!, 'كلفة القطعة')),
                      const SizedBox(width: 8),
                      Expanded(child: _num(_cap[b.key]!, 'حمولة السيارة')),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                _num(_tripFee, 'أجرة النقلة الافتراضية'),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saveDefaults,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('حفظ الأسعار'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('التسجيل بالصوت'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'الصوت بيشتغل بخدمة Google على الموبايل، وعادةً بدها إنترنت. '
                  'إذا نزّلت اللغة العربية للاستخدام بدون إنترنت من إعدادات Google بيشتغل بدون نت. '
                  'كل البيانات بتضل محفوظة على الموبايل.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.6),
                ),
                const SizedBox(height: 10),
                if (!_speechChecked)
                  OutlinedButton.icon(
                    onPressed: _checkSpeech,
                    icon: const Icon(Icons.record_voice_over_rounded),
                    label: const Text('اختيار لهجة التعرف'),
                  )
                else if (_locales.isEmpty)
                  const Text('ما لقيت لغات عربية على الجهاز، رح نستعمل العربية العامة.',
                      style: TextStyle(fontSize: 13.5))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoicePill(
                        label: 'تلقائي (الشامي أولاً)',
                        selected: c.speechLocale == null,
                        onTap: () => c.setSpeechLocale(null),
                      ),
                      for (final (String id, String name) in _locales)
                        ChoicePill(
                          label: name,
                          selected: c.speechLocale == id,
                          onTap: () => c.setSpeechLocale(id),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SectionHeader('النسخ الاحتياطي'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'اعمل نسخة احتياطية وابعتها لنفسك (واتساب أو Drive). '
                  'قبل ما تحذف التطبيق أو تنقل لموبايل جديد، استعيدها من هون.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.6),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _busy ? null : _backup,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('إنشاء نسخة احتياطية'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    foregroundColor: AppColors.navyDark,
                    minimumSize: const Size.fromHeight(50),
                    textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _restore,
                  icon: const Icon(Icons.restore_rounded),
                  label: const Text('استعادة نسخة احتياطية'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    minimumSize: const Size.fromHeight(50),
                    side: const BorderSide(color: AppColors.navy),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
              ],
            ),
          ),
          const SectionHeader('حول التطبيق'),
          const AppCard(
            child: Text(
              'مكبس الصحن — دفتر المصاريف والمبيعات والإنتاج والحسابات.\n'
              'كل البيانات محفوظة على الموبايل فقط.',
              style: TextStyle(fontSize: 13.5, color: AppColors.muted, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _num(TextEditingController c, String label) {
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const <TextInputFormatter>[ThousandsInputFormatter()],
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      decoration: fieldDecoration(label: label),
    );
  }
}
