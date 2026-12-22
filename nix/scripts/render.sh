#!/usr/bin/env bash
# Usage: render.sh OUT [REV]
# Without REV the draft keeps its "-latest" name; with REV (two digits) the
# output is named and labelled as that revision, ready for the datatracker.
set -euo pipefail
out="$(realpath -m "$1")"
rev="${2:-}"
python3 nix/scripts/check.py --references .
mkdir -p "$out" .build-home
export HOME="$PWD/.build-home" TZ=UTC LC_ALL=C.UTF-8
export KRAMDOWN_REFCACHEDIR="$PWD/nix/references" KRAMDOWN_OFFLINE=true
export KRAMDOWN_NO_TARGETS=true
stem=draft-seddon-httpbis-subsecond-freshness
source="$stem.md"
name="$stem"
if [ -n "$rev" ]; then
  [[ "$rev" =~ ^[0-9]{2}$ ]] || { echo "REV must be two digits, such as 01" >&2; exit 2; }
  source="$out/.$stem-$rev.md"
  name="$stem-$rev"
  sed "s/^docname: $stem-latest\$/docname: $name/" "$stem.md" > "$source"
  grep -q "^docname: $name\$" "$source" || { echo "docname line not found" >&2; exit 1; }
fi
kramdown-rfc "$source" > "$out/.$name.v2.xml"
# kramdown-rfc still writes some v2 elements (spanx, list, texttable), which
# the datatracker's idnits3 reports as deprecated; xml2rfc converts them.
xml2rfc --no-network --no-rfc-local --v2v3 "$out/.$name.v2.xml" -o "$out/$name.xml" > /dev/null
python3 nix/scripts/check.py --tidy "$out/$name.xml"
rm -f "$out/.$name.v2.xml" "$out/.$stem-$rev.md"
# Fail before xml2rfc can consult an external include or a local cache.
python3 - "$out/$name.xml" <<'PYCODE'
import sys, xml.etree.ElementTree as ET
r = ET.parse(sys.argv[1]).getroot()
assert not list(r.iter('{http://www.w3.org/2001/XInclude}include')), 'Unresolved bibliography include'
assert r.find('front/date').get('year'), 'Explicit document date required'
PYCODE
python3 nix/scripts/check.py --nits "$out/$name.xml"
document_date=$(sed -n 's/^date: //p' "$stem.md" | head -1)
xml2rfc --no-network --no-external-js --no-rfc-local --date "$document_date" --text --html "$out/$name.xml"
