#!/usr/bin/env bash
# Phase 4: medical file formats on top of the phase 3 suite.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

bash "${ROOT}/tools/run_phase3_tests.sh"
python3 "${ROOT}/tools/medical_compare.py" "${ROOT}/bin/adaimg"
echo "phase 4 checks passed"
