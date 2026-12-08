#!/usr/bin/env bash
# inject-ipa.sh — chèn AudioSessionFix.dylib vào 1 IPA (chạy trên macOS/Linux)
# Dùng: ./scripts/inject-ipa.sh FreeFire.ipa AudioSessionFix.dylib out.ipa
set -euo pipefail

IPA="${1:?cần đường dẫn IPA}"
DYLIB="${2:?cần đường dẫn dylib}"
OUT="${3:-patched.ipa}"

WORK="$(mktemp -d)"
unzip -q "$IPA" -d "$WORK"
APP="$(/bin/ls -d "$WORK"/Payload/*.app | head -n1)"
BIN_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist" 2>/dev/null || basename "$APP" .app)"
BIN="$APP/$BIN_NAME"

cp "$DYLIB" "$APP/"
if command -v insert_dylib >/dev/null 2>&1; then
    insert_dylib --strip-codesig --in-place "@executable_path/$(basename "$DYLIB")" "$BIN"
else
    echo "!! thiếu insert_dylib — cài: git clone https://github.com/Tyilo/insert_dylib && make" >&2
    exit 1
fi

# ký lại ad-hoc để TrollStore/ESign không từ chối
if command -v ldid >/dev/null 2>&1; then
    ldid -S "$BIN" || true
fi

( cd "$WORK" && zip -qr "$OLDPWD/$OUT" Payload )
rm -rf "$WORK"
echo "OK → $OUT"
