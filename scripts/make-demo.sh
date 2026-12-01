#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
export VEIL_DEMO_OUTPUT="$project_root/media/.work/native-ui"
export VEIL_DEMO_LANGUAGE=en
bash scripts/test.sh --filter renderDemoFixtures
"${VEIL_DEMO_PYTHON:-python3}" scripts/make-demo.py "$@"
