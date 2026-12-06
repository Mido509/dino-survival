#!/usr/bin/env bash
# Every French text of the game has its English (locale/en.po). Usage: tests/i18n_test.sh
set -u
cd "$(dirname "$0")/.."
python3 -I tools/i18n.py check > /tmp/i18n.out 2>&1 && { tail -1 /tmp/i18n.out; echo "I18N TEST OK"; exit 0; }
cat /tmp/i18n.out | tail -40; echo "I18N TEST FAILED (ajouter l'anglais dans locale/en.po)"; exit 1
