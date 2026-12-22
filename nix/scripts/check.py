"""Check local documentation links, result formats and pinned bibliography."""
import ast
import csv
from html.parser import HTMLParser
import hashlib
import json
import re
import sys
import urllib.parse
import xml.etree.ElementTree as ET
from pathlib import Path


def headings(path):
    text = path.read_text()
    result = set(re.findall(r'\{#([^}]+)\}', text))
    result.update(re.findall(r'<a\s+id="([^"]+)"', text))
    for heading in re.findall(r'^#{1,6}\s+(.+)$', text, re.M):
        heading = re.sub(r'\{#[^}]+\}', '', heading).strip().lower()
        heading = re.sub(r'<[^>]+>|[`*_]', '', heading)
        result.add(re.sub(r'[^\w\- ]', '', heading).replace(' ', '-'))
    return result


def references(root):
    directory = root / 'nix/references'
    manifest = json.loads((directory / 'manifest.json').read_text())
    names = {item['file'] for item in manifest}
    assert names == {p.name for p in directory.glob('*.xml')}, 'Reference manifest differs from snapshots'
    for item in manifest:
        path = directory / item['file']
        assert hashlib.sha256(path.read_bytes()).hexdigest() == item['sha256'], f'Reference hash mismatch: {path.name}'
        ET.parse(path)
    draft = (root / 'draft-seddon-httpbis-subsecond-freshness.md').read_text()
    needed = set(re.findall(r'^  (RFC\d+|I-D\.[\w-]+):', draft, re.M))
    needed.update(re.findall(r'\{\{!?(RFC\d+)', draft))
    needed.update(['RFC2119', 'RFC8174'])
    for name in needed:
        assert f'reference.{name.replace("RFC", "RFC.", 1) if name.startswith("RFC") else name}.xml' in names, f'Missing reference snapshot: {name}'
    assert re.search(r'^date: \d{4}-\d{2}-\d{2}$', draft, re.M), 'Explicit document date required'


# Elements and attributes that RFC 7991 deprecates; idnits3 warns on each.
DEPRECATED_ELEMENTS = {'c', 'facsimile', 'format', 'list', 'postamble', 'preamble', 'spanx', 'texttable', 'ttcol', 'vspace'}
TITLE_ELEMENTS = {'figure', 'note', 'references', 'section', 'texttable', 'table'}


def tidy(path):
    """Clear what idnits3 comments on but the source cannot control."""
    text = path.read_text(encoding='utf-8')
    # kramdown-rfc writes an empty organization when the author has none.
    text = re.sub(r'\s*<organization\s*(?:/>|>\s*</organization>)', '', text)
    # Some reference abstracts from bibxml are indented with tabs.
    text = text.replace('\t', ' ')
    # Empty Markdown table cells arrive as a lone non-breaking space.
    text = re.sub(r'(<t[dh]\b[^>]*>)\u00a0(</t[dh]>)', r'\1\2', text)
    path.write_text(text, encoding='utf-8')


def nits(path):
    """A local stand-in for the idnits3 checks this draft has tripped."""
    text = path.read_text(encoding='utf-8')
    problems = []
    for element in ET.parse(path).getroot().iter():
        if element.tag in DEPRECATED_ELEMENTS:
            problems.append(f'deprecated element <{element.tag}>')
        if element.tag in TITLE_ELEMENTS and 'title' in element.attrib:
            problems.append(f'deprecated title attribute on <{element.tag}>')
        if element.tag == 'organization' and not (element.text or '').strip():
            problems.append('empty <organization>')
    if '\t' in text:
        problems.append(f'{text.count(chr(9))} tabs')
    # BCP 14's non-breaking space is the only non-ASCII character expected.
    others = sorted({f'U+{ord(ch):04X}' for ch in text.replace('BCP\u00a014', 'BCP 14') if ord(ch) > 127})
    if others:
        problems.append('non-ASCII characters: ' + ', '.join(others))
    assert not problems, f'{path.name}: ' + '; '.join(sorted(set(problems)))
    print(f'{path.name}: no deprecated XML, tabs, empty organization or unexpected non-ASCII')


def main():
    if sys.argv[1] in ('--tidy', '--nits'):
        (tidy if sys.argv[1] == '--tidy' else nits)(Path(sys.argv[2]))
        return
    only_refs = '--references' in sys.argv
    root = Path(sys.argv[-1]).resolve()
    if '--site' in sys.argv:
        class Links(HTMLParser):
            def handle_starttag(self, tag, attrs):
                for key, value in attrs:
                    if key == 'href':
                        url = urllib.parse.urlsplit(value)
                        if not url.scheme and not url.netloc and url.path:
                            target = (root / url.path).resolve()
                            assert target.is_relative_to(root) and target.is_file(), f'Missing site link: {value}'
        Links().feed((root / 'index.html').read_text())
        print('Site links passed')
        return
    references(root)
    if only_refs:
        return
    paths = [root / 'README.md', root / 'CONTRIBUTING.md', root / 'draft-seddon-httpbis-subsecond-freshness.md']
    for directory in ['docs', 'results', 'survey', 'rfcs', 'nix']:
        paths.extend((root / directory).rglob('*.md'))
    for path in paths:
        for match in re.finditer(r'(?<!!)\[[^\]\n]+\]\(([^)\s]+)(?:\s+[^)]*)?\)', path.read_text()):
            url = urllib.parse.urlsplit(match[1])
            if url.scheme or url.netloc:
                continue
            target = (path.parent / urllib.parse.unquote(url.path)).resolve() if url.path else path
            assert target.is_relative_to(root), f'Link outside repository: {path}: {match[1]}'
            assert target.exists(), f'Missing link: {path}: {match[1]}'
            if url.fragment and target.suffix == '.md':
                assert url.fragment in headings(target), f'Missing anchor: {path}: {match[1]}'
    for directory in ['results', 'survey']:
        for path in (root / directory).rglob('*'):
            if path.suffix == '.json':
                json.loads(path.read_text())
            elif path.suffix == '.csv':
                with path.open() as stream:
                    rows = list(csv.reader(stream))
                assert rows and len({len(row) for row in rows}) == 1, f'Malformed CSV: {path}'
    for script in (root / 'nix/scripts').glob('*.py'):
        ast.parse(script.read_text(), filename=str(script))
    print('Repository checks passed')


if __name__ == '__main__':
    main()
