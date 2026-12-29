#!/usr/bin/env bash
# Creates the Flutter project next to this folder and copies the SheD code in.
# Usage: bash create-app.sh
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
app="$(dirname "$src")/shed_app"

command -v flutter >/dev/null || { echo "flutter not found: run 'source ~/.bashrc' first" >&2; exit 1; }
[[ ! -e "$app" ]] || { echo "$app already exists; not overwriting it" >&2; exit 1; }

flutter config --enable-web
flutter create --org com.shed --platforms=android,web --project-name shed_app "$app"
# replace the starter code of the project created just above
rm -rf "${app:?}/lib" "${app:?}/test"
cp -r "$src/lib" "$src/test" "$app/"
cd "$app"
flutter pub add flutter_riverpod go_router
flutter analyze || true
flutter test || true

printf '\nRun it:\n  cd %s\n  flutter run -d web-server --web-port 5000\nthen open http://localhost:5000 in your Windows browser.\n' "$app"
