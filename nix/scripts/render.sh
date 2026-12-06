#!/usr/bin/env bash
set -euo pipefail
out="$(realpath -m "$1")"
python3 nix/scripts/check.py --references .
mkdir -p "$out" .build-home
export HOME="$PWD/.build-home" TZ=UTC LC_ALL=C.UTF-8
export KRAMDOWN_REFCACHEDIR="$PWD/nix/references" KRAMDOWN_OFFLINE=true
export KRAMDOWN_NO_TARGETS=true
stem=draft-seddon-httpbis-subsecond-freshness
kramdown-rfc "$stem.md" > "$out/$stem.xml"
# Fail before xml2rfc can consult an external include or a local cache.
python3 - "$out/$stem.xml" <<'PYCODE'
import sys, xml.etree.ElementTree as ET
r = ET.parse(sys.argv[1]).getroot()
assert not list(r.iter('{http://www.w3.org/2001/XInclude}include')), 'Unresolved bibliography include'
assert r.find('front/date').get('year'), 'Explicit document date required'
PYCODE
document_date=$(sed -n 's/^date: //p' "$stem.md" | head -1)
xml2rfc --no-network --no-external-js --no-rfc-local --date "$document_date" --text --html "$out/$stem.xml"
