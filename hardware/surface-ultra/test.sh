#!/usr/bin/env bash
# No hardware access, networking, installation or root privileges.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
./kit.sh verify
python3 -I tests/test_dkms_check.py
bash platform/lid-wake/test.sh
(cd platform/brightness && python3 -I test.py)
for f in kit.sh audio/stage.sh kernel/prepare.sh ../../pkgbuilds/surface-ultra-*/PKGBUILD audio/*/PKGBUILD; do
  bash -n "$f"
done
python3 -I - <<'PY'
from pathlib import Path
import re
for p in Path('.').rglob('*.py'):
    compile(p.read_text(), str(p), 'exec')
for doc in [*Path('.').rglob('*.md'),*Path('../../pkgbuilds').glob('surface-ultra-*/README*.md')]:
    for target in re.findall(r'\]\(([^)# ]+)', doc.read_text()):
        if '://' not in target and not (doc.parent/target).exists():
            raise SystemExit(f'Broken link in {doc}: {target}')
print('Source syntax and local documentation links passed')
PY
