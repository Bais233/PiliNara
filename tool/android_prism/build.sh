#!/usr/bin/env bash
set -euo pipefail
test "$GITHUB_REPOSITORY" = Bais233/PiliNara
test "$GITHUB_REF" = refs/heads/android-prism
test ! -e android/key.properties
keydir=$(mktemp -d "$RUNNER_TEMP/prism.XXXXXX")
trap 'rm -f "$keydir/test.p12" android/key.properties; rmdir "$keydir"' EXIT
(
  umask 077
  export PRISM_PASS
  PRISM_PASS=$(openssl rand -hex 32)
  echo "::add-mask::$PRISM_PASS"
  keytool -genkeypair -alias prism -keyalg RSA -keysize 2048 -validity 10000 \
    -dname 'CN=PiliNara Prism Test' -storetype PKCS12 \
    -keystore "$keydir/test.p12" -storepass:env PRISM_PASS
  printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=prism\nkeyPassword=%s\n' \
    "$keydir/test.p12" "$PRISM_PASS" "$PRISM_PASS" > android/key.properties
)
flutter build apk --release --target-platform android-arm,android-arm64,android-x64 \
  --dart-define-from-file=pili_release.json --pub
apk="PiliNara-Prism-$version-universal.apk"
cp build/app/outputs/flutter-apk/app-release.apk "$apk"
echo "APK=$apk" >> "$GITHUB_ENV"
