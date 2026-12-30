import '../core/arabic.dart';

/// نوع الكلمة الرقمية.
enum NumKind {
  digits,
  unit,
  ten,
  hundredWord,
  hundreds,
  thousand,
  thousandValue,
  million,
  millionValue,
  billion,
  half,
  quarter,
  except,
}

/// كلمة رقمية بعد التصنيف.
class NumWord {
  const NumWord(this.kind, this.value, {this.hasAnd = false, this.prefixB = false});

  final NumKind kind;
  final double value;

  /// بدأت بـ «و» (وخمسين).
  final bool hasAnd;

  /// بدأت بـ «ب» (بمليون).
  final bool prefixB;

  bool get isMultiplier =>
      kind == NumKind.thousand || kind == NumKind.million || kind == NumKind.billion;
}

final Map<String, (NumKind, double)> _dict = _buildDict();

Map<String, (NumKind, double)> _buildDict() {
  final Map<String, (NumKind, double)> m = <String, (NumKind, double)>{};
  void add(NumKind k, double v, List<String> words) {
    for (final String w in words) {
      m[arNorm(w)] = (k, v);
    }
  }

  add(NumKind.unit, 0, <String>['صفر']);
  add(NumKind.unit, 1, <String>['واحد', 'وحدة', 'واحدة']);
  add(NumKind.unit, 2, <String>['اثنين', 'اتنين', 'اثنان', 'تنين', 'ثنتين', 'تنتين', 'اثنتين', 'اثنا', 'اتنا']);
  add(NumKind.unit, 3, <String>['ثلاثة', 'تلاتة', 'ثلاث', 'تلات']);
  add(NumKind.unit, 4, <String>['أربعة', 'اربعة', 'أربع', 'اربع']);
  add(NumKind.unit, 5, <String>['خمسة', 'خمس']);
  add(NumKind.unit, 6, <String>['ستة', 'ست']);
  add(NumKind.unit, 7, <String>['سبعة', 'سبع']);
  add(NumKind.unit, 8, <String>['ثمانية', 'تمانية', 'ثماني', 'ثمان', 'تمان']);
  add(NumKind.unit, 9, <String>['تسعة', 'تسع']);
  add(NumKind.unit, 10, <String>['عشرة', 'عشر']);
  add(NumKind.unit, 11, <String>['حدعش', 'حداعش', 'احدعش', 'احداعش', 'حدعشر', 'إحدعش']);
  add(NumKind.unit, 12, <String>['اتناعش', 'اطناعش', 'طناعش', 'طناش', 'اطناش', 'اثناعش', 'اتنعش']);
  add(NumKind.unit, 13, <String>['تلطاش', 'تلتطاش', 'تلتعش', 'تلطعش', 'ثلطعش', 'تلاتعش']);
  add(NumKind.unit, 14, <String>['أربعطاش', 'اربعطاش', 'اربعتعش', 'اربعطعش']);
  add(NumKind.unit, 15, <String>['خمسطاش', 'خمستعش', 'خمسطعش', 'خمستاش']);
  add(NumKind.unit, 16, <String>['ستاش', 'سطعش', 'ستطاش', 'ستعش']);
  add(NumKind.unit, 17, <String>['سبعطاش', 'سبعتعش', 'سبعطعش']);
  add(NumKind.unit, 18, <String>['تمنطاش', 'تمنتعش', 'تمنطعش', 'ثمنطعش']);
  add(NumKind.unit, 19, <String>['تسعطاش', 'تسعتعش', 'تسعطعش']);

  add(NumKind.ten, 20, <String>['عشرين', 'عشرون']);
  add(NumKind.ten, 30, <String>['ثلاثين', 'تلاتين', 'ثلاثون']);
  add(NumKind.ten, 40, <String>['أربعين', 'اربعين', 'أربعون']);
  add(NumKind.ten, 50, <String>['خمسين', 'خمسون']);
  add(NumKind.ten, 60, <String>['ستين', 'ستون']);
  add(NumKind.ten, 70, <String>['سبعين', 'سبعون']);
  add(NumKind.ten, 80, <String>['ثمانين', 'تمانين', 'ثمانون']);
  add(NumKind.ten, 90, <String>['تسعين', 'تسعون']);

  add(NumKind.hundredWord, 100, <String>['مية', 'مئة', 'مائة', 'ماية', 'ميت', 'مئه']);
  add(NumKind.hundreds, 200, <String>['ميتين', 'مئتين', 'مئتان', 'ميتان', 'متين', 'مايتين']);
  add(NumKind.hundreds, 300,
      <String>['تلتمية', 'تلتميت', 'ثلاثمية', 'ثلاثمئة', 'ثلاثمائة', 'تلاتمية', 'ثلثمائة', 'تلتمئة', 'تلتماية']);
  add(NumKind.hundreds, 400, <String>['أربعمية', 'اربعمية', 'اربعميت', 'أربعمئة', 'أربعمائة', 'اربعماية']);
  add(NumKind.hundreds, 500, <String>['خمسمية', 'خمسميت', 'خمسمئة', 'خمسمائة', 'خمسماية']);
  add(NumKind.hundreds, 600, <String>['ستمية', 'ستميت', 'ستمئة', 'ستمائة', 'ستماية']);
  add(NumKind.hundreds, 700, <String>['سبعمية', 'سبعميت', 'سبعمئة', 'سبعمائة', 'سبعماية']);
  add(NumKind.hundreds, 800,
      <String>['تمنمية', 'تمنميت', 'ثمانمئة', 'ثمانمائة', 'تمانمية', 'ثمنمائة', 'تمنمئة', 'تمنماية']);
  add(NumKind.hundreds, 900, <String>['تسعمية', 'تسعميت', 'تسعمئة', 'تسعمائة', 'تسعماية']);

  add(NumKind.thousand, 1000, <String>['ألف', 'الف', 'آلاف', 'الاف', 'تلاف', 'تالاف', 'آلف', 'ألوف', 'الوف']);
  add(NumKind.thousandValue, 2000, <String>['ألفين', 'الفين', 'ألفان', 'الفان']);
  add(NumKind.million, 1000000, <String>['مليون', 'ملايين', 'ملاين', 'مليونا', 'ملايبن']);
  add(NumKind.millionValue, 2000000, <String>['مليونين', 'مليونان']);
  add(NumKind.billion, 1000000000, <String>['مليار', 'مليارات', 'بليون']);

  add(NumKind.half, 0.5, <String>['نص', 'نصف']);
  add(NumKind.quarter, 0.25, <String>['ربع']);
  add(NumKind.except, 0, <String>['الا', 'إلا']);
  return m;
}

final RegExp _digitsRe = RegExp(r'^\d+(\.\d+)?$');

/// يصنّف كلمة (بعد التوحيد) إن كانت رقماً. [next] الكلمة التالية (لكلمات مثل «تمن» و«تلت»).
NumWord? classifyNumber(String norm, {String? next}) {
  if (norm.isEmpty) return null;
  if (_digitsRe.hasMatch(norm)) {
    return NumWord(NumKind.digits, double.parse(norm));
  }
  final NumWord? direct = _lookup(norm, next: next);
  if (direct != null) return direct;
  if (norm.length > 2 && norm.startsWith('و')) {
    final String rest = norm.substring(1);
    if (_digitsRe.hasMatch(rest)) return NumWord(NumKind.digits, double.parse(rest), hasAnd: true);
    final NumWord? w = _lookup(rest, next: next);
    if (w != null) return NumWord(w.kind, w.value, hasAnd: true);
    if (rest.length > 2 && rest.startsWith('ب')) {
      final NumWord? wb = _lookup(rest.substring(1), next: next);
      if (wb != null) return NumWord(wb.kind, wb.value, hasAnd: true, prefixB: true);
    }
  }
  if (norm.length > 2 && norm.startsWith('ب')) {
    final NumWord? w = _lookup(norm.substring(1), next: next);
    if (w != null && w.kind != NumKind.except) return NumWord(w.kind, w.value, prefixB: true);
  }
  return null;
}

NumWord? _lookup(String w, {String? next}) {
  // «تمن» (ثمن = سعر) و«تلت» (ثلث) أرقام فقط قبل مضاعف: تمن تلاف، تلت ملايين.
  if (w == 'تمن' || w == 'تلت' || w == 'ثلث') {
    final (NumKind, double)? n = next == null ? null : _dict[next];
    final bool beforeMultiplier = n != null &&
        (n.$1 == NumKind.thousand || n.$1 == NumKind.million || n.$1 == NumKind.hundredWord);
    if (!beforeMultiplier) return null;
    return NumWord(NumKind.unit, w == 'تمن' ? 8 : 3);
  }
  final (NumKind, double)? e = _dict[w];
  if (e == null) return null;
  return NumWord(e.$1, e.$2);
}

/// نتيجة قراءة رقم من عدة كلمات.
class NumberSpan {
  const NumberSpan(this.start, this.end, this.value, {this.prefixB = false});

  final int start;
  final int end;
  final double value;

  /// الرقم مسبوق بـ «ب» ملتصقة (بمليون).
  final bool prefixB;
}

/// يقرأ رقماً يبدأ من الكلمة [start] في قائمة كلمات موحّدة.
/// يفهم: 1500000 ، 1.5 مليون ، مليون ونص ، مليون و500 ألف ، خمسمية ألف ، تلت تلاف ، ميتين وخمسين ، نص مليون ، مليونين إلا ربع.
NumberSpan? readNumber(
  List<String> words,
  int start, {
  bool Function(int index)? isBlocked,
  bool Function(int index)? isUnitWord,
}) {
  final int n = words.length;
  if (start >= n) return null;
  bool blocked(int i) => isBlocked != null && isBlocked(i);
  if (blocked(start)) return null;

  NumWord? classifyAt(int i) => classifyNumber(words[i], next: i + 1 < n ? words[i + 1] : null);

  final NumWord? first = classifyAt(start);
  if (first == null) return null;
  if (first.kind == NumKind.except) return null;

  double total = 0;
  double current = 0;
  double lastScale = 0;
  double lastMult = 0; // آخر مضاعف (ألف/مليون)
  bool scaleInCurrent = false;
  bool any = false;
  bool except = false;
  bool needAnd = false; // بعد «ألف/مليون» نحتاج «و» لنكمل نفس الرقم
  NumKind? prevKind;
  bool pendingAnd = false; // كلمة «و» منفصلة قبل الكلمة الحالية
  int end = start;
  int i = start;

  // «نص مليون» / «ربع مليون»
  if (first.kind == NumKind.half || first.kind == NumKind.quarter) {
    if (start + 1 < n && !blocked(start + 1)) {
      final NumWord? next = classifyAt(start + 1);
      if (next != null && next.isMultiplier && !next.hasAnd) {
        current = first.value;
        any = true;
        prevKind = NumKind.unit;
        end = start;
        i = start + 1;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }

  while (i < n) {
    if (blocked(i)) break;
    final String w = words[i];
    if (w == 'و') {
      if (!any) break;
      if (i + 1 < n && !blocked(i + 1) && classifyAt(i + 1) != null) {
        pendingAnd = true;
        i++;
        continue;
      }
      break;
    }
    final NumWord? c = classifyAt(i);
    if (c == null) break;
    final bool joined = c.hasAnd || pendingAnd;
    pendingAnd = false;

    // «50 ألف و3 أيام»: الرقم بعد «و» يتبعه وحدة (أيام، كيس...) فهو رقم مستقل.
    if (any &&
        joined &&
        needAnd &&
        !c.isMultiplier &&
        c.kind != NumKind.half &&
        c.kind != NumKind.quarter &&
        isUnitWord != null &&
        i + 1 < n &&
        isUnitWord(i + 1)) {
      break;
    }

    if (any) {
      // متى تبدأ كلمة رقماً جديداً بدل أن تكمل الرقم الحالي؟
      if (c.prefixB) break;
      if (needAnd && !joined && !(c.isMultiplier && prevKind == NumKind.digits)) {
        if (c.kind != NumKind.half && c.kind != NumKind.quarter && c.kind != NumKind.except) break;
      }
      if (!joined) {
        final bool continues = (c.kind == NumKind.hundredWord &&
                (prevKind == NumKind.unit || prevKind == NumKind.digits)) ||
            (c.isMultiplier &&
                (prevKind == NumKind.unit ||
                    prevKind == NumKind.ten ||
                    prevKind == NumKind.digits ||
                    prevKind == NumKind.hundreds ||
                    prevKind == NumKind.hundredWord)) ||
            (c.kind == NumKind.unit && c.value == 10 && prevKind == NumKind.unit && current > 0 && current < 10) ||
            (c.kind == NumKind.except) ||
            ((c.kind == NumKind.half || c.kind == NumKind.quarter) && except);
        if (!continues) break;
      }
    } else if (c.kind == NumKind.half || c.kind == NumKind.quarter || c.kind == NumKind.except) {
      break;
    }

    // بعد «و» بلشنا مجموعة جديدة (مليون وخمس مية ألف)
    if (joined && !c.isMultiplier) needAnd = false;

    switch (c.kind) {
      case NumKind.digits:
        current += c.value;
        scaleInCurrent = false;
        break;
      case NumKind.unit:
        if (c.value == 10 && prevKind == NumKind.unit && current > 0 && current < 10 && !joined) {
          current += 10; // خمسة عشر
        } else {
          current += c.value;
        }
        break;
      case NumKind.ten:
        current += c.value;
        break;
      case NumKind.hundredWord:
        if (current > 0 && current < 10 && !joined) {
          current *= 100; // تلات مية
        } else {
          current += 100;
        }
        lastScale = 100;
        scaleInCurrent = true;
        break;
      case NumKind.hundreds:
        current += c.value;
        lastScale = 100;
        scaleInCurrent = true;
        break;
      case NumKind.thousand:
        total += (current == 0 ? 1 : current) * 1000;
        current = 0;
        lastScale = 1000;
        lastMult = 1000;
        scaleInCurrent = false;
        needAnd = true;
        break;
      case NumKind.thousandValue:
        total += c.value;
        lastScale = 1000;
        lastMult = 1000;
        scaleInCurrent = false;
        needAnd = true;
        break;
      case NumKind.million:
        total += (current == 0 ? 1 : current) * 1000000;
        current = 0;
        lastScale = 1000000;
        lastMult = 1000000;
        scaleInCurrent = false;
        needAnd = true;
        break;
      case NumKind.millionValue:
        total += c.value;
        lastScale = 1000000;
        lastMult = 1000000;
        scaleInCurrent = false;
        needAnd = true;
        break;
      case NumKind.billion:
        total += (current == 0 ? 1 : current) * 1000000000;
        current = 0;
        lastScale = 1000000000;
        lastMult = 1000000000;
        scaleInCurrent = false;
        needAnd = true;
        break;
      case NumKind.half:
      case NumKind.quarter:
        final double part = c.value * (lastScale == 0 ? 1 : lastScale);
        if (scaleInCurrent) {
          current += except ? -part : part;
        } else {
          total += except ? -part : part;
        }
        except = false;
        break;
      case NumKind.except:
        if (i + 1 < n) {
          final NumWord? nx = classifyAt(i + 1);
          if (nx != null && (nx.kind == NumKind.half || nx.kind == NumKind.quarter)) {
            except = true;
            i++;
            continue;
          }
        }
        i = n; // إنهاء
        continue;
    }
    any = true;
    prevKind = c.kind;
    end = i;
    i++;
  }
  if (!any) return null;
  // «مليون وميتين» = 1,200,000 (الألف مفهومة بعد المليون)
  if (lastMult >= 1000000 && current > 0 && current < 1000) {
    current *= 1000;
  }
  final double value = total + current;
  if (value <= 0) return null;
  return NumberSpan(start, end, value, prefixB: first.prefixB);
}
