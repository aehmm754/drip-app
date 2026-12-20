import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'report_screen.dart';

/// الأسماء والإعدادات: إدارة الأسماء المحفوظة، العملة، والنسخ الاحتياطي.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _tab = 0; // 0 = الأسماء ، 1 = الإعدادات
  int _loadedRevision = -1;
  bool _loadingNames = true;
  bool _busy = false;
  List<NameEntry> _names = const <NameEntry>[];
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppController c = AppScope.of(context);
    if (c.revision != _loadedRevision) {
      _loadedRevision = c.revision;
      _loadNames(c);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadNames(AppController c) async {
    final List<NameEntry> names = await c.database.allNames();
    if (!mounted) return;
    setState(() {
      _names = names;
      _loadingNames = false;
    });
  }

  // ------------------------------------------------------------------ الأسماء

  Future<void> _addName() async {
    final AppController c = AppScope.of(context);
    final String? name = await showTextPrompt(
      context,
      title: 'إضافة اسم جديد',
      confirmText: 'إضافة',
    );
    if (name == null) return;
    await c.database.addName(name);
    c.dataChanged();
  }

  Future<void> _renameName(NameEntry entry) async {
    final AppController c = AppScope.of(context);
    final String? newName = await showTextPrompt(
      context,
      title: 'تعديل الاسم',
      initial: entry.name,
    );
    if (newName == null) return;
    await c.database.renameName(entry.id, newName);
    c.dataChanged();
  }

  Future<void> _deleteName(NameEntry entry) async {
    final AppController c = AppScope.of(context);
    final bool ok = await showConfirmDialog(
      context,
      title: 'حذف الاسم',
      message: entry.count > 0
          ? 'سيتم حذف الاسم "${entry.name}" من قائمة الاقتراحات فقط، وتبقى دفعاته (${entry.count}) محفوظة في الجرد.'
          : 'هل تريد حذف الاسم "${entry.name}" من القائمة؟',
      confirmText: 'حذف',
      destructive: true,
    );
    if (!ok) return;
    await c.database.deleteName(entry.id);
    c.dataChanged();
  }

  void _openPerson(NameEntry entry) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => ReportScreen(initialPerson: entry.name, initialAll: true),
      ),
    );
  }

  // ------------------------------------------------------ النسخ الاحتياطي

  Future<void> _backup() async {
    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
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
      messenger.showSnackBar(SnackBar(content: Text('تعذر إنشاء النسخة الاحتياطية: $e')));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restore() async {
    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await showConfirmDialog(
      context,
      title: 'استعادة نسخة احتياطية',
      message:
          'سيتم استبدال كل الدفعات والأسماء الحالية بمحتوى النسخة الاحتياطية التي تختارها.\n\nهل تريد المتابعة؟',
      confirmText: 'اختيار الملف',
      destructive: true,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final List<int>? bytes = result.files.single.bytes;
      if (bytes == null) {
        throw const FormatException('تعذرت قراءة الملف');
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(bytes));
      } catch (_) {
        throw const FormatException('هذا الملف ليس نسخة احتياطية صالحة');
      }
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('ملف النسخة الاحتياطية غير صالح');
      }
      final int count = await c.database.importAll(decoded);
      await c.reloadFromDatabase();
      messenger.showSnackBar(SnackBar(content: Text('تمت استعادة البيانات بنجاح ($count دفعة مصاريف + المبيعات والإنتاج)')));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذرت الاستعادة: $e')));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ------------------------------------------------------------------- الواجهة

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: brandAppBar('الأسماء والإعدادات'),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(
                    value: 0,
                    label: Text('الأسماء'),
                    icon: Icon(Icons.people_alt_outlined),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    label: Text('الإعدادات'),
                    icon: Icon(Icons.settings_outlined),
                  ),
                ],
                selected: <int>{_tab},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.navy,
                  selectedBackgroundColor: AppColors.navy,
                  selectedForegroundColor: AppColors.orange,
                  side: const BorderSide(color: AppColors.navy, width: 1.4),
                  minimumSize: const Size.fromHeight(50),
                  textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
                ),
                onSelectionChanged: (Set<int> s) => setState(() => _tab = s.first),
              ),
            ),
          ),
          Expanded(child: _tab == 0 ? _buildNames() : _buildSettings()),
        ],
      ),
    );
  }

  Widget _buildNames() {
    if (_loadingNames) {
      return const Center(child: CircularProgressIndicator());
    }
    final String q = normalizeName(_searchCtrl.text);
    final List<NameEntry> shown = q.isEmpty
        ? _names
        : _names.where((NameEntry n) => normalizeName(n.name).contains(q)).toList();

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        TextField(
          controller: _searchCtrl,
          onChanged: (String _) => setState(() {}),
          style: const TextStyle(fontSize: 17),
          decoration: fieldDecoration(label: 'بحث في الأسماء', icon: Icons.search),
        ),
        const SizedBox(height: 10),
        SectionTitle(
          'الأسماء المحفوظة (${_names.length})',
          trailing: TextButton.icon(
            onPressed: _addName,
            icon: const Icon(Icons.add),
            label: const Text('إضافة اسم'),
          ),
        ),
        if (shown.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.people_outline,
              message: _names.isEmpty
                  ? 'لا توجد أسماء بعد.\nتُحفظ الأسماء تلقائياً عند تسجيل أول دفعة.'
                  : 'لا توجد أسماء مطابقة للبحث.',
            ),
          )
        else
          for (final NameEntry n in shown) _buildNameTile(n),
      ],
    );
  }

  Widget _buildNameTile(NameEntry n) {
    final String initial = n.name.isEmpty ? '?' : n.name.substring(0, 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.line),
        ),
        child: ListTile(
        onTap: () => _openPerson(n),
        leading: CircleAvatar(
          backgroundColor: AppColors.navy,
          child: Text(
            initial,
            style: const TextStyle(
              color: AppColors.orange,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
        ),
        title: Text(
          n.name,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          n.count == 0 ? 'لا توجد عمليات' : '${n.count} عملية',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        trailing: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: AppColors.muted),
          onSelected: (String v) {
            if (v == 'show') {
              _openPerson(n);
            } else if (v == 'rename') {
              _renameName(n);
            } else if (v == 'delete') {
              _deleteName(n);
            }
          },
          itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
            const PopupMenuItem<String>(value: 'show', child: Text('عرض دفعاته')),
            const PopupMenuItem<String>(value: 'rename', child: Text('تعديل الاسم')),
            const PopupMenuItem<String>(value: 'delete', child: Text('حذف')),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildSettings() {
    final AppController c = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        const SectionTitle('العملة'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'العملة الافتراضية للدفعات الجديدة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: <Widget>[
                  for (final String code in AppCurrency.all)
                    ChoiceChip(
                      label: Text(
                        '${AppCurrency.label(code)} (${AppCurrency.symbol(code)})',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.currency == code ? Colors.white : AppColors.text,
                        ),
                      ),
                      selected: c.currency == code,
                      showCheckmark: false,
                      selectedColor: AppColors.navy,
                      backgroundColor: Colors.white,
                      onSelected: (bool _) => c.setCurrency(code),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'يمكنك تغيير العملة لكل دفعة عند تسجيلها. الجرد يعرض مجموع كل عملة على حدة، '
                'فلا يختلط الدولار بالليرة.',
                style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const SectionTitle('النسخ الاحتياطي'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'بياناتك محفوظة على هذا الجهاز فقط. أنشئ نسخة احتياطية واحفظها (على واتساب أو '
                'الملفات أو درايف) لتستعيدها عند تغيير الهاتف.',
                style: TextStyle(fontSize: 14, height: 1.6),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _busy ? null : _backup,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.backup_outlined),
                label: const Text('إنشاء نسخة احتياطية'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : _restore,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  minimumSize: const Size.fromHeight(52),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  side: const BorderSide(color: AppColors.navy, width: 1.4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.restore),
                label: const Text('استعادة نسخة احتياطية'),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const SectionTitle('عن التطبيق'),
        const AppCard(
          child: Text(
            'مكبس الصحن - الإصدار 1.0.0\n'
            'يعمل بالكامل بدون إنترنت، وجميع السجلات محفوظة محلياً على جهازك.',
            style: TextStyle(fontSize: 14, height: 1.7, color: AppColors.muted),
          ),
        ),
      ],
    );
  }
}
