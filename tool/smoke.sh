#!/bin/bash
# Installs a release APK on the running emulator, launches it, waits, and fails if it crashed.
# Usage: smoke.sh <apk> <package> <outdir>
APK=$1; PKG=$2; OUT=$3
mkdir -p "$OUT"
adb install -r -g "$APK" > "$OUT/install.txt" 2>&1 || { cat "$OUT/install.txt"; echo "alive=install-failed" > "$OUT/status.txt"; exit 1; }
adb logcat -c
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
for t in 5 15 30 45; do
  sleep $(( t == 5 ? 5 : (t == 15 ? 10 : 15) ))
  adb exec-out screencap -p > "$OUT/screen_${t}s.png" 2>/dev/null
done
adb shell pidof "$PKG" > "$OUT/pid.txt" 2>/dev/null
adb logcat -d > "$OUT/logcat.txt"
grep -n -A60 "FATAL EXCEPTION" "$OUT/logcat.txt" > "$OUT/crash.txt" || true
grep -n "E/flutter\|F libc\|DEBUG   :\|AndroidRuntime" "$OUT/logcat.txt" | head -200 > "$OUT/errors.txt" || true
if [ -s "$OUT/crash.txt" ] || [ ! -s "$OUT/pid.txt" ]; then
  echo "alive=no" > "$OUT/status.txt"
  echo "===== CRASH ($PKG) ====="; head -80 "$OUT/crash.txt"; head -60 "$OUT/errors.txt"
  exit 1
fi
echo "alive=yes" > "$OUT/status.txt"
echo "OK: $PKG still running after 45s"; head -30 "$OUT/errors.txt"
