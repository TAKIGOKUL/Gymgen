#!/usr/bin/env bash
# Builds the signed demo APK. Stops at the first failed check.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "1/5 analyze";  flutter analyze --no-fatal-infos >/dev/null || { flutter analyze --no-fatal-infos; exit 1; }
echo "2/5 tests";    flutter test >/tmp/gymgen-test.$$ 2>&1 || { tail -n 40 /tmp/gymgen-test.$$; exit 1; }; rm -f /tmp/gymgen-test.$$
echo "3/5 secrets in the project"
if git ls-files -co --exclude-standard | grep -v '^assets/' | xargs grep -InE '(BEGIN [A-Z ]*PRIVATE KEY|AIza[0-9A-Za-z_-]{35}|sk_live_|rzp_live_|service_role|eyJ[A-Za-z0-9_-]{20,}\.eyJ|storePassword=.+)' -- | grep -v '^tool/build_demo.sh'; then echo "Possible secret found"; exit 1; fi
echo "4/5 known vulnerabilities in packages"
python3 tool/check_packages.py
echo "5/5 build"
flutter build apk --release --target-platform android-arm64 --dart-define=DEMO=true --obfuscate --split-debug-info=dist/symbols
mkdir -p dist && cp build/app/outputs/flutter-apk/app-release.apk dist/GymGen-demo.apk
echo "Ready: dist/GymGen-demo.apk"
