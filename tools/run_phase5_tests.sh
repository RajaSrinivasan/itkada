#!/usr/bin/env bash
# Phase 5: the phase 4 suite plus a 2D translation registration check.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

bash "${ROOT}/tools/run_phase4_tests.sh"
"${ROOT}/bin/registration_tests"
echo "phase 5 checks passed"
