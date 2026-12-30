import '../core/arabic.dart';
import '../core/format.dart';
import '../data/models.dart';
import 'arabic_numbers.dart';

/// طريقة الدفع في البيع واستلام البضاعة.
enum PaidMode { full, partial, none }

/// ما فهمه التطبيق من الجملة (كل الحقول اختيارية).
class EntryDraft {
  EntryType? type;
  bool typeGuessed = false;
  String? party;
  bool partyKnown = false;

  /// اسم محفوظ قريب من المسموع (لعرض «قصدك ...؟»).
  String? partySuggestion;
  double? amount;
  String? currency;
  String? category;
  String? product;
  double? quantity;
  String? unit;

  /// الكمية كما قيلت (100 كيس، نقلتين).
  String? quantityText;
  double? unitPrice;
  double? unitCost;
  double? total;
  int? truckCapacity;
  double? tripFee;
  int? trips;
  double? transportTotal;
  String? transportPayer;
  double? paid;
  PaidMode? paidMode;
  bool? settles;
  String? details;
  DateTime? at;
  String text = '';

  /// كم حقل مهم فهم (لاختيار أفضل نسخة من التعرف على الصوت).
  int get score {
    int s = 0;
    if (type != null) s += typeGuessed ? 1 : 4;
    if (party != null) s += partyKnown ? 3 : 2;
    if (amount != null || unitPrice != null || total != null) s += 3;
    if (quantity != null) s += 1;
    if (category != null || product != null) s += 1;
    return s;
  }

  /// المبلغ الكلي المتوقع للبيعة.
  double? get saleTotalGuess {
    if (quantity != null && unitPrice != null) return quantity! * unitPrice!;
    return total;
  }

  @override
  String toString() {
    final List<String> f = <String>[
      'type=${type?.key}${typeGuessed ? '?' : ''}',
      if (party != null) 'party=$party${partyKnown ? '*' : ''}',
      if (partySuggestion != null) 'suggest=$partySuggestion',
      if (amount != null) 'amount=${formatNumber(amount!)}',
      if (currency != null) 'cur=$currency',
      if (category != null) 'cat=$category',
      if (product != null) 'product=$product',
      if (quantity != null) 'qty=${formatNumber(quantity!)}${unit != null ? ' $unit' : ''}',
      if (unitPrice != null) 'price=${formatNumber(unitPrice!)}',
      if (unitCost != null) 'cost=${formatNumber(unitCost!)}',
      if (total != null) 'total=${formatNumber(total!)}',
      if (truckCapacity != null) 'cap=$truckCapacity',
      if (tripFee != null) 'tripFee=${formatNumber(tripFee!)}',
      if (trips != null) 'trips=$trips',
      if (transportTotal != null) 'transport=${formatNumber(transportTotal!)}',
      if (transportPayer != null) 'payer=$transportPayer',
      if (paidMode != null) 'paidMode=${paidMode!.name}',
      if (paid != null) 'paid=${formatNumber(paid!)}',
      if (settles != null) 'settles=$settles',
      if (details != null) 'details=$details',
      if (at != null) 'at=${formatDate(at!)}',
    ];
    return f.join(' | ');
  }
}

class _Tok {
  _Tok(this.orig, this.norm);

  final String orig;
  final String norm;
  bool used = false;
}

Set<String> _set(List<String> words) => <String>{for (final String w in words) arNorm(w)};

// ------------------------------------------------------------------ الكلمات

final Set<String> _payVerbs = _set(<String>[
  'سلمت', 'سلّمت', 'سلمنا', 'سلمته', 'سلمتو', 'سلمتها', 'سلمتهم', 'سلمنالو', 'سلمتلو',
  'دفعت', 'دفعنا', 'دفعتلو', 'دفعتله', 'دفعتلها', 'دفعتلهم', 'دفعنالو', 'دفعنالهم',
  'عطيت', 'أعطيت', 'اعطيت', 'عطينا', 'أعطينا', 'عطيتو', 'عطيته', 'عطيتها', 'عطيناه', 'اعطيته',
  'حاسبت', 'حاسبنا', 'حاسبتو', 'حاسبته', 'صرفت', 'صرفنا', 'سلفت', 'سلّفت', 'سلفنا', 'سلفتو', 'سلفته', 'سلفتها',
  'حولت', 'حوّلت', 'حولتلو', 'حولتله', 'تسليم', 'اديت', 'أديت', 'سلمه', 'سلمة', 'سلّمه', 'دفعتلن', 'سلمتن',
]);

final Set<String> _advanceVerbs = _set(<String>['سلفت', 'سلّفت', 'سلفنا', 'سلفتو', 'سلفته', 'سلفتها']);

final Set<String> _collectVerbs = _set(<String>[
  'قبضت', 'قبضنا', 'قبضتها', 'قبضتهم', 'قبضتو', 'استلمت', 'استلمنا', 'استلمتهم', 'استلمتها', 'استلمتو',
  'اخدت', 'أخدت', 'اخذت', 'أخذت', 'أخذنا', 'اخدنا', 'اخدتهم', 'وصلني', 'وصلنا', 'وصلتني', 'وصلتنا',
  'اجاني', 'إجاني', 'اجانا', 'إجانا', 'اجتني', 'دفعلي', 'دفعلنا', 'دفعتلي', 'دفعولي', 'رجعلي', 'رجعلنا',
  'سددلي', 'سدد', 'سدّد', 'سددنا', 'حوللي', 'حولي', 'حولولي', 'قبض', 'استلام', 'بعتلي', 'بعتولي', 'دفع',
  'دفعو', 'دفعوا', 'قبضتن',
]);

/// أفعال يمكن أن تعني استلام بضاعة (حسب وجود كلمات بضاعة).
final Set<String> _goodsVerbs = _set(<String>[
  'استلمت', 'استلمنا', 'استلمتها', 'استلمتهم', 'وصلني', 'وصلنا', 'وصلتني', 'وصلتنا', 'وصلت', 'وصل',
  'اجت', 'إجت', 'اجتنا', 'اجانا', 'إجانا', 'اجاني', 'نزلت', 'نزلنا', 'نزل', 'نزلولنا', 'جبنا', 'جبت',
  'جابلنا', 'جابلي', 'جابولنا', 'استلام', 'اجتني',
]);

final Set<String> _buyVerbs = _set(<String>['اشتريت', 'اشترينا', 'شريت', 'شرينا', 'شاري', 'اشتري']);

final Set<String> _saleVerbs = _set(<String>[
  'بعت', 'بعنا', 'بعته', 'بعتو', 'بعتها', 'بعتهم', 'بعناه', 'بعنالو', 'بعنالهم', 'باع', 'بيع', 'بيعة',
  'اشترى', 'اشترا', 'اشتروا', 'اشترو', 'شرى', 'شرا', 'طلعتلو', 'طلّعتلو', 'سحب', 'سحبلو',
]);

final Set<String> _productionVerbs = _set(<String>[
  'انتجنا', 'أنتجنا', 'انتجت', 'أنتجت', 'نتجنا', 'صبينا', 'صبّينا', 'صبيت', 'صبوا', 'صبو',
  'انتاج', 'إنتاج', 'الانتاج', 'طلعنا', 'طلّعنا', 'عملنا', 'اشتغلنا', 'كبسنا', 'كبست', 'انتجو',
]);

final Set<String> _moneyWords = _set(<String>[
  'مصاري', 'مصريات', 'مبلغ', 'دفعة', 'دفعه', 'فلوس', 'مال', 'ليرة', 'ليرات', 'دولار', 'دولارات', 'كاش',
]);

final Set<String> _goodsWords = _set(<String>[
  'نقلة', 'نقلات', 'نقلتين', 'بضاعة', 'بحص', 'بحصة', 'شمينتو', 'شمنتو', 'شيمنتو', 'اسمنت', 'إسمنت',
  'ترابة', 'مازوت', 'مازوط', 'ديزل', 'رمل', 'رملة', 'حصى', 'نحاتة', 'كيس', 'اكياس', 'أكياس', 'شوال',
  'شوالات', 'طن', 'أطنان', 'برميل', 'براميل', 'ليتر', 'لتر', 'حديد', 'مواد', 'بيدون', 'تنكة', 'فولية',
  'عدسية', 'سمسمية', 'زيت', 'قطع', 'غيار', 'كيسين', 'طنين', 'برميلين',
]);

final Set<String> _blockWords = _set(<String>[
  'بلوك', 'بلوكة', 'بلوكه', 'بلك', 'بلوكات', 'حجر', 'حجرة', 'حجار', 'قطعة', 'قطع', 'حبة', 'حبات', 'طوبة', 'طوب',
]);

final Set<String> _hourdiWords = _set(<String>['هوردي', 'هوردية', 'هردي', 'هورد', 'هوردى', 'هرده']);

final Set<String> _size12 = _set(<String>['12', 'طناش', 'اطناش', 'اتناعش', 'اطناعش', 'اثناعش', 'طناعش']);
final Set<String> _size15 = _set(<String>['15', 'خمسطاش', 'خمستعش', 'خمسطعش', 'خمستاش']);
final Set<String> _sizeMarkers = _set(<String>['نمرة', 'نمره', 'نمر', 'قياس', 'مقاس', 'رقم', 'نوع']);

final Map<String, String> _categoryWords = <String, String>{
  for (final String w in <String>['يومية', 'يوميه', 'يوميات', 'اجر', 'اجور', 'عمال', 'عامل', 'شغيل', 'شغيلة',
    'معاش', 'معاشات', 'راتب', 'رواتب', 'اسبوعية', 'شغل', 'اجرة'])
    arNorm(w): ExpenseCategory.labor.key,
  for (final String w in <String>['شمينتو', 'شمنتو', 'شيمنتو', 'اسمنت', 'سمنت', 'ترابة', 'بورتلاند'])
    arNorm(w): ExpenseCategory.cement.key,
  for (final String w in <String>['بحص', 'بحصة', 'حصى', 'حصويات', 'رمل', 'رملة', 'نحاتة', 'فولية', 'عدسية', 'سمسمية'])
    arNorm(w): ExpenseCategory.gravel.key,
  for (final String w in <String>['مازوت', 'مازوط', 'ديزل', 'محروقات', 'بنزين', 'وقود', 'غازوال'])
    arNorm(w): ExpenseCategory.diesel.key,
  for (final String w in <String>['نقل', 'توصيل', 'شحن', 'سائق', 'شوفير', 'سواق'])
    arNorm(w): ExpenseCategory.transport.key,
  for (final String w in <String>['صيانة', 'تصليح', 'تصليحات', 'غيار', 'زيت', 'شحم', 'تبديل', 'كهربجي', 'ميكانيك'])
    arNorm(w): ExpenseCategory.maintenance.key,
  for (final String w in <String>['فاتورة', 'فواتير', 'كهربا', 'كهرباء', 'رسوم', 'ضريبة', 'ضرايب', 'ايجار', 'انترنت',
    'موبايل', 'ضيافة', 'غدا', 'فطور', 'اكل', 'قهوة', 'شاي'])
    arNorm(w): ExpenseCategory.other.key,
};

/// وحدات الكمية (الصيغة الموحّدة → اسم العرض).
final Map<String, String> _unitWords = <String, String>{
  for (final MapEntry<String, String> e in <String, String>{
    'كيس': 'كيس', 'اكياس': 'كيس', 'أكياس': 'كيس', 'شوال': 'شوال', 'شوالات': 'شوال', 'طن': 'طن', 'أطنان': 'طن',
    'اطنان': 'طن', 'متر': 'متر', 'امتار': 'متر', 'مكعب': 'متر مكعب', 'نقلة': 'نقلة', 'نقلات': 'نقلة',
    'سيارة': 'سيارة', 'سيارات': 'سيارة', 'ليتر': 'ليتر', 'لتر': 'ليتر', 'ليترات': 'ليتر', 'برميل': 'برميل',
    'براميل': 'برميل', 'بيدون': 'بيدون', 'بيدونات': 'بيدون', 'تنكة': 'تنكة', 'تنكات': 'تنكة', 'يوم': 'يوم',
    'ايام': 'يوم', 'أيام': 'يوم', 'ساعة': 'ساعة', 'ساعات': 'ساعة', 'اسبوع': 'أسبوع', 'اسابيع': 'أسبوع',
    'شهر': 'شهر', 'اشهر': 'شهر', 'شهور': 'شهر', 'كيلو': 'كيلو', 'كغ': 'كيلو', 'عامل': 'عامل', 'عمال': 'عامل',
  }.entries)
    arNorm(e.key): e.value,
};

/// كلمات المثنى: نقلتين = 2 نقلة.
final Map<String, String> _dualUnits = <String, String>{
  for (final MapEntry<String, String> e in <String, String>{
    'نقلتين': 'نقلة', 'كيسين': 'كيس', 'طنين': 'طن', 'برميلين': 'برميل', 'يومين': 'يوم', 'سيارتين': 'سيارة',
    'ساعتين': 'ساعة', 'اسبوعين': 'أسبوع', 'جمعتين': 'أسبوع', 'شهرين': 'شهر', 'بيدونين': 'بيدون',
    'تنكتين': 'تنكة', 'شوالين': 'شوال',
  }.entries)
    arNorm(e.key): e.value,
};

final Set<String> _priceMarkers =
    _set(<String>['القطعة', 'الحبة', 'البلوكة', 'الواحدة', 'الوحدة', 'سعر', 'بسعر', 'السعر', 'سعرها', 'سعره', 'سعرهم',
      'الحجرة', 'الكيس', 'الطن', 'الليتر', 'البرميل', 'وحدة', 'واحدة', 'قطعة', 'حبة', 'بلوكة', 'حجرة']);
final Set<String> _transportMarkers =
    _set(<String>['نقل', 'النقل', 'التوصيل', 'توصيل', 'اجرة', 'الاجرة', 'أجرة', 'الأجرة', 'اجار', 'الشحن', 'شحن']);
final Set<String> _tripMarkers = _set(<String>['نقلة', 'النقلة', 'السيارة', 'سيارة', 'الطلعة', 'طلعة', 'الرحلة']);
final Set<String> _definiteTrips = _set(<String>['النقلة', 'السيارة', 'الطلعة', 'الرحلة', 'النقلات']);
final Set<String> _capacityMarkers = _set(<String>[
  'حمولة', 'حمولتها', 'الحمولة', 'بتحمل', 'تحمل', 'تشيل', 'بتشيل', 'بتاخد', 'تاخد', 'بتعبي', 'حمولته', 'بتساع', 'تساع',
]);
final Set<String> _paidMarkers = _set(<String>[
  'قبضت', 'قبضنا', 'دفع', 'دفعلي', 'دفعلنا', 'استلمت', 'اخدت', 'أخدت', 'مقدم', 'عربون', 'دفعة', 'واصل', 'وصلني',
  'دفعت', 'دفعنا', 'سلمت', 'سلمته', 'المدفوع', 'مدفوع', 'نزل',
]);
final Set<String> _costMarkers =
    _set(<String>['كلفة', 'تكلفة', 'الكلفة', 'التكلفة', 'كلفتني', 'بتكلف', 'كلفتها', 'بكلفة', 'كلفتو', 'كلفته', 'تكلفتها']);
final Set<String> _totalMarkers = _set(<String>[
  'المجموع', 'الكل', 'كلهم', 'كلها', 'بالمجمل', 'اجمالي', 'الاجمالي', 'حقهم', 'حقها', 'حقو', 'حقه', 'حسابها',
  'قيمتها', 'بقيمة', 'قيمة', 'بمبلغ', 'مبلغ', 'بحدود', 'حوالي', 'تقريبا', 'ب',
]);

/// «كل وحدة/كل قطعة/كل نقلة»: الكلمة بعد «كل» ليست رقماً.
final Set<String> _perWords = _set(<String>[
  'وحدة', 'واحدة', 'واحد', 'قطعة', 'حبة', 'بلوكة', 'بلوك', 'نقلة', 'كيس', 'طن', 'برميل', 'ليتر', 'سيارة', 'حجرة', 'طلعة',
]);

/// أسماء أشخاص عامة تصلح كاسم بالحساب.
final Map<String, String> _personNouns = <String, String>{
  for (final MapEntry<String, String> e in <String, String>{
    'العمال': 'العمال', 'عمال': 'العمال', 'الشغيلة': 'العمال', 'شغيلة': 'العمال',
    'السواق': 'السواق', 'سواق': 'السواق', 'السائق': 'السائق', 'سائق': 'السائق',
    'الشوفير': 'الشوفير', 'شوفير': 'الشوفير', 'الكهربجي': 'الكهربجي', 'كهربجي': 'الكهربجي',
    'الميكانيكي': 'الميكانيكي', 'ميكانيكي': 'الميكانيكي', 'الحارس': 'الحارس', 'الناطور': 'الناطور',
  }.entries)
    arNorm(e.key): e.value,
};

final Set<String> _detailMarkers =
    _set(<String>['حق', 'مشان', 'منشان', 'عن', 'ثمن', 'تمن', 'لاجل', 'مقابل', 'بدل', 'عشان', 'كرمال', 'لقاء']);

final Set<String> _titles = _set(<String>[
  'ابو', 'أبو', 'ام', 'أم', 'الحاج', 'حاج', 'حجي', 'الحجي', 'المعلم', 'معلم', 'المهندس', 'مهندس', 'الاستاذ',
  'استاذ', 'الشيخ', 'شيخ', 'الدكتور', 'دكتور', 'بيت', 'ابن', 'بنت', 'عمي', 'خالي', 'الست', 'السيد', 'المقاول',
  'مقاول', 'شركة', 'معمل', 'محطة', 'مكتب', 'ورشة', 'مؤسسة', 'ابني', 'اخي', 'خيي', 'جاري',
]);

final Set<String> _lamNonNames = _set(<String>[
  'لسا', 'لسه', 'لسة', 'لحال', 'لحالو', 'لحاله', 'لحالها', 'لهون', 'لهنيك', 'لبكرا', 'لبكره', 'لكل', 'لعند',
  'لاجل', 'لحد', 'لغاية', 'لقدام', 'لورا', 'لانو', 'لأنو', 'لانه', 'لهيك', 'لشو', 'لمين', 'لوين', 'لوحده', 'لوحدو',
  'لازم', 'ليش', 'لسه', 'لكن', 'لما', 'لمّا', 'ليوم', 'لليوم', 'لبعد', 'لتحت', 'لفوق', 'لبره', 'لجوا',
]);

/// أسماء بتبدأ بلام أصلية (ما منشيل اللام منها).
final Set<String> _lamNames = _set(<String>[
  'لؤي', 'لوي', 'ليث', 'لبيب', 'لطفي', 'لينا', 'لمى', 'ليلى', 'ليلي', 'لميس', 'لجين', 'لارا', 'لانا', 'لقمان',
  'لبنى', 'لبنا', 'لونا', 'ليندا', 'لمياء', 'لما', 'لوسي', 'ليان', 'لين', 'لؤلؤ', 'لطيف', 'لطيفة', 'لبيبة',
]);

final Set<String> _prepositions = _set(<String>['ل', 'لـ', 'الى', 'إلى', 'الي', 'لعند', 'عند', 'من', 'مع', 'يا', 'ع']);

final Set<String> _stopWords = _set(<String>[
  'و', 'ب', 'حق', 'مشان', 'منشان', 'عن', 'ثمن', 'سعر', 'بسعر', 'مبلغ', 'بمبلغ', 'مصاري', 'مصريات', 'فلوس', 'دفعة',
  'دفعات', 'اجرة', 'أجرة', 'اجار', 'كاش', 'نقدي', 'نقدا', 'دين', 'عالحساب', 'حساب', 'الحساب', 'حسابه', 'ع',
  'كل', 'اليوم', 'مبارح', 'امبارح', 'البارحة', 'امس', 'تبع', 'بدل', 'اللي', 'يلي', 'قيمة', 'بقيمة', 'تقريبا',
  'يعني', 'منو', 'منه', 'منها', 'الو', 'الها', 'مني', 'الي', 'لي', 'هو', 'هي', 'كمان', 'برضو', 'بس', 'اول', 'قبل',
  'السعر', 'القطعة', 'الحبة', 'النقل', 'نقل', 'سلفة', 'باقي', 'الباقي', 'من', 'الى', 'إلى', 'ل', 'مع', 'عند', 'لعند',
  'ليرة', 'ليرات', 'دولار', 'دولارات', 'سوري', 'يوم', 'تاريخ', 'بتاريخ', 'الساعة', 'المكبس', 'مكبس', 'علينا', 'عليه',
  'الزبون', 'زبون', 'للزبون', 'عالزبون', 'اكتب', 'سجل', 'سجلي', 'سجلت', 'حطيت', 'حط', 'ضيف', 'ضيفلي', 'مصروف', 'مصاريف',
  'كتير', 'شوي', 'هاد', 'هاي', 'هدول', 'كمان', 'تاني', 'عالمكبس', 'للمكبس',
]);

final Set<String> _usdWords = _set(<String>['دولار', 'دولارات', 'دولارين', r'$', 'usd', 'دولارا', 'دولاراً']);
final Set<String> _sypWords = _set(<String>['ليرة', 'ليرات', 'سوري', 'سورية', 'ل.س']);

final Set<String> _yesterday = _set(<String>['مبارح', 'امبارح', 'البارحة', 'امس', 'بالامس', 'مبارحة', 'البارح']);
final Set<String> _before = _set(<String>['قبل', 'اول', 'أول']);
final Map<String, int> _weekdays = <String, int>{
  for (final MapEntry<String, int> e in <String, int>{
    'السبت': 6, 'سبت': 6, 'الاحد': 7, 'الأحد': 7, 'الاتنين': 1, 'الاثنين': 1, 'التلاتا': 2, 'التلات': 2,
    'الثلاثاء': 2, 'الثلاثا': 2, 'الاربعا': 3, 'الأربعاء': 3, 'الاربعاء': 3, 'الخميس': 4, 'الجمعة': 5,
  }.entries)
    arNorm(e.key): e.value,
};

final List<String> _fullPaidPhrases = <String>['كاش', 'نقدي', 'نقدا', 'كامل', 'مدفوع', 'قبضت كل', 'قبضتهم', 'قبضتها', 'دفع كل', 'خالص', 'مخالص']
    .map(arNorm)
    .toList();
final List<String> _debtPhrases = <String>[
  'على الحساب', 'عالحساب', 'ع الحساب', 'على حسابه', 'بالدين', 'دين', 'ما دفع', 'مادفع', 'لسا ما', 'لسه ما',
  'مو مدفوع', 'مش مدفوع', 'بالاجل', 'اجل', 'مؤجل', 'بعدين بيدفع', 'ما قبضت', 'ماقبضت', 'ما دفعت', 'ما دفعنا',
].map(arNorm).toList();
final List<String> _settlePhrases = <String>[
  'سلفة', 'سلفه', 'سلف', 'دين', 'عالحساب', 'على الحساب', 'من الحساب', 'من حسابه', 'على حسابه', 'سداد', 'سددت',
  'سدد', 'باقي', 'الباقي', 'بقية', 'قسط', 'رصيد', 'دفعة من', 'دفعة على', 'من اللي الو', 'من يلي الو', 'تبع الحساب',
].map(arNorm).toList();
final List<String> _customerPays = <String>[
  'على الزبون', 'عالزبون', 'ع الزبون', 'على حساب الزبون', 'الزبون بيدفع', 'عليه النقل', 'النقل عليه', 'على حسابه',
].map(arNorm).toList();
final List<String> _plantPays = <String>[
  'علينا', 'على المكبس', 'عالمكبس', 'ع المكبس', 'على حسابنا', 'النقل علي', 'النقل علينا', 'نحنا بندفع',
].map(arNorm).toList();

// ------------------------------------------------------------------ المحلل

/// يفهم جملة عربية (من الصوت أو الكتابة) ويحوّلها لمسودة عملية.
class CommandParser {
  CommandParser({List<String> knownParties = const <String>[], DateTime? now})
      : _now = now ?? DateTime.now() {
    for (final String p in knownParties) {
      final String n = arNorm(p);
      if (n.isNotEmpty) _known.putIfAbsent(n, () => p);
    }
  }

  final DateTime _now;
  final Map<String, String> _known = <String, String>{};

  /// يختار أفضل فهم من عدة نصوص (اقتراحات التعرف على الصوت).
  EntryDraft parseBest(List<String> alternatives) {
    EntryDraft? best;
    for (final String t in alternatives) {
      if (t.trim().isEmpty) continue;
      final EntryDraft d = parse(t);
      if (best == null || d.score > best.score) best = d;
    }
    return best ?? (EntryDraft()..text = alternatives.isEmpty ? '' : alternatives.first);
  }

  EntryDraft parse(String input) {
    final EntryDraft d = EntryDraft()..text = input.trim();
    String text = normalizeDigits(input);

    // ---- التاريخ بالأرقام: 15/12 أو 15/12/2026
    final RegExp dateRe = RegExp(r'(\d{1,2})\s*[/\-]\s*(\d{1,2})(?:\s*[/\-]\s*(\d{2,4}))?');
    final RegExpMatch? dm = dateRe.firstMatch(text);
    if (dm != null) {
      final int day = int.parse(dm.group(1)!);
      final int month = int.parse(dm.group(2)!);
      int year = dm.group(3) == null ? _now.year : int.parse(dm.group(3)!);
      if (year < 100) year += 2000;
      if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
        DateTime at = DateTime(year, month, day, _now.hour, _now.minute);
        if (dm.group(3) == null && at.isAfter(_now.add(const Duration(days: 1)))) {
          at = DateTime(year - 1, month, day, _now.hour, _now.minute);
        }
        d.at = at;
        text = text.replaceRange(dm.start, dm.end, ' ');
      }
    }

    final List<_Tok> toks = _tokenize(text);
    final int n = toks.length;
    final List<String> norms = <String>[for (final _Tok t in toks) t.norm];
    final String joined = ' ${norms.join(' ')} ';

    bool hasWord(Set<String> set) => toks.any((_Tok t) => _baseForms(t.norm).any(set.contains));
    bool hasPhrase(List<String> phrases) => phrases.any((String p) => joined.contains(' $p '));

    // ---- العملة
    if (hasWord(_usdWords) || joined.contains(r'$')) {
      d.currency = AppCurrency.usd;
    } else if (hasWord(_sypWords) || joined.contains('ل س')) {
      d.currency = AppCurrency.syp;
    }

    // ---- التاريخ بالكلمات
    for (int i = 0; i < n; i++) {
      final String w = toks[i].norm;
      if (w == arNorm('اليوم')) {
        toks[i].used = true;
        d.at ??= _now;
      } else if (_yesterday.contains(w)) {
        toks[i].used = true;
        int back = 1;
        if (i > 0 && _before.contains(toks[i - 1].norm)) {
          back = 2;
          toks[i - 1].used = true;
        }
        d.at ??= _now.subtract(Duration(days: back));
      } else if (_weekdays.containsKey(w)) {
        final int wd = _weekdays[w]!;
        final int diff = (_now.weekday - wd) % 7;
        toks[i].used = true;
        if (i > 0 && toks[i - 1].norm == arNorm('يوم')) toks[i - 1].used = true;
        d.at ??= _now.subtract(Duration(days: diff));
      }
    }

    // ---- نوع العملية
    int verbIdx = -1;
    EntryType? type;
    bool bought = false; // «اشتريت»: الدفع عادةً كامل
    bool advance = false; // «سلّفت»: سلفة عليه
    for (int i = 0; i < n && type == null; i++) {
      final List<String> forms = _baseForms(toks[i].norm, stripAl: false);
      for (final String f in forms) {
        if (_productionVerbs.contains(f)) {
          type = EntryType.production;
        } else if (_buyVerbs.contains(f)) {
          type = EntryType.goods;
          bought = true;
        } else if (_saleVerbs.contains(f)) {
          type = EntryType.sale;
          // «بعتلو مصاري» = أرسلت له مصاري
          if (f.startsWith('بعتل') || f.startsWith('طلعتل')) {
            final bool money = hasWord(_moneyWords);
            final bool block = hasWord(_blockWords) || hasWord(_hourdiWords);
            if (money && !block) type = EntryType.pay;
          }
        } else if (_payVerbs.contains(f)) {
          type = EntryType.pay;
          advance = _advanceVerbs.contains(f);
        } else if (_collectVerbs.contains(f) || _goodsVerbs.contains(f)) {
          final bool canBeGoods = _goodsVerbs.contains(f);
          final bool goodsWord = _hasGoodsWordNotAfterPurpose(toks);
          type = canBeGoods && goodsWord ? EntryType.goods : EntryType.collect;
          if (f == arNorm('بعتلي') || f == arNorm('بعتولي')) type = EntryType.collect;
        }
        if (type != null) {
          verbIdx = i;
          toks[i].used = true;
          break;
        }
      }
    }
    if (type == null) {
      d.typeGuessed = true;
      final bool block = hasWord(_blockWords) || hasWord(_hourdiWords);
      if (block && norms.contains(arNorm('انتاج'))) {
        type = EntryType.production;
      } else if (block) {
        type = EntryType.sale;
      } else if (norms.contains('من') && !hasWord(_goodsWords)) {
        type = EntryType.collect;
      } else if (norms.contains('من') && hasWord(_goodsWords)) {
        type = EntryType.goods;
      } else {
        type = EntryType.pay;
      }
    }
    final EntryType kind = type;
    d.type = kind;

    // ---- نوع البلوك
    if (kind == EntryType.sale || kind == EntryType.production) {
      _detectProduct(toks, d);
    }

    // ---- «كل وحدة / كل نقلة»: الكلمة بعد «كل» ليست رقماً
    for (int i = 0; i + 1 < n; i++) {
      if (toks[i].norm == 'كل' && _baseForms(toks[i + 1].norm).any(_perWords.contains)) {
        toks[i + 1].used = true;
      }
    }

    // ---- الكميات بالمثنى (نقلتين)
    final List<_Quantity> quantities = <_Quantity>[];
    for (int i = 0; i < n; i++) {
      if (toks[i].used) continue;
      for (final String f in _baseForms(toks[i].norm)) {
        final String? unit = _dualUnits[f];
        if (unit != null) {
          quantities.add(_Quantity(2, unit, toks[i].orig, i));
          toks[i].used = true;
          break;
        }
      }
    }

    // ---- الأرقام
    final List<_Span> spans = <_Span>[];
    bool isUnitAt(int k) => _unitOf(toks[k].norm) != null;
    for (int i = 0; i < n; i++) {
      if (toks[i].used) continue;
      final NumberSpan? s = readNumber(
        norms,
        i,
        isBlocked: (int k) => toks[k].used,
        isUnitWord: isUnitAt,
      );
      if (s == null) continue;
      for (int k = s.start; k <= s.end; k++) {
        toks[k].used = true;
      }
      spans.add(_Span(s, _contextBefore(toks, s.start), s.end + 1 < n ? toks[s.end + 1].norm : null,
          s.end + 1 < n ? s.end + 1 : -1));
      i = s.end;
    }

    // ---- الاسم
    _detectParty(toks, verbIdx, kind, d);

    // ---- الفئة
    if (kind == EntryType.pay || kind == EntryType.goods) {
      d.category = _detectCategory(toks);
      if (d.party == null) {
        for (final _Tok t in toks) {
          String? who;
          for (final String f in _baseForms(t.norm)) {
            who ??= _personNouns[f];
          }
          if (who != null) {
            d.party = who;
            d.partyKnown = _known.containsKey(arNorm(who));
            break;
          }
        }
      }
    }

    // ---- توزيع الأرقام على الحقول
    switch (kind) {
      case EntryType.sale:
        _assignSale(d, spans, quantities, toks);
        break;
      case EntryType.production:
        _assignProduction(d, spans);
        break;
      case EntryType.pay:
      case EntryType.collect:
      case EntryType.goods:
        _assignMoney(d, spans, quantities, toks);
        break;
    }

    // ---- طريقة الدفع والحساب
    if (kind == EntryType.sale || kind == EntryType.goods) {
      if (hasPhrase(_debtPhrases)) {
        d.paidMode = PaidMode.none;
      } else if (d.paid != null) {
        d.paidMode = PaidMode.partial;
      } else if (hasPhrase(_fullPaidPhrases)) {
        d.paidMode = PaidMode.full;
      } else if (kind == EntryType.goods &&
          toks.any((_Tok t) => _baseForms(t.norm).any((String f) => f == arNorm('دفعت') || f == arNorm('دفعنا')))) {
        d.paidMode = PaidMode.full;
      }
    }
    if (kind == EntryType.pay && (advance || hasPhrase(_settlePhrases))) d.settles = true;
    if (kind == EntryType.goods && bought && d.paidMode == null) d.paidMode = PaidMode.full;
    if (kind == EntryType.sale) {
      if (hasPhrase(_customerPays)) {
        d.transportPayer = TransportPayer.customer;
      } else if (hasPhrase(_plantPays)) {
        d.transportPayer = TransportPayer.plant;
      }
    }

    // ---- التفاصيل
    d.details = _buildDetails(toks, d, quantities);
    return d;
  }

  // ---------------------------------------------------------------- أدوات

  static List<_Tok> _tokenize(String text) {
    String t = text;
    // فواصل الآلاف: 1,500,000 → 1500000
    final RegExp thousands = RegExp(r'(\d)[,٬](\d{3})(?!\d)');
    String prev;
    do {
      prev = t;
      t = t.replaceAllMapped(thousands, (Match m) => '${m[1]}${m[2]}');
    } while (t != prev);
    // فصل الأرقام عن الحروف: ب2600 → ب 2600
    t = t.replaceAllMapped(RegExp(r'(\d)([^\d\s.])'), (Match m) => '${m[1]} ${m[2]}');
    t = t.replaceAllMapped(RegExp(r'([^\d\s.])(\d)'), (Match m) => '${m[1]} ${m[2]}');
    t = t.replaceAll(r'$', r' $ ');
    // النقطة تبقى فقط بين رقمين (1.5)
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < t.length; i++) {
      final String ch = t[i];
      if (ch == '.') {
        final bool between = i > 0 &&
            i + 1 < t.length &&
            _isDigit(t.codeUnitAt(i - 1)) &&
            _isDigit(t.codeUnitAt(i + 1));
        b.write(between ? '.' : ' ');
      } else {
        b.write(ch);
      }
    }
    t = b.toString().replaceAll(RegExp(r'[،,؛;:!?؟"«»()\[\]{}…\-–—_/\\*+=]'), ' ');
    final List<_Tok> out = <_Tok>[];
    for (final String part in t.split(RegExp(r'\s+'))) {
      if (part.isEmpty) continue;
      final String norm = arNorm(part);
      if (norm.isEmpty) continue;
      out.add(_Tok(part, norm));
    }
    return out;
  }

  static bool _isDigit(int c) => c >= 48 && c <= 57;

  /// صيغ الكلمة بدون السوابق: و، ب، ال، بال، وال، لل، ل.
  static List<String> _baseForms(String w, {bool stripAl = true}) {
    final List<String> forms = <String>[w];
    void add(String f) {
      if (f.length >= 2 && !forms.contains(f)) forms.add(f);
    }

    if (w.startsWith('و') && w.length > 2) add(w.substring(1));
    if (w.startsWith('ب') && w.length > 2) add(w.substring(1));
    if (w.startsWith('ف') && w.length > 3) add(w.substring(1));
    if (stripAl) {
      for (final String p in <String>['وال', 'بال', 'فال', 'لل', 'ال', 'عال']) {
        if (w.startsWith(p) && w.length > p.length + 1) add(w.substring(p.length));
      }
    }
    return forms;
  }

  /// هل في كلمة بضاعة لا تأتي بعد «حق/مشان» (يعني البضاعة هي موضوع العملية وليست سبب الدفع)؟
  static bool _hasGoodsWordNotAfterPurpose(List<_Tok> toks) {
    bool afterPurpose = false;
    for (final _Tok t in toks) {
      if (_detailMarkers.contains(t.norm)) afterPurpose = true;
      if (_baseForms(t.norm).any(_goodsWords.contains)) {
        if (!afterPurpose) return true;
      }
    }
    return false;
  }

  static String? _unitOf(String norm) {
    for (final String f in _baseForms(norm)) {
      final String? u = _unitWords[f];
      if (u != null) return u;
    }
    return null;
  }

  static bool _isBlockWord(String norm) => _baseForms(norm).any(_blockWords.contains);

  static List<String> _contextBefore(List<_Tok> toks, int start) {
    final List<String> ctx = <String>[];
    for (int k = start - 1; k >= 0 && k >= start - 4; k--) {
      ctx.add(toks[k].norm);
    }
    return ctx;
  }

  void _detectProduct(List<_Tok> toks, EntryDraft d) {
    final int n = toks.length;
    for (int i = 0; i < n; i++) {
      final String w = toks[i].norm;
      if (_baseForms(w).any(_hourdiWords.contains)) {
        d.product = BlockProduct.hourdi.key;
        toks[i].used = true;
        return;
      }
    }
    for (int i = 0; i < n; i++) {
      final String w = toks[i].norm;
      final bool marker = _isBlockWord(w) || _sizeMarkers.contains(w);
      if (!marker) continue;
      // بلوك 12 / بلوك نمرة 15 / بلوك اتناعش / بلوك 12 سانتي
      for (int j = i + 1; j < n && j <= i + 2; j++) {
        final String s = toks[j].norm;
        if (_size12.contains(s)) {
          d.product = BlockProduct.b12.key;
          toks[j].used = true;
          return;
        }
        if (_size15.contains(s)) {
          d.product = BlockProduct.b15.key;
          toks[j].used = true;
          return;
        }
        if (!_sizeMarkers.contains(s)) break;
      }
    }
    // «12 سانتي» أو «15 سم»
    for (int i = 0; i + 1 < n; i++) {
      final String next = toks[i + 1].norm;
      if (next == arNorm('سانتي') || next == arNorm('سم') || next == arNorm('سنتي')) {
        if (_size12.contains(toks[i].norm)) {
          d.product = BlockProduct.b12.key;
          toks[i].used = true;
          toks[i + 1].used = true;
          return;
        }
        if (_size15.contains(toks[i].norm)) {
          d.product = BlockProduct.b15.key;
          toks[i].used = true;
          toks[i + 1].used = true;
          return;
        }
      }
    }
  }

  void _detectParty(List<_Tok> toks, int verbIdx, EntryType type, EntryDraft d) {
    final int n = toks.length;

    // 1) أسماء محفوظة (الأطول أولاً)
    int bestLen = 0;
    int bestStart = -1;
    String? bestName;
    for (int i = 0; i < n; i++) {
      if (toks[i].used) continue;
      for (int len = 4; len >= 1; len--) {
        if (len <= bestLen) break;
        if (i + len > n) continue;
        bool free = true;
        for (int k = i; k < i + len; k++) {
          if (toks[k].used) free = false;
        }
        if (!free) continue;
        final List<String> rest = <String>[for (int k = i + 1; k < i + len; k++) toks[k].norm];
        for (final String first in _nameFirstForms(toks[i].norm)) {
          final String cand = <String>[first, ...rest].join(' ');
          final String? known = _known[cand];
          if (known != null) {
            bestLen = len;
            bestStart = i;
            bestName = known;
            break;
          }
        }
      }
    }
    // «أبو أحمد» ليس «أحمد»: إذا قبل الاسم المحفوظ لقب، فهو شخص تاني
    if (bestName != null && bestStart > 0) {
      final _Tok before = toks[bestStart - 1];
      final bool knownHasTitle = _nameFirstForms(toks[bestStart].norm).any(_titles.contains);
      if (!before.used && !knownHasTitle && _nameFirstForms(before.norm).any(_titles.contains)) {
        bestName = null;
      }
    }
    if (bestName != null) {
      for (int k = bestStart; k < bestStart + bestLen; k++) {
        toks[k].used = true;
      }
      d.party = bestName;
      d.partyKnown = true;
      return;
    }

    // 2) استخراج من موقع الكلام
    int start = verbIdx + 1;
    bool isPrep(_Tok t) => _prepositions.contains(t.norm) || _isAla(t);
    while (start < n && (toks[start].used || isPrep(toks[start]))) {
      if (toks[start].used && !isPrep(toks[start])) break;
      start++;
    }
    List<int> idx = _collectName(toks, start, verbIdx, type);
    bool lamName = false;
    if (idx.isEmpty) {
      // الاسم بعد «ل/لـ/من/الى» بمكان آخر بالجملة: «بعت 1200 بلوك 12 لأبو محمود»
      for (int i = 0; i < n && idx.isEmpty; i++) {
        if (toks[i].used) continue;
        final String w = toks[i].norm;
        if (_prepositions.contains(w) && w != 'ع' && i + 1 < n) {
          idx = _collectName(toks, i + 1, verbIdx, type);
        } else if ((w.startsWith('لل') || (w.startsWith('ل') && w.length > 3 && w[1] == 'ا')) &&
            !_stopWords.contains(w)) {
          idx = _collectName(toks, i, verbIdx, type, forcePrefix: true);
        } else if (_isLamName(toks[i])) {
          idx = _collectName(toks, i, verbIdx, type, forcePrefix: true);
          if (idx.isNotEmpty) lamName = true;
        }
      }
    }
    // الاسم قبل الفعل: «سعيد سلمته مليون»
    if (idx.isEmpty && verbIdx > 0) {
      int k = 0;
      while (k < verbIdx && (toks[k].used || _stopWords.contains(toks[k].norm) || isPrep(toks[k]))) {
        k++;
      }
      if (k < verbIdx) {
        final List<int> before = _collectName(toks, k, verbIdx, type);
        idx = before.where((int x) => x < verbIdx).toList();
      }
    }
    if (idx.isEmpty) return;

    final List<String> words = <String>[];
    for (int j = 0; j < idx.length; j++) {
      final _Tok t = toks[idx[j]];
      t.used = true;
      if (j == 0 && lamName) {
        String o = t.orig.substring(1);
        if (o.startsWith('ـ')) o = o.substring(1);
        words.add(o);
      } else {
        words.add(j == 0 ? _stripNamePrefix(t.orig, t.norm, verbIdx >= 0 ? toks[verbIdx].norm : '') : t.orig);
      }
    }
    String name = cleanName(words.join(' '));
    if (name.isEmpty) return;

    // 3) تقريب لاسم محفوظ مشابه (أخطاء التعرف على الصوت)
    final String norm = arNorm(name);
    String? closest;
    double bestSim = 0;
    _known.forEach((String k, String v) {
      double sim = similarity(k, norm);
      // «محمود» ← «أبو محمود»: الاسم المحفوظ فيه الاسم المسموع ككلمة كاملة
      if (sim < 0.75 && norm.length >= 3 && (' $k ').contains(' $norm ')) sim = 0.75;
      if (sim > bestSim) {
        bestSim = sim;
        closest = v;
      }
    });
    if (closest != null && bestSim >= 0.9 && norm.length >= 4) {
      name = closest!;
      d.partyKnown = true;
    } else if (closest != null && bestSim >= (norm.length <= 5 ? 0.8 : 0.7) && norm.length >= 3) {
      d.partySuggestion = closest;
    }
    d.party = name;
  }

  /// صيغ أول كلمة بالاسم (بدون ل/لل/و/ب/من).
  static List<String> _nameFirstForms(String w) {
    final List<String> forms = <String>[w];
    if (w.startsWith('لل') && w.length > 3) forms.add('ال${w.substring(2)}');
    if (w.startsWith('ل') && w.length > 2) forms.add(w.substring(1));
    if (w.startsWith('و') && w.length > 2) forms.add(w.substring(1));
    if (w.startsWith('ب') && w.length > 2) forms.add(w.substring(1));
    return forms;
  }

  static bool _isAla(_Tok t) => t.norm == 'علي' && (t.orig.endsWith('ى') || t.orig == 'عل');

  /// «لسعيد»: اسم مسبوق بلام (بعت ... لسعيد).
  bool _isLamName(_Tok t) {
    final String w = t.norm;
    if (t.used || !w.startsWith('ل') || w.length < 4 || w.startsWith('لل')) return false;
    if (_stopWords.contains(w) || _lamNonNames.contains(w) || _detailMarkers.contains(w)) return false;
    final String rest = w.substring(1);
    return !_isNameStop(_Tok(rest, rest));
  }

  bool _isNameStop(_Tok t) {
    if (t.used) return true;
    final String w = t.norm;
    if (_isAla(t)) return true;
    if (_stopWords.contains(w)) return true;
    if (classifyNumber(w) != null) return true;
    if (_unitOf(w) != null || _dualUnits.containsKey(w)) return true;
    final List<String> forms = _baseForms(w);
    if (forms.length > 1 && forms.skip(1).any(_stopWords.contains)) return true;
    if (forms.any((String f) =>
        _categoryWords.containsKey(f) ||
        _blockWords.contains(f) ||
        _hourdiWords.contains(f) ||
        _goodsWords.contains(f) ||
        _moneyWords.contains(f) ||
        _detailMarkers.contains(f) ||
        _payVerbs.contains(f) ||
        _collectVerbs.contains(f) ||
        _saleVerbs.contains(f) ||
        _productionVerbs.contains(f))) {
      return true;
    }
    return false;
  }

  List<int> _collectName(List<_Tok> toks, int start, int verbIdx, EntryType type, {bool forcePrefix = false}) {
    final List<int> idx = <int>[];
    final int n = toks.length;
    int i = start;
    while (i < n && idx.length < 4) {
      final _Tok t = toks[i];
      // أول كلمة قد تبدأ بـ «ل» (لأبو، للحاج)
      if (idx.isEmpty && (forcePrefix || i == start)) {
        final List<String> forms = _nameFirstForms(t.norm);
        final bool titleWord = forms.any(_titles.contains);
        if (titleWord) {
          if (t.used) break;
          idx.add(i);
          i++;
          continue;
        }
      }
      if (_isNameStop(t)) break;
      if (idx.isNotEmpty) {
        final String firstNorm = toks[idx.first].norm;
        final bool firstIsTitle = _nameFirstForms(firstNorm).any(_titles.contains);
        // اسم بدون لقب: كلمتان كحد أقصى (أحمد الحلبي)
        if (!firstIsTitle && idx.length >= 2) break;
        if (firstIsTitle && idx.length >= 3) break;
      }
      idx.add(i);
      i++;
    }
    // لقب وحده بدون اسم لا يكفي
    if (idx.length == 1 && _nameFirstForms(toks[idx.first].norm).any(_titles.contains)) {
      return <int>[];
    }
    return idx;
  }

  static String _stripNamePrefix(String orig, String norm, String verbNorm) {
    String o = orig;
    if (norm.startsWith('لل') && norm.length > 3) {
      return 'ال${o.substring(2)}';
    }
    if (norm.startsWith('ل') && norm.length > 2) {
      final bool alefAfter = norm[1] == 'ا';
      // «لسعيد» = لـ + سعيد، إلا الأسماء اللي بتبدأ بلام (لؤي، لينا...)
      if ((alefAfter || norm.length >= 4) && !_lamNames.contains(norm)) {
        o = o.substring(1);
        if (o.startsWith('ـ')) o = o.substring(1);
      }
    }
    return o;
  }

  static String? _detectCategory(List<_Tok> toks) {
    final List<String> found = <String>[];
    for (int i = 0; i < toks.length; i++) {
      final List<String> forms = _baseForms(toks[i].norm);
      // «أجرة نقل» = نقل
      if (forms.any((String f) => f == arNorm('اجرة') || f == arNorm('اجار')) && i + 1 < toks.length) {
        final List<String> next = _baseForms(toks[i + 1].norm);
        if (next.any((String f) => f == arNorm('نقل') || f == arNorm('توصيل') || f == arNorm('شحن'))) {
          return ExpenseCategory.transport.key;
        }
      }
      for (final String f in forms) {
        final String? c = _categoryWords[f];
        if (c != null) {
          found.add(c);
          break;
        }
      }
    }
    if (found.isEmpty) return null;
    const List<String> priority = <String>['cement', 'gravel', 'diesel', 'labor', 'maintenance', 'transport'];
    for (final String p in priority) {
      if (found.contains(p)) return p;
    }
    return found.first;
  }

  /// «كل X» أو «كل نقلة X»: سعر للوحدة.
  static bool _perCtx(List<String> ctx) {
    if (ctx.isEmpty) return false;
    if (ctx.first == 'كل') return true;
    return ctx.length > 1 && ctx[1] == 'كل' && _baseForms(ctx.first).any(_perWords.contains);
  }

  static bool _ctxHas(List<String> ctx, Set<String> set, {int within = 3}) {
    for (int k = 0; k < ctx.length && k < within; k++) {
      final List<String> forms = _baseForms(ctx[k]);
      if (forms.any(set.contains)) return true;
    }
    return false;
  }

  _Role _roleOf(_Span s, EntryType type) {
    final String? next = s.next;
    final List<String> ctx = s.before;
    if (next != null) {
      // «2600 الحبة» = سعر الحبة، «1200 حبة» = عدد
      if (type == EntryType.sale && next.startsWith('ال') && _isBlockWord(next)) return _Role.unitPrice;
      if (_isBlockWord(next) || _baseForms(next).any(_hourdiWords.contains)) return _Role.pieces;
      final String? unit = _unitOf(next);
      if (unit != null) {
        if (type == EntryType.sale && unit == 'نقلة') return _Role.trips;
        return _Role.quantity;
      }
    }
    if (type == EntryType.sale) {
      if (_ctxHas(ctx, _capacityMarkers)) return _Role.capacity;
      final bool tripCtx = _ctxHas(ctx, _tripMarkers, within: 2);
      final bool transportCtx = _ctxHas(ctx, _transportMarkers);
      final bool definiteTrip = ctx.take(2).any(_definiteTrips.contains);
      if (tripCtx &&
          (ctx.contains('كل') || transportCtx || definiteTrip || s.prefixB || ctx.isNotEmpty && ctx.first == 'ب')) {
        return _Role.tripFee;
      }
      if (transportCtx) return _Role.transportTotal;
      if (_ctxHas(ctx, _costMarkers)) return _Role.unitCost;
      if (_ctxHas(ctx, _paidMarkers)) return _Role.paid;
      if (_ctxHas(ctx, _priceMarkers)) return _Role.unitPrice;
      if (ctx.isNotEmpty && ctx.first == 'كل') return _Role.unitPrice;
      if (_ctxHas(ctx, _totalMarkers, within: 2) && !s.prefixB && !(ctx.isNotEmpty && ctx.first == 'ب')) {
        return _Role.total;
      }
      return _Role.unknown;
    }
    if (type == EntryType.goods) {
      if (_ctxHas(ctx, _priceMarkers) || _perCtx(ctx) || ctx.take(2).any(_definiteTrips.contains)) {
        return _Role.unitPrice;
      }
      if (_ctxHas(ctx, _paidMarkers)) return _Role.paid;
    }
    return _Role.unknown;
  }

  void _assignMoney(EntryDraft d, List<_Span> spans, List<_Quantity> quantities, List<_Tok> toks) {
    final List<_Span> money = <_Span>[];
    for (final _Span s in spans) {
      final _Role r = _roleOf(s, d.type!);
      switch (r) {
        case _Role.quantity:
        case _Role.pieces:
        case _Role.trips:
          final String unitOrig = s.nextIndex >= 0 ? toks[s.nextIndex].orig : '';
          quantities.add(_Quantity(
            s.span.value,
            _unitOf(s.next ?? '') ?? 'قطعة',
            '${formatQty(s.span.value)} $unitOrig'.trim(),
            s.span.start,
          ));
          if (s.nextIndex >= 0) toks[s.nextIndex].used = true;
          break;
        case _Role.unitPrice:
          d.unitPrice = s.span.value;
          break;
        case _Role.paid:
          d.paid = s.span.value;
          break;
        case _Role.capacity:
        case _Role.tripFee:
        case _Role.transportTotal:
        case _Role.unitCost:
        case _Role.total:
        case _Role.unknown:
          money.add(s);
          break;
      }
    }
    if (money.isNotEmpty) {
      money.sort((_Span a, _Span b) => b.span.value.compareTo(a.span.value));
      d.amount = money.first.span.value;
    }
    if (quantities.isNotEmpty) {
      quantities.sort((_Quantity a, _Quantity b) => a.start.compareTo(b.start));
      d.quantity = quantities.first.value;
      d.unit = quantities.first.unit;
      d.quantityText = quantities.first.display;
    } else if (d.type == EntryType.goods) {
      // «نقلة بحص» بدون رقم = نقلة وحدة
      for (int i = 0; i < toks.length; i++) {
        if (toks[i].used) continue;
        final String? u = _unitOf(toks[i].norm);
        if (u != null && u != 'يوم' && u != 'عامل') {
          d.quantity = 1;
          d.unit = u;
          d.quantityText = toks[i].orig;
          toks[i].used = true;
          break;
        }
      }
    }
    if (d.amount == null && d.unitPrice != null && d.quantity != null) {
      d.amount = d.unitPrice! * d.quantity!;
    }
    if (d.amount != null && d.paid != null && d.paid! > d.amount!) {
      // الرقم الأكبر هو القيمة
      final double t = d.amount!;
      d.amount = d.paid;
      d.paid = t;
    }
  }

  void _assignSale(EntryDraft d, List<_Span> spans, List<_Quantity> quantities, List<_Tok> toks) {
    final List<_Span> unknown = <_Span>[];
    for (final _Span s in spans) {
      final _Role r = _roleOf(s, EntryType.sale);
      switch (r) {
        case _Role.pieces:
          d.quantity ??= s.span.value;
          break;
        case _Role.trips:
          d.trips ??= s.span.value.round();
          if (s.nextIndex >= 0) toks[s.nextIndex].used = true;
          break;
        case _Role.quantity:
          unknown.add(s);
          break;
        case _Role.unitPrice:
          d.unitPrice ??= s.span.value;
          break;
        case _Role.unitCost:
          d.unitCost ??= s.span.value;
          break;
        case _Role.tripFee:
          d.tripFee ??= s.span.value;
          break;
        case _Role.capacity:
          d.truckCapacity ??= s.span.value.round();
          break;
        case _Role.transportTotal:
          d.transportTotal ??= s.span.value;
          break;
        case _Role.paid:
          d.paid ??= s.span.value;
          break;
        case _Role.total:
          d.total ??= s.span.value;
          break;
        case _Role.unknown:
          unknown.add(s);
          break;
      }
    }
    for (final _Quantity q in quantities) {
      if (q.unit == 'نقلة') d.trips ??= q.value.round();
    }
    final bool usd = d.currency == AppCurrency.usd;
    final double perPieceMax = usd ? 50 : 60000;
    for (final _Span s in unknown) {
      final double v = s.span.value;
      if (d.quantity == null && v == v.roundToDouble() && v >= 1 && v <= 200000 && (d.unitPrice != null || unknown.length > 1)) {
        d.quantity = v;
      } else if (d.unitPrice == null && v <= perPieceMax) {
        d.unitPrice = v;
      } else if (d.total == null) {
        d.total = v;
      } else if (d.quantity == null) {
        d.quantity = v;
      }
    }
    if (d.quantity == null && unknown.length == 1 && d.unitPrice != null) {
      d.quantity = unknown.first.span.value;
    }
    if (d.unitPrice == null && d.total != null && d.quantity != null && d.quantity! > 0) {
      d.unitPrice = d.total! / d.quantity!;
    }
    if (d.transportTotal != null) {
      if (d.tripFee == null) {
        final int t = d.trips ?? 1;
        d.trips ??= t;
        d.tripFee = d.transportTotal! / (t == 0 ? 1 : t);
      }
    } else if (d.tripFee != null && d.trips == null && d.truckCapacity == null) {
      d.trips = 1;
    }
    if (d.quantity != null && d.unitPrice != null) {
      d.amount = d.quantity! * d.unitPrice!;
    }
  }

  void _assignProduction(EntryDraft d, List<_Span> spans) {
    for (final _Span s in spans) {
      if (_roleOf(s, EntryType.production) == _Role.pieces) {
        d.quantity ??= s.span.value;
      }
    }
    if (d.quantity == null && spans.isNotEmpty) {
      spans.sort((_Span a, _Span b) => b.span.value.compareTo(a.span.value));
      d.quantity = spans.first.span.value;
    }
  }

  String? _buildDetails(List<_Tok> toks, EntryDraft d, List<_Quantity> quantities) {
    final List<String> parts = <String>[];
    if (d.type == EntryType.pay || d.type == EntryType.goods || d.type == EntryType.collect) {
      if (d.quantityText != null) {
        parts.add(d.quantityText!);
      }
    }
    // الكلام بعد «حق/مشان/عن»
    int markerAt = -1;
    for (int i = 0; i < toks.length; i++) {
      if (_detailMarkers.contains(toks[i].norm)) {
        markerAt = i;
        break;
      }
    }
    final List<String> words = <String>[];
    if (markerAt >= 0) {
      for (int i = markerAt + 1; i < toks.length; i++) {
        final _Tok t = toks[i];
        if (t.used) continue;
        if (_stopWords.contains(t.norm) && !_categoryWords.containsKey(t.norm)) continue;
        if (_sypWords.contains(t.norm) || _usdWords.contains(t.norm)) continue;
        words.add(t.orig);
      }
    } else if (d.type == EntryType.goods || d.type == EntryType.pay) {
      // كلمات البضاعة (بحص فولية، شمينتو بورتلاند)
      for (final _Tok t in toks) {
        if (t.used) continue;
        final List<String> forms = _baseForms(t.norm);
        if (forms.any((String f) => _categoryWords.containsKey(f) || _goodsWords.contains(f))) {
          words.add(t.orig);
        }
      }
    }
    // كلمة الفئة وحدها (بحص) لا تحتاج تفاصيل إذا ما في كمية
    final bool onlyCategory = words.isNotEmpty &&
        words.every((String w) => _baseForms(arNorm(w)).any(_categoryWords.containsKey));
    if (words.isNotEmpty && !(onlyCategory && parts.isEmpty && d.category != ExpenseCategory.other.key)) {
      final String w = words.join(' ');
      if (!parts.any((String p) => p.contains(w))) parts.add(w);
    }
    final String out = cleanName(parts.join(' '));
    return out.isEmpty ? null : out;
  }
}

enum _Role { quantity, pieces, unitPrice, unitCost, tripFee, trips, capacity, transportTotal, paid, total, unknown }

class _Span {
  _Span(this.span, this.before, this.next, this.nextIndex);

  final NumberSpan span;

  /// الكلمات قبل الرقم (الأقرب أولاً).
  final List<String> before;
  final String? next;
  final int nextIndex;

  bool get prefixB => span.prefixB;
}

class _Quantity {
  _Quantity(this.value, this.unit, this.display, this.start);

  final double value;
  final String unit;

  /// كما قيلت: «100 كيس» أو «نقلتين».
  final String display;
  final int start;
}
