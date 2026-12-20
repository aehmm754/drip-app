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

mkdir -p android/app/src/main/res
cp -r android_res/* android/app/src/main/res/

if [ "${USE_PROJECT_KEYSTORE:-0}" = "1" ] && [ -f tool/debug.keystore ]; then
  mkdir -p "$HOME/.android"
  cp tool/debug.keystore "$HOME/.android/debug.keystore"
  echo ">> تم تثبيت مفتاح التوقيع الثابت"
fi

echo ">> انتهى التجهيز"
