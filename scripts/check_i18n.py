#!/usr/bin/env python3
"""Run only the i18n/addon checks from tests/features/test_i18n_addons.py."""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tests"))

from features import harness, test_i18n_addons  # noqa: F401, E402

for fn in harness.REGISTRY:
    fn()

failed = 0
for r in harness.results:
    print(f"[{r.status}] {r.name}: {r.detail}")
    if r.status != "pass":
        failed += 1

sys.exit(1 if failed else 0)
