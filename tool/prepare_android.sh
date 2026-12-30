#!/usr/bin/env bash
# يجهّز مشروع أندرويد:
#  1) ينشئ مجلد android بنفس إصدار Flutter المثبّت عندك (إن لم يكن موجوداً)
#  2) يضع اسم التطبيق العربي "مكبس الصحن"
#  3) ينسخ أيقونة التطبيق (عادية + adaptive)
#  4) (اختياري) يثبّت مفتاح توقيع ثابت حتى تُحدَّث النسخ فوق بعضها دون حذف البيانات
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ]; then
  echo ">> flutter create (android فقط)"
  flutter create --platforms=android --org com.makbas --project-name makbas_alsahn --no-pub .
fi

# flutter create يضيف اختباراً افتراضياً لا يناسب هذا التطبيق
rm -f test/widget_test.dart

MANIFEST="android/app/src/main/AndroidManifest.xml"
sed -i.bak 's|android:label="[^"]*"|android:label="مكبس الصحن"|' "$MANIFEST"
rm -f "$MANIFEST.bak"

# صلاحيات التسجيل بالصوت + السماح بالوصول لخدمة التعرف على الكلام (أندرويد 11+)
python3 - "$MANIFEST" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
for perm in ("android.permission.RECORD_AUDIO", "android.permission.INTERNET"):
    if perm not in s:
        s = s.replace("<application", '<uses-permission android:name="%s"/>\n    <application' % perm, 1)
intent = ('<intent>\n            <action android:name="android.speech.RecognitionService" />\n'
          '        </intent>')
if "android.speech.RecognitionService" not in s:
    if "<queries>" in s:
        s = s.replace("<queries>", "<queries>\n        " + intent, 1)
    else:
        s = s.replace("</manifest>", "    <queries>\n        " + intent + "\n    </queries>\n</manifest>", 1)
open(p, "w", encoding="utf-8").write(s)
PY
echo ">> AndroidManifest:"
cat "$MANIFEST"

mkdir -p android/app/src/main/res
cp -r android_res/* android/app/src/main/res/

if [ "${USE_PROJECT_KEYSTORE:-0}" = "1" ] && [ -f tool/debug.keystore ]; then
  mkdir -p "$HOME/.android"
  cp tool/debug.keystore "$HOME/.android/debug.keystore"
  echo ">> تم تثبيت مفتاح التوقيع الثابت"
fi

echo ">> انتهى التجهيز"
