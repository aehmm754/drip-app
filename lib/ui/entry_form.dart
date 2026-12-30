import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../core/number_input_formatter.dart';
import '../data/models.dart';
import '../export/texts.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../voice/command_parser.dart';
import 'actions.dart';
import 'common.dart';
import 'date_time_picker.dart';
import 'dialogs.dart';

enum FormAction { created, updated, deleted, retryVoice }

/// نتيجة شاشة العملية.
class FormResult {
  const FormResult(this.action, [this.entry]);

  final FormAction action;
  final Entry? entry;
}

/// شاشة واحدة لكل العمليات: إضافة، تعديل، أو تأكيد ما فُهم من الصوت.
class EntryFormScreen extends StatefulWidget {
  const EntryFormScreen({
    super.key,
    this.editing,
    this.draft,
    this.initialType,
    this.initialParty,
  });

  final Entry? editing;
  final EntryDraft? draft;
  final EntryType? initialType;
  final String? initialParty;

  @override
  State<EntryFormScreen> createState() => _EntryFormScreenState();
}

class _EntryFormScreenState extends State<EntryFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _party = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _qty = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final TextEditingController _details = TextEditingController();
  final TextEditingController _price = TextEditingController();
  final TextEditingController _cost = TextEditingController();
  final TextEditingController _capacity = TextEditingController();
  final TextEditingController _tripFee = TextEditingController();
  final TextEditingController _paidAmount = TextEditingController();
  final FocusNode _partyFocus = FocusNode();

  late EntryType _type;
  String? _currency;
  String? _category;
  String _product = BlockProduct.b12.key;
  int? _tripsOverride;
  String _payer = TransportPayer.plant;
  PaidMode _salePaid = PaidMode.full;
  PaidMode _goodsPaid = PaidMode.none;
  bool? _settles;
  DateTime? _date;
  bool _showTransport = false;
  Map<String, double> _partyBalance = const <String, double>{};
  List<String> _suggestions = const <String>[];
  int _suggestSeq = 0;
  bool _suppressSuggest = false;
  bool _saving = false;
  bool _defaultsApplied = false;
  bool _priceTouched = false;

  bool get _isEditing => widget.editing != null;
  bool get _isVoice => widget.draft != null;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType ?? EntryType.pay;
    final Entry? e = widget.editing;
    final EntryDraft? d = widget.draft;
    if (e != null) {
      _type = e.type;
      _party.text = e.party ?? '';
      _currency = e.currency;
      _category = e.category;
      _product = e.product ?? BlockProduct.b12.key;
      _details.text = e.details ?? '';
      _date = e.at;
      _settles = e.settles;
      switch (e.type) {
        case EntryType.pay:
        case EntryType.collect:
          _amount.text = formatNumber(e.amount);
          break;
        case EntryType.goods:
          _amount.text = formatNumber(e.amount);
          if (e.quantity != null) _qty.text = formatNumber(e.quantity!);
          _unit.text = e.unit ?? '';
          _goodsPaid = e.paidNow <= 0.005
              ? PaidMode.none
              : (e.remaining <= 0.005 ? PaidMode.full : PaidMode.partial);
          if (_goodsPaid == PaidMode.partial) _paidAmount.text = formatNumber(e.paidNow);
          break;
        case EntryType.sale:
          _qty.text = formatNumber(e.pieces);
          _price.text = formatNumber(e.unitPrice ?? 0);
          if ((e.unitCost ?? 0) > 0) _cost.text = formatNumber(e.unitCost!);
          if ((e.truckCapacity ?? 0) > 0) _capacity.text = formatNumber(e.truckCapacity!.toDouble());
          if ((e.tripFee ?? 0) > 0) _tripFee.text = formatNumber(e.tripFee!);
          _payer = e.transportPayer ?? TransportPayer.plant;
          _showTransport = e.transportTotal > 0;
          final int auto = Sale.tripsFor(e.pieces, e.truckCapacity ?? 0, e.tripFee ?? 0);
          if ((e.trips ?? 0) != auto) _tripsOverride = e.trips;
          _salePaid = e.remaining <= 0.005
              ? PaidMode.full
              : (e.paidNow <= 0.005 ? PaidMode.none : PaidMode.partial);
          if (_salePaid == PaidMode.partial) _paidAmount.text = formatNumber(e.paidNow);
          _priceTouched = true;
          break;
        case EntryType.production:
          _qty.text = formatNumber(e.pieces);
          break;
      }
    } else if (d != null) {
      _applyDraft(d);
    }
    if (widget.initialParty != null && _party.text.isEmpty) {
      _party.text = widget.initialParty!;
    }
    for (final TextEditingController c in <TextEditingController>[
      _amount,
      _qty,
      _price,
      _cost,
      _capacity,
      _tripFee,
      _paidAmount,
    ]) {
      c.addListener(_refresh);
    }
    _price.addListener(() => _priceTouched = true);
    _party.addListener(_onPartyChanged);
    _partyFocus.addListener(() {
      if (_partyFocus.hasFocus) _refreshSuggestions();
    });
  }

  void _applyDraft(EntryDraft d) {
    _type = d.type ?? EntryType.pay;
    _party.text = d.party ?? '';
    _currency = d.currency;
    _category = d.category;
    if (d.product != null) _product = d.product!;
    _details.text = d.details ?? '';
    _date = d.at;
    _settles = d.settles;
    switch (_type) {
      case EntryType.pay:
      case EntryType.collect:
        if (d.amount != null) _amount.text = formatNumber(d.amount!);
        break;
      case EntryType.goods:
        if (d.amount != null) _amount.text = formatNumber(d.amount!);
        if (d.quantity != null) _qty.text = formatNumber(d.quantity!);
        _unit.text = d.unit ?? '';
        _goodsPaid = d.paidMode ?? PaidMode.none;
        if (d.paid != null) {
          _goodsPaid = PaidMode.partial;
          _paidAmount.text = formatNumber(d.paid!);
        }
        break;
      case EntryType.sale:
        if (d.quantity != null) _qty.text = formatNumber(d.quantity!);
        if (d.unitPrice != null) {
          _price.text = formatNumber(d.unitPrice!);
          _priceTouched = true;
        }
        if (d.unitCost != null) _cost.text = formatNumber(d.unitCost!);
        if (d.truckCapacity != null) _capacity.text = formatNumber(d.truckCapacity!.toDouble());
        if (d.tripFee != null) _tripFee.text = formatNumber(d.tripFee!);
        if (d.trips != null) _tripsOverride = d.trips;
        if (d.transportPayer != null) _payer = d.transportPayer!;
        _showTransport = d.tripFee != null || d.trips != null || d.truckCapacity != null;
        _salePaid = d.paidMode ?? PaidMode.full;
        if (d.paid != null) {
          _salePaid = PaidMode.partial;
          _paidAmount.text = formatNumber(d.paid!);
        }
        break;
      case EntryType.production:
        if (d.quantity != null) _qty.text = formatNumber(d.quantity!);
        break;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_defaultsApplied) {
      _defaultsApplied = true;
      if (!_isEditing) _loadSaleDefaults(onlyEmpty: true);
      if (_party.text.trim().isNotEmpty) _loadPartyInfo(_party.text.trim());
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _party,
      _amount,
      _qty,
      _unit,
      _details,
      _price,
      _cost,
      _capacity,
      _tripFee,
      _paidAmount,
    ]) {
      c.dispose();
    }
    _partyFocus.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------- القيم الافتراضية

  Future<void> _loadSaleDefaults({bool onlyEmpty = false}) async {
    final AppController c = AppScope.read(context);
    final SaleDefaults def = await c.saleDefaults(_product);
    if (!mounted) return;
    String fmt(double? v) => v == null || v <= 0 ? '' : formatNumber(v);
    setState(() {
      if (!onlyEmpty || _cost.text.isEmpty) _cost.text = fmt(def.cost);
      if (!_priceTouched && (!onlyEmpty || _price.text.isEmpty)) {
        _price.text = fmt(def.price);
        _priceTouched = false;
      }
      if (!onlyEmpty || _capacity.text.isEmpty) {
        _capacity.text = def.capacity == null ? '' : formatNumber(def.capacity!.toDouble());
      }
      if (_tripFee.text.isEmpty) _tripFee.text = fmt(def.tripFee);
      if (widget.draft?.transportPayer == null && !_isEditing) _payer = def.payer;
    });
  }

  /// رصيد الشخص وآخر فئة استعملها.
  Future<void> _loadPartyInfo(String name) async {
    final AppController c = AppScope.read(context);
    final List<Entry> list = await c.database.partyEntries(name);
    if (!mounted) return;
    final PartyAccount acc = PartyAccount(name);
    for (final Entry e in list) {
      if (e.id != widget.editing?.id) acc.add(e);
    }
    String? lastCat;
    for (final Entry e in list) {
      if (e.type == _type && e.category != null) {
        lastCat = e.category;
        break;
      }
    }
    setState(() {
      _partyBalance = acc.balance;
      if (_category == null && lastCat != null && (_type == EntryType.pay || _type == EntryType.goods)) {
        _category = lastCat;
      }
    });
  }

  // ------------------------------------------------------------- الأسماء

  void _onPartyChanged() {
    if (_suppressSuggest) {
      _suppressSuggest = false;
      return;
    }
    _refreshSuggestions();
  }

  Future<void> _refreshSuggestions() async {
    final int seq = ++_suggestSeq;
    final String text = _party.text;
    final List<String> result = await AppScope.read(context).database.suggestParties(text, type: _type);
    if (!mounted || seq != _suggestSeq) return;
    final bool exact = result.length == 1 && normalizeName(result.first) == normalizeName(text);
    setState(() => _suggestions = exact ? const <String>[] : result);
  }

  void _pickSuggestion(String name) {
    _suppressSuggest = true;
    _party.value = TextEditingValue(text: name, selection: TextSelection.collapsed(offset: name.length));
    setState(() => _suggestions = const <String>[]);
    _loadPartyInfo(name);
    FocusScope.of(context).nextFocus();
  }

  // ------------------------------------------------------------- الحساب

  double get _amountV => parseAmount(_amount.text) ?? 0;
  double get _qtyV => parseAmount(_qty.text) ?? 0;
  double get _priceV => parseAmount(_price.text) ?? 0;
  double get _costV => parseAmount(_cost.text) ?? 0;
  int get _capacityV => (parseAmount(_capacity.text) ?? 0).round();
  double get _tripFeeV => parseAmount(_tripFee.text) ?? 0;
  double get _paidV => parseAmount(_paidAmount.text) ?? 0;
  int get _autoTrips => Sale.tripsFor(_qtyV, _capacityV, _tripFeeV);
  int get _trips => _tripsOverride ?? _autoTrips;

  double get _balanceInCurrency => _partyBalance[_currency ?? AppScope.read(context).currency] ?? 0;

  /// للتسليم: تلقائياً «من الحساب» إذا كان للشخص مصاري عندنا.
  bool get _settlesEffective {
    if (_settles != null) return _settles!;
    if (_type == EntryType.collect) return true;
    return _balanceInCurrency > 0.005;
  }

  Entry _build(String currency) {
    final String party = cleanName(_party.text);
    final String details = _details.text.trim();
    final DateTime at = _date ?? widget.editing?.at ?? DateTime.now();
    final String? voice = widget.draft?.text ?? widget.editing?.voiceText;
    switch (_type) {
      case EntryType.pay:
      case EntryType.collect:
        return Entry(
          id: widget.editing?.id,
          type: _type,
          party: party,
          category: _type == EntryType.pay ? (_category ?? ExpenseCategory.other.key) : null,
          amount: _amountV,
          currency: currency,
          settles: _settlesEffective,
          details: details.isEmpty ? null : details,
          voiceText: voice,
          at: at,
        );
      case EntryType.goods:
        {
        final double paid = switch (_goodsPaid) {
          PaidMode.none => 0.0,
          PaidMode.full => _amountV,
          PaidMode.partial => _paidV.clamp(0, _amountV).toDouble(),
        };
        return Entry(
          id: widget.editing?.id,
          type: EntryType.goods,
          party: party,
          category: _category ?? ExpenseCategory.other.key,
          amount: _amountV,
          currency: currency,
          quantity: _qtyV > 0 ? _qtyV : null,
          unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
          paid: paid,
          details: details.isEmpty ? null : details,
          voiceText: voice,
          at: at,
        );
        }
      case EntryType.sale:
        {
        final int trips = _tripFeeV > 0 ? _trips : 0;
        final Entry draft = Entry(
          type: EntryType.sale,
          currency: currency,
          quantity: _qtyV,
          unitPrice: _priceV,
          tripFee: _tripFeeV,
          trips: trips,
          transportPayer: _payer,
          at: at,
        );
        final double total = draft.saleTotal;
        final double paid = switch (_salePaid) {
          PaidMode.full => total,
          PaidMode.none => 0.0,
          PaidMode.partial => _paidV.clamp(0, total).toDouble(),
        };
        return Entry(
          id: widget.editing?.id,
          type: EntryType.sale,
          party: party.isEmpty ? null : party,
          product: _product,
          amount: total,
          currency: currency,
          quantity: _qtyV,
          unitPrice: _priceV,
          unitCost: _costV,
          truckCapacity: _capacityV > 0 ? _capacityV : null,
          tripFee: _tripFeeV > 0 ? _tripFeeV : null,
          trips: trips > 0 ? trips : null,
          transportPayer: _payer,
          paid: paid,
          details: details.isEmpty ? null : details,
          voiceText: voice,
          at: at,
        );
        }
      case EntryType.production:
        return Entry(
          id: widget.editing?.id,
          type: EntryType.production,
          product: _product,
          quantity: _qtyV,
          currency: currency,
          details: details.isEmpty ? null : details,
          voiceText: voice,
          at: at,
        );
    }
  }

  void _setType(EntryType t) {
    if (t == _type) return;
    setState(() {
      _type = t;
      if (t != EntryType.pay && t != EntryType.goods) _category = null;
      if (t == EntryType.goods && _category == ExpenseCategory.labor.key) _category = null;
    });
    if (t == EntryType.sale) _loadSaleDefaults(onlyEmpty: true);
    _refreshSuggestions();
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showAppDateTimePicker(
      context,
      initial: _date ?? DateTime.now(),
      title: 'تاريخ العملية',
      accent: AppColors.navy,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  String? _validate() {
    final String party = cleanName(_party.text);
    switch (_type) {
      case EntryType.pay:
      case EntryType.collect:
        if (_amountV <= 0) return 'اكتب المبلغ';
        // بدون اسم مسموح فقط للمصروف/الإيراد المباشر (فاتورة كهربا مثلاً)
        if (party.isEmpty && _settlesEffective) return 'اكتب الاسم (العملية على حساب شخص)';
        return null;
      case EntryType.goods:
        if (_amountV <= 0) return 'اكتب قيمة البضاعة';
        if (party.isEmpty && _goodsPaid != PaidMode.full) return 'اكتب اسم المورّد لأن في باقي';
        return null;
      case EntryType.sale:
        if (_qtyV <= 0) return 'اكتب عدد القطع';
        if (_priceV <= 0) return 'اكتب سعر القطعة';
        if (party.isEmpty && _salePaid != PaidMode.full) return 'اكتب اسم الزبون لأن في دين';
        return null;
      case EntryType.production:
        if (_qtyV <= 0) return 'اكتب الكمية المنتجة';
        return null;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final String? error = _validate();
    if (error != null) {
      showSnack(context, error);
      return;
    }
    final AppController c = AppScope.read(context);
    final NavigatorState nav = Navigator.of(context);
    final Entry entry = _build(_currency ?? c.currency);
    setState(() => _saving = true);
    try {
      Entry saved = entry;
      if (_isEditing) {
        await c.database.updateEntry(entry);
      } else {
        final int id = await c.database.insertEntry(entry);
        saved = entry.copyWith(id: id);
      }
      if (entry.type == EntryType.sale) await c.saveSaleDefaults(entry);
      c.dataChanged();
      nav.pop(FormResult(_isEditing ? FormAction.updated : FormAction.created, saved));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, 'تعذر الحفظ: $e');
      }
    }
  }

  Future<void> _delete() async {
    final Entry? e = widget.editing;
    if (e == null || e.id == null) return;
    final NavigatorState nav = Navigator.of(context);
    final AppController c = AppScope.read(context);
    final bool ok = await showConfirmDialog(
      context,
      title: 'حذف العملية',
      message: '${entrySentence(e)}\n\nمتأكد بدك تحذفها؟',
      confirmText: 'حذف',
      destructive: true,
    );
    if (!ok) return;
    await c.database.deleteEntry(e.id!);
    c.dataChanged();
    nav.pop(FormResult(FormAction.deleted, e));
  }

  // ------------------------------------------------------------- الواجهة

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final String currency = _currency ?? c.currency;
    final Entry preview = _build(currency);
    final String title = _isEditing ? 'تعديل العملية' : (_isVoice ? 'تأكد من التسجيل' : 'عملية جديدة');

    return Scaffold(
      appBar: plainAppBar(
        title,
        actions: <Widget>[
          if (_isEditing && widget.editing != null)
            IconButton(
              tooltip: 'مشاركة / طباعة',
              onPressed: () => shareEntry(context, widget.editing!),
              icon: const Icon(Icons.ios_share_rounded),
            ),
          if (_isEditing)
            IconButton(
              tooltip: 'حذف',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
            ),
        ],
      ),
      bottomNavigationBar: _buildSaveBar(),
      body: Form(
        key: _formKey,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: <Widget>[
            if (_isVoice) _buildVoiceBanner(preview),
            _buildTypeSelector(),
            const SizedBox(height: 12),
            _buildSentence(preview),
            const SizedBox(height: 14),
            ..._buildFields(currency, preview),
            const SizedBox(height: 14),
            _buildDateRow(),
            const SizedBox(height: 12),
            TextFormField(
              controller: _details,
              minLines: 1,
              maxLines: 4,
              style: const TextStyle(fontSize: 16),
              decoration: fieldDecoration(
                label: _type == EntryType.sale || _type == EntryType.production ? 'ملاحظات (اختياري)' : 'التفاصيل (اختياري)',
                hint: _detailsHint(),
                icon: Icons.notes_rounded,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _detailsHint() {
    switch (_type) {
      case EntryType.pay:
        return 'مثال: حق نقلتين، يومية 5 أيام';
      case EntryType.collect:
        return 'مثال: حق بلوك، دفعة من الدين';
      case EntryType.goods:
        return 'مثال: بحص فولية، رقم السيارة';
      case EntryType.sale:
        return 'مثال: العنوان، رقم السيارة';
      case EntryType.production:
        return 'مثال: إنتاج أسبوع';
    }
  }

  Widget _buildVoiceBanner(Entry preview) {
    final EntryDraft d = widget.draft!;
    final List<String> problems = <String>[];
    if (d.typeGuessed) problems.add('ما فهمت نوع العملية، اختارها من تحت');
    if (_type.needsParty &&
        _type != EntryType.sale &&
        cleanName(_party.text).isEmpty &&
        (_type != EntryType.pay || _settlesEffective)) {
      problems.add('ما فهمت الاسم');
    }
    if ((_type == EntryType.pay || _type == EntryType.collect || _type == EntryType.goods) && _amountV <= 0) {
      problems.add('ما فهمت المبلغ');
    }
    if (_type == EntryType.sale && _qtyV <= 0) problems.add('ما فهمت عدد القطع');
    if (_type == EntryType.sale && _priceV <= 0) problems.add('ما فهمت سعر القطعة');
    final bool small = (_type == EntryType.pay || _type == EntryType.collect || _type == EntryType.goods) &&
        (_currency ?? AppCurrency.syp) == AppCurrency.syp &&
        _amountV > 0 &&
        _amountV < 1000;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.orangeSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.orange.withAlpha(120)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.mic_rounded, color: AppColors.orangeDark, size: 20),
              const SizedBox(width: 6),
              const Text('سمعت:', style: TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600)),
              const Spacer(),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(const FormResult(FormAction.retryVoice)),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('إعادة'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          Text('«${d.text}»', style: const TextStyle(fontSize: 16, color: AppColors.text, height: 1.5)),
          if (problems.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final String p in problems)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.danger),
                    const SizedBox(width: 6),
                    Expanded(child: Text(p, style: const TextStyle(fontSize: 13.5, color: AppColors.danger))),
                  ],
                ),
              ),
          ],
          if (d.partySuggestion != null && normalizeName(_party.text) != normalizeName(d.partySuggestion!))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ActionChip(
                avatar: const Icon(Icons.person_search_rounded, size: 18, color: AppColors.navy),
                label: Text('قصدك «${d.partySuggestion}»؟'),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.line),
                onPressed: () => _pickSuggestion(d.partySuggestion!),
              ),
            ),
          if (small)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ActionChip(
                avatar: const Icon(Icons.auto_fix_high_rounded, size: 18, color: AppColors.navy),
                label: Text('قصدك ${formatNumber(_amountV * 1000)}؟'),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.line),
                onPressed: () => setState(() => _amount.text = formatNumber(_amountV * 1000)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypeSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final EntryType t in EntryType.values)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoicePill(
                label: t.title,
                icon: t.icon,
                selected: _type == t,
                color: t.color,
                onTap: () => _setType(t),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSentence(Entry preview) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _type.color.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(_type.icon, color: _type.color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              entrySentence(preview),
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: _type.color, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _numberField(
    TextEditingController ctrl,
    String label, {
    IconData? icon,
    bool big = false,
    String? helper,
    String? hint,
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const <TextInputFormatter>[ThousandsInputFormatter()],
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      style: TextStyle(fontSize: big ? 24 : 18, fontWeight: FontWeight.w700),
      decoration: fieldDecoration(label: label, icon: icon, helper: helper, hint: hint),
    );
  }

  Widget _currencyRow(String currency) {
    return Row(
      children: <Widget>[
        const Text('العملة:', style: TextStyle(fontSize: 14, color: AppColors.muted)),
        const SizedBox(width: 8),
        for (final String code in AppCurrency.all)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoicePill(
              label: code == AppCurrency.usd ? 'دولار \$' : 'ليرة ل.س',
              selected: currency == code,
              onTap: () => setState(() => _currency = code),
            ),
          ),
      ],
    );
  }

  Widget _partyField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextFormField(
          controller: _party,
          focusNode: _partyFocus,
          autofocus: !_isEditing && !_isVoice && widget.initialParty == null,
          textInputAction: TextInputAction.next,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          decoration: fieldDecoration(
            label: _type == EntryType.sale ? 'اسم الزبون (اختياري إذا دفع كامل)' : _type.partyLabel,
            icon: Icons.person_outline_rounded,
          ),
          onFieldSubmitted: (String v) => _loadPartyInfo(cleanName(v)),
          onEditingComplete: () {
            _loadPartyInfo(cleanName(_party.text));
            FocusScope.of(context).nextFocus();
          },
        ),
        if (_suggestions.isNotEmpty && _partyFocus.hasFocus)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String s in _suggestions)
                  ActionChip(
                    label: Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.line),
                    onPressed: () => _pickSuggestion(s),
                  ),
              ],
            ),
          ),
        if (!isZeroMap(_partyBalance))
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 4),
            child: Text(
              'الرصيد الحالي: ${_partyBalance.entries.where((MapEntry<String, double> e) => e.value.abs() > 0.005).map((MapEntry<String, double> e) => balanceText(e.value, e.key)).join(' + ')}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: balanceColor(_balanceInCurrency),
              ),
            ),
          ),
      ],
    );
  }

  Widget _categoryChips(List<ExpenseCategory> list) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final ExpenseCategory cat in list)
          ChoicePill(
            label: cat.title,
            icon: cat.icon,
            selected: _category == cat.key,
            color: cat.color,
            onTap: () => setState(() => _category = cat.key),
          ),
      ],
    );
  }

  Widget _productChips() {
    return Row(
      children: <Widget>[
        for (final BlockProduct p in BlockProduct.all) ...<Widget>[
          Expanded(
            child: Material(
              color: _product == p.key ? p.color : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  if (_product == p.key) return;
                  setState(() {
                    _product = p.key;
                    _priceTouched = false;
                  });
                  if (!_isEditing) _loadSaleDefaults();
                },
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _product == p.key ? p.color : AppColors.line, width: 1.4),
                  ),
                  child: Text(
                    p.title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: _product == p.key ? Colors.white : AppColors.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (p != BlockProduct.all.last) const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _twoChoices({
    required String a,
    required String aHint,
    required String b,
    required String bHint,
    required bool aSelected,
    required VoidCallback onA,
    required VoidCallback onB,
  }) {
    Widget item(String t, String h, bool sel, VoidCallback onTap) {
      return Expanded(
        child: Material(
          color: sel ? AppColors.navy : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sel ? AppColors.navy : AppColors.line, width: 1.3),
              ),
              child: Column(
                children: <Widget>[
                  Text(
                    t,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: sel ? Colors.white : AppColors.text,
                    ),
                  ),
                  Text(
                    h,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: sel ? Colors.white70 : AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        item(a, aHint, aSelected, onA),
        const SizedBox(width: 8),
        item(b, bHint, !aSelected, onB),
      ],
    );
  }

  Widget _paidChips({required bool sale, required PaidMode mode, required ValueChanged<PaidMode> onChanged}) {
    final List<(PaidMode, String)> opts = sale
        ? <(PaidMode, String)>[(PaidMode.full, 'قبضت كامل'), (PaidMode.partial, 'قبضت جزء'), (PaidMode.none, 'دين')]
        : <(PaidMode, String)>[(PaidMode.none, 'لسا ما دفعت'), (PaidMode.full, 'دفعت كامل'), (PaidMode.partial, 'دفعت جزء')];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final (PaidMode m, String label) in opts)
          ChoicePill(
            label: label,
            selected: mode == m,
            color: m == PaidMode.none ? AppColors.orangeDark : AppColors.navy,
            onTap: () => onChanged(m),
          ),
      ],
    );
  }

  List<Widget> _buildFields(String currency, Entry preview) {
    const SizedBox gap = SizedBox(height: 12);
    switch (_type) {
      case EntryType.pay:
        return <Widget>[
          _partyField(),
          gap,
          _numberField(_amount, 'المبلغ *', icon: Icons.payments_outlined, big: true),
          const SizedBox(height: 8),
          _currencyRow(currency),
          gap,
          const _Label('مشان شو؟'),
          _categoryChips(ExpenseCategory.all),
          gap,
          _twoChoices(
            a: 'مصروف جديد',
            aHint: 'حق شغل أو بضاعة',
            b: 'دفعة من حسابه',
            bHint: 'سداد دين أو سلفة',
            aSelected: !_settlesEffective,
            onA: () => setState(() => _settles = false),
            onB: () => setState(() => _settles = true),
          ),
        ];
      case EntryType.collect:
        return <Widget>[
          _partyField(),
          gap,
          _numberField(_amount, 'المبلغ *', icon: Icons.payments_outlined, big: true),
          const SizedBox(height: 8),
          _currencyRow(currency),
          gap,
          _twoChoices(
            a: 'من حسابه',
            aHint: 'حق بلوك أو سداد دين',
            b: 'إيراد آخر',
            bHint: 'بدون حساب',
            aSelected: _settlesEffective,
            onA: () => setState(() => _settles = true),
            onB: () => setState(() => _settles = false),
          ),
        ];
      case EntryType.goods:
        return <Widget>[
          _partyField(),
          gap,
          const _Label('شو البضاعة؟'),
          _categoryChips(ExpenseCategory.goodsList),
          gap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _numberField(_qty, 'الكمية', icon: Icons.scale_outlined)),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _unit,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  decoration: fieldDecoration(label: 'الوحدة', hint: 'كيس، نقلة، طن'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final String u in <String>['كيس', 'نقلة', 'طن', 'ليتر', 'متر'])
                ActionChip(
                  label: Text(u),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: _unit.text.trim() == u ? AppColors.orangeSoft : AppColors.surface,
                  side: BorderSide(color: _unit.text.trim() == u ? AppColors.orange : AppColors.line),
                  onPressed: () => setState(() => _unit.text = u),
                ),
            ],
          ),
          gap,
          _numberField(_amount, 'قيمة البضاعة *', icon: Icons.payments_outlined, big: true),
          const SizedBox(height: 8),
          _currencyRow(currency),
          gap,
          const _Label('دفعت حقها؟'),
          _paidChips(sale: false, mode: _goodsPaid, onChanged: (PaidMode m) => setState(() => _goodsPaid = m)),
          if (_goodsPaid == PaidMode.partial) ...<Widget>[
            gap,
            _numberField(_paidAmount, 'المبلغ المدفوع', icon: Icons.price_check_rounded),
          ],
          if (preview.remaining > 0.005)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'بينضاف لحساب المورّد: ${formatMoney(preview.remaining, currency)}',
                style: const TextStyle(fontSize: 13.5, color: AppColors.out, fontWeight: FontWeight.w600),
              ),
            ),
        ];
      case EntryType.sale:
        return <Widget>[
          _productChips(),
          gap,
          _partyField(),
          gap,
          _numberField(_qty, 'عدد القطع *', icon: Icons.grid_view_rounded, big: true),
          gap,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _numberField(_price, 'سعر القطعة *', helper: 'بكم بعت القطعة')),
              const SizedBox(width: 10),
              Expanded(child: _numberField(_cost, 'كلفة القطعة', helper: 'كم كلّفتني')),
            ],
          ),
          const SizedBox(height: 8),
          _currencyRow(currency),
          gap,
          _buildTransport(currency),
          gap,
          const _Label('القبض'),
          _paidChips(sale: true, mode: _salePaid, onChanged: (PaidMode m) => setState(() => _salePaid = m)),
          if (_salePaid == PaidMode.partial) ...<Widget>[
            gap,
            _numberField(_paidAmount, 'المبلغ المقبوض', icon: Icons.price_check_rounded),
          ],
          gap,
          _buildSaleSummary(preview),
        ];
      case EntryType.production:
        return <Widget>[
          _productChips(),
          gap,
          _numberField(_qty, 'الكمية المنتجة (قطعة) *', icon: Icons.grid_view_rounded, big: true),
        ];
    }
  }

  Widget _buildTransport(String currency) {
    if (!_showTransport) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => setState(() => _showTransport = true),
          icon: const Icon(Icons.local_shipping_outlined),
          label: const Text('إضافة أجرة نقل'),
          style: TextButton.styleFrom(foregroundColor: AppColors.navy),
        ),
      );
    }
    final int trips = _trips;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.local_shipping_rounded, color: AppColors.orangeDark),
              const SizedBox(width: 6),
              const Expanded(
                child: Text('أجرة النقل', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: 'إزالة النقل',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  _showTransport = false;
                  _tripFee.clear();
                  _tripsOverride = null;
                }),
                icon: const Icon(Icons.close_rounded, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _numberField(_capacity, 'حمولة السيارة', helper: 'كم قطعة بالنقلة')),
              const SizedBox(width: 10),
              Expanded(child: _numberField(_tripFee, 'أجرة النقلة', helper: 'النقلة الوحدة')),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              const Text('عدد النقلات:', style: TextStyle(fontSize: 14.5)),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: trips > 0 ? () => setState(() => _tripsOverride = trips - 1) : null,
                icon: const Icon(Icons.remove_circle_outline_rounded, color: AppColors.navy),
              ),
              Text('$trips', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _tripsOverride = trips + 1),
                icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.navy),
              ),
              if (_tripsOverride != null)
                TextButton(onPressed: () => setState(() => _tripsOverride = null), child: const Text('تلقائي')),
            ],
          ),
          _twoChoices(
            a: 'على المكبس',
            aHint: 'تنخصم من الربح',
            b: 'على الزبون',
            bHint: 'تنضاف على المطلوب',
            aSelected: _payer == TransportPayer.plant,
            onA: () => setState(() => _payer = TransportPayer.plant),
            onB: () => setState(() => _payer = TransportPayer.customer),
          ),
          if (_tripFeeV > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'مجموع النقل: ${formatMoney(trips * _tripFeeV, currency)}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.orangeDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSaleSummary(Entry s) {
    Widget line(String a, String b, {Color color = AppColors.text, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(a, style: TextStyle(fontSize: 14, color: bold ? AppColors.text : AppColors.muted))),
            Text(b, style: TextStyle(fontSize: bold ? 17 : 15, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: <Widget>[
          line('قيمة البلوك', formatMoney(s.saleValue, s.currency)),
          if (s.transportTotal > 0)
            line('النقل (${s.transportOnCustomer ? 'على الزبون' : 'على المكبس'})', formatMoney(s.transportTotal, s.currency)),
          line('المطلوب من الزبون', formatMoney(s.saleTotal, s.currency), color: AppColors.sale, bold: true),
          if (s.remaining > 0.005) line('الباقي عليه', formatMoney(s.remaining, s.currency), color: AppColors.inn, bold: true),
          const Divider(height: 16),
          line('التكلفة', formatMoney(s.costTotal, s.currency)),
          line(
            s.profit < 0 ? 'خسارة' : 'صافي الربح',
            formatMoney(s.profit, s.currency),
            color: s.profit < 0 ? AppColors.danger : AppColors.inn,
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildDateRow() {
    final DateTime now = DateTime.now();
    final DateTime shown = _date ?? widget.editing?.at ?? now;
    final bool isToday = dayStart(shown) == dayStart(now);
    final bool isYesterday = dayStart(shown) == dayStart(now.subtract(const Duration(days: 1)));
    return Row(
      children: <Widget>[
        ChoicePill(
          label: 'اليوم',
          selected: isToday,
          onTap: () => setState(() {
            _date = _isEditing ? DateTime(now.year, now.month, now.day, shown.hour, shown.minute) : null;
          }),
        ),
        const SizedBox(width: 8),
        ChoicePill(
          label: 'مبارح',
          selected: isYesterday,
          onTap: () => setState(() {
            final DateTime y = now.subtract(const Duration(days: 1));
            _date = DateTime(y.year, y.month, y.day, shown.hour, shown.minute);
          }),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: (!isToday && !isYesterday) ? AppColors.navy : AppColors.line, width: 1.3),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.event_rounded, size: 18, color: AppColors.navy),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _date == null && !_isEditing ? 'الآن ${formatTime(now)}' : '${formatDate(shown)} ${formatTime(shown)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveBar() {
    final String label = _isEditing ? 'حفظ التعديل' : (_isVoice ? 'موافق، سجّل' : 'حفظ');
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          children: <Widget>[
            if (_isVoice) ...<Widget>[
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.muted,
                  minimumSize: const Size(88, 56),
                  side: const BorderSide(color: AppColors.line),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo', fontSize: 16)),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: _isVoice ? AppColors.inn : AppColors.orange,
                  foregroundColor: _isVoice ? Colors.white : AppColors.navyDark,
                  minimumSize: const Size.fromHeight(56),
                  textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 18, fontWeight: FontWeight.w700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.check_rounded, size: 26),
                label: Text(label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 2),
      child: Text(text, style: const TextStyle(fontSize: 14.5, color: AppColors.muted, fontWeight: FontWeight.w700)),
    );
  }
}

/// حساب عدد النقلات من العدد والحمولة.
class Sale {
  Sale._();

  static int tripsFor(double pieces, int capacity, double fee) {
    if (pieces <= 0) return 0;
    if (capacity > 0) return (pieces / capacity).ceil();
    return fee > 0 ? 1 : 0;
  }
}
