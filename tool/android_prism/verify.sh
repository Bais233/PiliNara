#!/usr/bin/env bash
set -euo pipefail
mkdir -p android-checks
build_tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
"$build_tools/aapt" dump badging "$APK" > android-checks/badging.txt
grep -E '^(package:|sdkVersion:|targetSdkVersion:|native-code:|launchable-activity:|application-label:)' android-checks/badging.txt
"$build_tools/apksigner" verify --min-sdk-version 28 --max-sdk-version 28 "$APK"
"$build_tools/apksigner" verify --verbose --print-certs "$APK" \
  | tee android-checks/signature.txt
grep -Eq '^Verified using v2 scheme .*: true' android-checks/signature.txt
grep -Fq 'CN=PiliNara Prism Test' android-checks/signature.txt
python3 - "$APK" <<'PY'
from pathlib import Path
import re
import sys
import zipfile

text = Path('android-checks/badging.txt').read_text()
assert "package: name='com.example.pilinara.prism'" in text
assert "launchable-activity: name='com.example.pilinara.MainActivity'" in text
assert int(re.search(r"sdkVersion:'(\d+)'", text)[1]) <= 28
with zipfile.ZipFile(sys.argv[1]) as apk:
    assert apk.testzip() is None
    for abi in ['armeabi-v7a', 'arm64-v8a', 'x86_64']:
        prefix = f'lib/{abi}/'
        libs = sorted(p[len(prefix):] for p in apk.namelist() if p.startswith(prefix))
        print(abi, *libs)
        assert {'libflutter.so', 'libapp.so'}.issubset(libs)
        assert any('mpv' in name for name in libs)
PY
sha256sum "$APK" | tee android-checks/SHA256SUMS
