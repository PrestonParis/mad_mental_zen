#!/usr/bin/env bash
# Runs every automated check. Usage: scripts/run_all_tests.sh [--e2e]
#   --e2e  also runs the on-device integration test (needs a booted Android
#          emulator and `firebase emulators:start` running in another terminal)
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== flutter analyze"; flutter analyze
echo "== Dart unit + widget tests"; flutter test
echo "== AI evaluation report"; dart run tool/evaluate_ai.dart | sed -n '1,12p'
echo "== Security rules + server logic tests (emulators)"
firebase emulators:exec --project demo-mental-zen-rules --only firestore,storage "npm --prefix functions run test:rules"

if [[ "${1:-}" == "--e2e" ]]; then
  echo "== End-to-end integration test (screenshots -> evidence/)"
  flutter drive --dart-define=USE_EMULATORS=true \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/app_flow_test.dart
fi
echo "All checks passed."
