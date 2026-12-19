#!/usr/bin/env bash
# يجهّز مشروع iOS بعد `flutter create`: الأيقونة، اسم التطبيق، الأذونات، والعربي
set -euo pipefail
cd "$(dirname "$0")/.."

PLIST=ios/Runner/Info.plist
PB=/usr/libexec/PlistBuddy

rm -rf ios/Runner/Assets.xcassets/AppIcon.appiconset
cp -R ci/AppIcon.appiconset ios/Runner/Assets.xcassets/AppIcon.appiconset
rm -rf ios/Runner/Assets.xcassets/LaunchImage.imageset
cp -R ci/LaunchImage.imageset ios/Runner/Assets.xcassets/LaunchImage.imageset

set_str() { $PB -c "Delete :$1" "$PLIST" >/dev/null 2>&1 || true; $PB -c "Add :$1 string $2" "$PLIST"; }
set_bool() { $PB -c "Delete :$1" "$PLIST" >/dev/null 2>&1 || true; $PB -c "Add :$1 bool $2" "$PLIST"; }

set_str CFBundleDisplayName "Drip"
set_str CFBundleName "Drip"
set_str CFBundleDevelopmentRegion "ar"
set_str NSLocationWhenInUseUsageDescription "منستعمل موقعك لنحدد مكان التوصيل بدقة ونحسب أجرة الشحن."
set_str NSPhotoLibraryUsageDescription "لإرفاق صورة وصل التحويل عبر شام كاش."
set_str NSCameraUsageDescription "لتصوير وصل التحويل عبر شام كاش."
set_bool ITSAppUsesNonExemptEncryption false
set_bool UIStatusBarHidden false

$PB -c "Delete :CFBundleLocalizations" "$PLIST" >/dev/null 2>&1 || true
$PB -c "Add :CFBundleLocalizations array" "$PLIST"
$PB -c "Add :CFBundleLocalizations:0 string ar" "$PLIST"

$PB -c "Delete :LSApplicationQueriesSchemes" "$PLIST" >/dev/null 2>&1 || true
$PB -c "Add :LSApplicationQueriesSchemes array" "$PLIST"
i=0
for s in whatsapp instagram tel https http; do
  $PB -c "Add :LSApplicationQueriesSchemes:$i string $s" "$PLIST"
  i=$((i+1))
done

# الآيفون بالطول فقط
$PB -c "Delete :UISupportedInterfaceOrientations" "$PLIST" >/dev/null 2>&1 || true
$PB -c "Add :UISupportedInterfaceOrientations array" "$PLIST"
$PB -c "Add :UISupportedInterfaceOrientations:0 string UIInterfaceOrientationPortrait" "$PLIST"

# أقل إصدار iOS
if [ -f ios/Podfile ]; then
  sed -i '' -E "s/^# *platform :ios, '[0-9.]+'/platform :ios, '13.0'/" ios/Podfile || true
fi

# خلفية شاشة الإقلاع بلون البراند
SB=ios/Runner/Base.lproj/LaunchScreen.storyboard
if [ -f "$SB" ]; then
  sed -i '' -E 's/(<color key="backgroundColor"[^>]*)red="1" green="1" blue="1"/\1red="0.6039" green="0.2196" blue="0.0824"/' "$SB" || true
fi

/usr/libexec/PlistBuddy -c "Print" "$PLIST" | head -60
