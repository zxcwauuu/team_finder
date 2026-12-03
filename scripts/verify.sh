#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "==> Backend: unit & PostgreSQL integration tests"
if [ -x "$ROOT_DIR/backend/mvnw" ]; then
  (cd "$ROOT_DIR/backend" && ./mvnw -Dapi.version=1.40 test)
else
  (cd "$ROOT_DIR/backend" && mvn -Dapi.version=1.40 test)
fi

echo "==> Flutter: format, analyze, test, web build"
(
  cd "$ROOT_DIR/app"
  dart format --output=none --set-exit-if-changed .
  flutter analyze
  flutter test
  flutter build web --no-web-resources-cdn
)

echo "==> All checks passed"
