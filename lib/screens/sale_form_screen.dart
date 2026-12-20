import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/block.dart';
import '../models/sale.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/number_input_formatter.dart';
import '../widgets/common.dart';
import '../widgets/date_time_picker.dart';

/// شاشة تسجيل بيعة جديدة (أو تعديل بيعة).
class SaleFormScreen extends StatefulWidget {
  const SaleFormScreen({super.key, this.editing, this.initialProduct});

  final Sale? editing;
  final BlockProduct? initialProduct;

  @override
  State<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends State<SaleFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _customerCtrl = TextEditingController();
  final TextEditingController _piecesCtrl = TextEditingController();
  final TextEditingController _costCtrl = TextEditingController();
  final TextEditingController _priceCtrl = TextEditingController();
  final TextEditingController _capacityCtrl = TextEditingController();
  final TextEditingController _tripFeeCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final FocusNode _customerFocus = FocusNode();

  late BlockProduct _product;
  String? _currency;
  String _payer = TransportPayer.plant;
  int? _tripsOverride;
  DateTime? _customDate;
  late DateTime _openedAt;
  List<String> _suggestions = const <String>[];
  int _suggestSeq = 0;
  bool _suppressSuggest = false;
  bool _saving = false;
  bool _defaultsLoaded = false;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    _product = widget.initialProduct ?? BlockProduct.b12;
    final Sale? e = widget.editing;
    if (e != null) {
      _product = BlockProduct.byKey(e.product);
      _customerCtrl.text = e.customer;
      _piecesCtrl.text = formatNumber(e.pieces.toDouble());
      _costCtrl.text = formatNumber(e.unitCost);
      _priceCtrl.text = formatNumber(e.unitPrice);
      if (e.truckCapacity > 0) _capacityCtrl.text = formatNumber(e.truckCapacity.toDouble());
      if (e.tripFee > 0) _tripFeeCtrl.text = formatNumber(e.tripFee);
      _notesCtrl.text = e.notes ?? '';
      _payer = e.transportPayer;
      _currency = e.currency;
      _customDate = e.soldAt;
      if (e.trips != Sale.tripsFor(e.pieces, e.truckCapacity, e.tripFee)) {
        _tripsOverride = e.trips;
      }
    }
    for (final TextEditingController c in <TextEditingController>[
      _piecesCtrl,
      _costCtrl,
      _priceCtrl,
      _capacityCtrl,
      _tripFeeCtrl,
    ]) {
      c.addListener(_recalc);
    }
    _customerCtrl.addListener(_onCustomerChanged);
    _customerFocus.addListener(() {
      if (_customerFocus.hasFocus) _refreshSuggestions();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_defaultsLoaded) {
      _defaultsLoaded = true;
      if (!_isEditing) {
        _loadDefaults(_product);
      }
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _customerCtrl,
      _piecesCtrl,
      _costCtrl,
      _priceCtrl,
      _capacityCtrl,
      _tripFeeCtrl,
      _notesCtrl,
    ]) {
      c.dispose();
    }
    _customerFocus.dispose();
    super.dispose();
  }

  void _recalc() {
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------ القيم الافتراضية

  Future<void> _loadDefaults(BlockProduct p) async {
    final AppController c = AppScope.of(context);
    final String? cost = await c.database.getSetting('sale_cost_${p.key}');
    final String? price = await c.database.getSetting('sale_price_${p.key}');
    final String? cap = await c.database.getSetting('sale_truck_${p.key}');
    final String? fee = await c.database.getSetting('sale_trip_fee');
    final String? payer = await c.database.getSetting('sale_payer');
    if (!mounted) return;
    String fmt(String? v) {
      final double? d = v == null ? null : double.tryParse(v);
      return d == null || d <= 0 ? '' : formatNumber(d);
    }

    setState(() {
      _costCtrl.text = fmt(cost);
      _priceCtrl.text = fmt(price);
      _capacityCtrl.text = fmt(cap);
      if (_tripFeeCtrl.text.isEmpty) _tripFeeCtrl.text = fmt(fee);
      if (payer == TransportPayer.customer || payer == TransportPayer.plant) _payer = payer!;
      _tripsOverride = null;
    });
  }

  Future<void> _saveDefaults(Sale s) async {
    final AppController c = AppScope.of(context);
    await c.database.setSetting('sale_cost_${s.product}', s.unitCost.toString());
    await c.database.setSetting('sale_price_${s.product}', s.unitPrice.toString());
    if (s.truckCapacity > 0) {
      await c.database.setSetting('sale_truck_${s.product}', s.truckCapacity.toString());
    }
    if (s.tripFee > 0) {
      await c.database.setSetting('sale_trip_fee', s.tripFee.toString());
    }
    await c.database.setSetting('sale_payer', s.transportPayer);
  }

  void _selectProduct(BlockProduct p) {
    if (p.key == _product.key) return;
    setState(() => _product = p);
    if (!_isEditing) _loadDefaults(p);
  }

  // ------------------------------------------------------------ اقتراح الزبائن

  void _onCustomerChanged() {
    if (_suppressSuggest) {
      _suppressSuggest = false;
      return;
    }
    _refreshSuggestions();
  }

  Future<void> _refreshSuggestions() async {
    final int seq = ++_suggestSeq;
    final String text = _customerCtrl.text;
    final List<String> result = await AppScope.of(context).database.suggestCustomers(text);
    if (!mounted || seq != _suggestSeq) return;
    final bool onlyExact = result.length == 1 && normalizeName(result.first) == normalizeName(text);
    setState(() => _suggestions = onlyExact ? const <String>[] : result);
  }

  void _pickSuggestion(String name) {
    _suppressSuggest = true;
    _customerCtrl.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    setState(() => _suggestions = const <String>[]);
  }

  // ------------------------------------------------------------------ الحساب

  int get _pieces => (parseAmount(_piecesCtrl.text) ?? 0).round();
  double get _cost => parseAmount(_costCtrl.text) ?? 0;
  double get _price => parseAmount(_priceCtrl.text) ?? 0;
  int get _capacity => (parseAmount(_capacityCtrl.text) ?? 0).round();
  double get _tripFee => parseAmount(_tripFeeCtrl.text) ?? 0;
  int get _autoTrips => Sale.tripsFor(_pieces, _capacity, _tripFee);
  int get _trips => _tripsOverride ?? _autoTrips;

  Sale _buildSale(String currency) {
    return Sale(
      id: widget.editing?.id,
      product: _product.key,
      customer: cleanName(_customerCtrl.text),
      pieces: _pieces,
      unitCost: _cost,
      unitPrice: _price,
      truckCapacity: _capacity,
      tripFee: _tripFee,
      trips: _tripFee > 0 ? _trips : 0,
      transportPayer: _payer,
      currency: currency,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      soldAt: _customDate ?? DateTime.now(),
    );
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showAppDateTimePicker(
      context,
      initial: _customDate ?? DateTime.now(),
      title: 'تاريخ البيع / التسليم',
    );
    if (picked != null && mounted) setState(() => _customDate = picked);
  }

  Future<void> _save({required bool thenShare}) async {
    if (_saving) return;
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    final AppController c = AppScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    final Sale draft = _buildSale(_currency ?? c.currency);

    setState(() => _saving = true);
    try {
      Sale saved = draft;
      if (_isEditing) {
        await c.database.updateSale(draft);
      } else {
        final int id = await c.database.insertSale(draft);
        saved = Sale.fromMap(draft.toMap()..['id'] = id);
      }
      await _saveDefaults(draft);
      c.dataChanged();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_isEditing ? 'تم تعديل البيعة' : 'تم حفظ البيعة')));
      // عند طلب الطباعة نرجع البيعة المحفوظة للشاشة السابقة لتعرض خيارات PDF.
      navigator.pop<Sale>(thenShare ? saved : null);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
      if (mounted) setState(() => _saving = false);
    }
  }

  // ------------------------------------------------------------------ الواجهة

  @override
  Widget build(BuildContext context) {
    final AppController c = AppScope.of(context);
    final String currency = _currency ?? c.currency;
    final Sale preview = _buildSale(currency);

    return Scaffold(
      appBar: brandAppBar(_isEditing ? 'تعديل بيعة' : 'بيعة جديدة', subtitle: 'المبيعات'),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: <Widget>[
              const _Label('نوع البلوك'),
              Row(
                children: <Widget>[
                  for (final BlockProduct p in BlockProduct.all) ...<Widget>[
                    Expanded(child: _ProductChoice(product: p, selected: p.key == _product.key, onTap: () => _selectProduct(p))),
                    if (p != BlockProduct.all.last) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // الزبون
              TextFormField(
                controller: _customerCtrl,
                focusNode: _customerFocus,
                textInputAction: TextInputAction.next,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                decoration: fieldDecoration(label: 'اسم الزبون *', icon: Icons.person_outline),
                validator: (String? v) => cleanName(v ?? '').isEmpty ? 'اسم الزبون مطلوب' : null,
              ),
              if (_suggestions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String s in _suggestions)
                        ActionChip(
                          avatar: const Icon(Icons.person_outline, size: 18, color: AppColors.navy),
                          label: Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          backgroundColor: AppColors.orangeSoft,
                          side: BorderSide(color: AppColors.orange.withAlpha(140)),
                          onPressed: () => _pickSuggestion(s),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),

              // العدد
              _numberField(
                controller: _piecesCtrl,
                label: 'عدد القطع *',
                icon: Icons.grid_view_rounded,
                big: true,
                validator: (String? v) => (parseAmount(v ?? '') ?? 0) < 1 ? 'أدخل عدد القطع' : null,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _numberField(
                      controller: _costCtrl,
                      label: 'كلفة القطعة *',
                      helper: 'كم كلّفتني القطعة',
                      validator: (String? v) => parseAmount(v ?? '') == null ? 'مطلوب' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _numberField(
                      controller: _priceCtrl,
                      label: 'سعر القطعة *',
                      helper: 'بكم بعت القطعة',
                      validator: (String? v) => (parseAmount(v ?? '') ?? 0) <= 0 ? 'مطلوب' : null,
                    ),
                  ),
                ],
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
                      selectedColor: AppColors.navy,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: currency == code ? AppColors.navy : AppColors.line),
                      onSelected: (bool _) => setState(() => _currency = code),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              _buildTransportCard(currency),
              const SizedBox(height: 14),

              TextFormField(
                controller: _notesCtrl,
                minLines: 1,
                maxLines: 3,
                style: const TextStyle(fontSize: 16),
                decoration: fieldDecoration(
                  label: 'ملاحظات (اختياري)',
                  hint: 'مثال: العنوان، رقم السيارة...',
                  icon: Icons.notes,
                ),
              ),
              const SizedBox(height: 14),
              _buildDateCard(),
              const SizedBox(height: 16),

              _buildSummary(preview),
              const SizedBox(height: 18),

              FilledButton.icon(
                onPressed: _saving ? null : () => _save(thenShare: false),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: AppColors.navyDark,
                  minimumSize: const Size.fromHeight(60),
                  textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 20, fontWeight: FontWeight.w700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: const Icon(Icons.check_circle_outline, size: 26),
                label: Text(_isEditing ? 'حفظ التعديل' : 'حفظ البيعة'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving ? null : () => _save(thenShare: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.navy,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.navy, width: 1.6),
                  minimumSize: const Size.fromHeight(54),
                  textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('حفظ وطباعة PDF للبيعة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numberField({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    String? helper,
    bool big = false,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: const <TextInputFormatter>[ThousandsInputFormatter()],
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      style: TextStyle(fontSize: big ? 26 : 19, fontWeight: FontWeight.w700),
      decoration: fieldDecoration(label: label, icon: icon).copyWith(
        helperText: helper,
        helperStyle: const TextStyle(fontSize: 12, color: AppColors.muted),
      ),
      validator: validator,
    );
  }

  Widget _buildTransportCard(String currency) {
    final int trips = _trips;
    final double total = _tripFee > 0 ? trips * _tripFee : 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.orangeSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.orange.withAlpha(150)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.local_shipping_rounded, color: AppColors.orangeDark, size: 26),
              SizedBox(width: 8),
              Text('أجرة النقل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.navy)),
              SizedBox(width: 6),
              Text('(اختياري)', style: TextStyle(fontSize: 13, color: AppColors.muted)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _numberField(
                  controller: _capacityCtrl,
                  label: 'حمولة السيارة',
                  helper: 'كم قطعة بالنقلة',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _numberField(
                  controller: _tripFeeCtrl,
                  label: 'أجرة النقلة',
                  helper: 'أجرة النقلة الواحدة',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Text('عدد النقلات:', style: TextStyle(fontSize: 15, color: AppColors.text)),
              const SizedBox(width: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: trips > 0 ? () => setState(() => _tripsOverride = trips - 1) : null,
                icon: const Icon(Icons.remove_circle_outline, color: AppColors.navy),
              ),
              Text('$trips', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.navy)),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _tripsOverride = trips + 1),
                icon: const Icon(Icons.add_circle_outline, color: AppColors.navy),
              ),
              if (_tripsOverride != null)
                TextButton(
                  onPressed: () => setState(() => _tripsOverride = null),
                  child: const Text('تلقائي'),
                ),
            ],
          ),
          if (_capacity > 0 && _pieces > 0 && _tripsOverride == null)
            Text(
              '${formatNumber(_pieces.toDouble())} قطعة ÷ ${formatNumber(_capacity.toDouble())} بالنقلة = $trips نقلة',
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          const SizedBox(height: 8),
          const Text('أجرة النقل على:', style: TextStyle(fontSize: 15, color: AppColors.text)),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(child: _payerChoice(TransportPayer.plant, 'المكبس', 'تنخصم من الربح')),
              const SizedBox(width: 8),
              Expanded(child: _payerChoice(TransportPayer.customer, 'الزبون', 'تنضاف على القبض')),
            ],
          ),
          if (total > 0) ...<Widget>[
            const SizedBox(height: 10),
            StatLine(
              label: 'مجموع أجرة النقل',
              lines: <String>[formatMoney(total, currency)],
              color: AppColors.orangeDark,
              size: 17,
              bold: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _payerChoice(String value, String title, String hint) {
    final bool selected = _payer == value;
    return Material(
      color: selected ? AppColors.navy : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _payer = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.navy : AppColors.line, width: 1.4),
          ),
          child: Column(
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.orange : AppColors.navy,
                ),
              ),
              Text(
                hint,
                style: TextStyle(fontSize: 12, color: selected ? Colors.white70 : AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateCard() {
    final bool auto = _customDate == null;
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
              const Icon(Icons.calendar_month, color: AppColors.orangeDark, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('تاريخ البيع / التسليم', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    Text(
                      formatDateTime(_customDate ?? _openedAt),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      auto ? 'يُسجَّل تلقائياً لحظة الحفظ' : 'تم تحديده يدوياً',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.edit_calendar_outlined, color: AppColors.navy),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(Sale s) {
    final String cur = s.currency;
    final bool loss = s.profit < 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[AppColors.navyLight, AppColors.navyDark],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: <Widget>[
          StatLine(
            label: 'قيمة البلوك (${formatNumber(s.pieces.toDouble())} × ${formatNumber(s.unitPrice)})',
            lines: <String>[formatMoney(s.saleTotal, cur)],
            color: Colors.white,
            labelColor: Colors.white70,
          ),
          StatLine(
            label: 'التكلفة (${formatNumber(s.pieces.toDouble())} × ${formatNumber(s.unitCost)})',
            lines: <String>[formatMoney(s.costTotal, cur)],
            color: Colors.white,
            labelColor: Colors.white70,
          ),
          if (s.transportTotal > 0)
            StatLine(
              label: 'أجرة النقل (${s.transportOnCustomer ? 'على الزبون' : 'على المكبس'})',
              lines: <String>[formatMoney(s.transportTotal, cur)],
              color: Colors.white,
              labelColor: Colors.white70,
            ),
          const Divider(color: Colors.white24, height: 18),
          StatLine(
            label: 'القبض من الزبون',
            lines: <String>[formatMoney(s.collected, cur)],
            color: AppColors.orange,
            labelColor: Colors.white,
            size: 21,
            bold: true,
          ),
          StatLine(
            label: loss ? 'خسارة' : 'صافي الربح',
            lines: <String>[formatMoney(s.profit, cur)],
            color: loss ? const Color(0xFFFF8A80) : const Color(0xFF5BE3B0),
            labelColor: Colors.white,
            size: 21,
            bold: true,
          ),
        ],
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontSize: 15, color: AppColors.muted, fontWeight: FontWeight.w600)),
    );
  }
}

class _ProductChoice extends StatelessWidget {
  const _ProductChoice({required this.product, required this.selected, required this.onTap});

  final BlockProduct product;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.navy : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 74,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.orange : AppColors.line, width: selected ? 2.4 : 1.2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(product.icon, color: selected ? AppColors.orange : product.color, size: 24),
              const SizedBox(height: 2),
              Text(
                product.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.navy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
