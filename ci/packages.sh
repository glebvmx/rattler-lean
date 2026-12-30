#!/usr/bin/env bash
set -euo pipefail
# Exclude all prebuilt STP modules. Lean already searches its own sysroot.
cd lean
lake env printenv LEAN_PATH | tr ':' '\n' | grep '/\.lake/packages/' | paste -sd:
