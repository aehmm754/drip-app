import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/category.dart';
import '../models/payment.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/number_input_formatter.dart';
import '../widgets/common.dart';
import '../widgets/date_time_picker.dart';

/// شاشة إضافة دفعة جديدة (أو تعديل دفعة موجودة).
class AddPaymentScreen extends StatefulWidget {
  const AddPaymentScreen({super.key, required this.category, this.editing});

  final PaymentCategory category;
  final Payment? editing;

  @override
  State<AddPaymentScreen> createState() => _AddPaymentScreenState();
}

class _AddPaymentScreenState extends State<AddPaymentScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _detailsCtrl = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  String? _currency;
  DateTime? _customDate;
  late DateTime _openedAt;
  List<String> _suggestions = const <String>[];
  int _suggestSeq = 0;
  bool _suppressSuggest = false;
  bool _saving = false;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    final Payment? e = widget.editing;
    if (e != null) {
      _nameCtrl.text = e.name;
      _amountCtrl.text = formatNumber(e.amount);
      _detailsCtrl.text = e.details ?? '';
      _customDate = e.paidAt;
      _currency = e.currency;
    }
    _nameCtrl.addListener(_onNameChanged);
    _nameFocus.addListener(_onNameFocusChanged);
  }

  @override
  void dispose() {
    _nameCtrl.removeListener(_onNameChanged);
    _nameFocus.removeListener(_onNameFocusChanged);
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _detailsCtrl.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ الاقتراحات

  void _onNameChanged() {
    if (_suppressSuggest) {
      _suppressSuggest = false;
      return;
    }
    _refreshSuggestions();
  }

  void _onNameFocusChanged() {
    if (_nameFocus.hasFocus) {
      _refreshSuggestions();
    }
  }

  Future<void> _refreshSuggestions() async {
    final int seq = ++_suggestSeq;
    final String text = _nameCtrl.text;
    final AppController c = AppScope.of(context);
    final List<String> result = await c.database.suggestNames(text, widget.category.key);
    if (!mounted || seq != _suggestSeq) return;
    final bool onlyExact = result.length == 1 && normalizeName(result.first) == normalizeName(text);
    setState(() => _suggestions = onlyExact ? const <String>[] : result);
  }

  void _pickSuggestion(String name) {
    if (_nameCtrl.text != name) {
      _suppressSuggest = true;
      _nameCtrl.value = TextEditingValue(
        text: name,
        selection: TextSelection.collapsed(offset: name.length),
      );
    }
    setState(() => _suggestions = const <String>[]);
  }

  // ---------------------------------------------------------------- التاريخ

  Future<void> _pickDate() async {
    final DateTime initial = _customDate ?? DateTime.now();
    final DateTime? picked = await showAppDateTimePicker(
      context,
      initial: initial,
      title: widget.category.dateLabel,
      accent: widget.category.color,
    );
    if (picked != null && mounted) {
      setState(() => _customDate = picked);
    }
  }

  // ------------------------------------------------------------------ الحفظ

  Future<void> _save({required bool addAnother}) async {
    if (_saving) return;
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);

    final double amount = parseAmount(_amountCtrl.text) ?? 0;
    final String details = _detailsCtrl.text.trim();

    setState(() => _saving = true);
    try {
      final Payment payment = Payment(
        id: widget.editing?.id,
        category: widget.category.key,
        name: cleanName(_nameCtrl.text),
        amount: amount,
        currency: _currency ?? c.currency,
        details: details.isEmpty ? null : details,
        paidAt: _customDate ?? DateTime.now(),
      );
      if (_isEditing) {
        await c.database.updatePayment(payment);
      } else {
        await c.database.insertPayment(payment);
      }
      c.dataChanged();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(_isEditing ? 'تم تعديل الدفعة' : 'تم حفظ الدفعة')),
        );
      if (addAnother && !_isEditing) {
        _suppressSuggest = true;
        _nameCtrl.clear();
        _amountCtrl.clear();
        _detailsCtrl.clear();
        form.reset();
        setState(() {
          _customDate = null;
          _openedAt = DateTime.now();
          _suggestions = const <String>[];
        });
        _nameFocus.requestFocus();
      } else {
        navigator.pop();
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ------------------------------------------------------------------ الواجهة

  @override
  Widget build(BuildContext context) {
    final PaymentCategory cat = widget.category;
    final Color color = cat.color;
    final AppController c = AppScope.of(context);
    final String currency = _currency ?? c.currency;

    return Scaffold(
      appBar: brandAppBar(
        _isEditing ? 'تعديل دفعة - ${cat.shortTitle}' : 'دفعة جديدة - ${cat.shortTitle}',
        color: color,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              // ---- اسم المستلم
              TextFormField(
                controller: _nameCtrl,
                focusNode: _nameFocus,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                decoration: fieldDecoration(
                  label: 'اسم المستلم *',
                  icon: Icons.person_outline,
                  color: color,
                ),
                validator: (String? v) {
                  if (cleanName(v ?? '').isEmpty) return 'اسم المستلم مطلوب';
                  return null;
                },
              ),
              if (_suggestions.isNotEmpty) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Text(
                    _nameCtrl.text.trim().isEmpty ? 'آخر الأسماء المستخدمة:' : 'اقتراحات:',
                    style: const TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final String s in _suggestions)
                      ActionChip(
                        avatar: Icon(Icons.person_outline, size: 18, color: color),
                        label: Text(
                          s,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        backgroundColor: color.withAlpha(22),
                        side: BorderSide(color: color.withAlpha(90)),
                        onPressed: () => _pickSuggestion(s),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),

              // ---- المبلغ
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const <TextInputFormatter>[ThousandsInputFormatter()],
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                decoration: fieldDecoration(
                  label: 'المبلغ المدفوع *',
                  hint: '1,500,000',
                  icon: Icons.payments_outlined,
                  color: color,
                ),
                validator: (String? v) {
                  final double? a = parseAmount(v ?? '');
                  if (a == null || a <= 0) return 'أدخل مبلغاً صحيحاً';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  const Text('العملة:', style: TextStyle(fontSize: 15, color: AppColors.muted)),
                  for (final String code in AppCurrency.all)
                    ChoiceChip(
                      label: Text(
                        '${AppCurrency.label(code)} (${AppCurrency.symbol(code)})',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: currency == code ? Colors.white : AppColors.text,
                        ),
                      ),
                      selected: currency == code,
                      showCheckmark: false,
                      selectedColor: color,
                      backgroundColor: Colors.white,
                      onSelected: (bool _) => setState(() => _currency = code),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // ---- الكمية / التفاصيل
              TextFormField(
                controller: _detailsCtrl,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.newline,
                style: const TextStyle(fontSize: 17),
                decoration: fieldDecoration(
                  label: 'الكمية / التفاصيل (اختياري)',
                  hint: cat.detailsHint,
                  icon: Icons.notes,
                  color: color,
                ),
              ),
              const SizedBox(height: 16),

              // ---- التاريخ والوقت
              _buildDateCard(color, cat),
              const SizedBox(height: 24),

              // ---- الحفظ
              FilledButton.icon(
                onPressed: _saving ? null : () => _save(addAnother: false),
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(60),
                  textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_outline, size: 26),
                label: Text(_isEditing ? 'حفظ التعديل' : 'حفظ الدفعة'),
              ),
              if (!_isEditing) ...<Widget>[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _saving ? null : () => _save(addAnother: true),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: color,
                    side: BorderSide(color: color, width: 1.5),
                    minimumSize: const Size.fromHeight(52),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('حفظ وإضافة دفعة أخرى'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateCard(Color color, PaymentCategory cat) {
    final bool auto = _customDate == null;
    final DateTime shown = _customDate ?? _openedAt;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _pickDate,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Icon(Icons.calendar_month, color: color, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      cat.dateLabel,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    Text(
                      formatDateTime(shown),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      auto ? 'يُسجَّل تلقائياً لحظة الحفظ' : 'تم تحديده يدوياً',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              if (!auto && !_isEditing)
                IconButton(
                  tooltip: 'إعادة للوقت التلقائي',
                  onPressed: () => setState(() => _customDate = null),
                  icon: const Icon(Icons.restart_alt, color: AppColors.muted),
                ),
              Icon(Icons.edit_outlined, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
