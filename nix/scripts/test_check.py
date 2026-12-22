"""Table-driven tests for the XML tidy and nits checks in check.py."""
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import check  # noqa: E402

HEAD = '<?xml version="1.0" encoding="UTF-8"?>\n<rfc version="3"><front><title>T</title>'
TAIL = '</front><middle/></rfc>\n'
AUTHOR = '<author fullname="A">{}<address><email>a@example.com</email></address></author>'

# Each row: kind, description, XML body inside <front>, run tidy first, expected.
# expected is "pass" or a substring of the failure message.
ROWS = [
    ('positive', 'v3 elements, no organization', AUTHOR.format(''), False, 'pass'),
    ('positive', 'named organization kept', AUTHOR.format('<organization>Org</organization>'), False, 'pass'),
    ('positive', 'BCP\u00a014 non-breaking space allowed', '<abstract><t>BCP\u00a014</t></abstract>', False, 'pass'),
    ('positive', 'tidy removes empty organization', AUTHOR.format('<organization></organization>'), True, 'pass'),
    ('positive', 'tidy removes self-closed organization', AUTHOR.format('<organization/>'), True, 'pass'),
    ('positive', 'tidy empties a table cell holding only NBSP',
     '<abstract><table><tbody><tr><td align="left">\u00a0</td></tr></tbody></table></abstract>', True, 'pass'),
    ('positive', 'tidy replaces tabs', '<abstract><t>\tindented</t></abstract>', True, 'pass'),
    ('negative', 'spanx is deprecated', '<abstract><t><spanx>x</spanx></t></abstract>', False, '<spanx>'),
    ('negative', 'list is deprecated', '<abstract><t><list><t>x</t></list></t></abstract>', False, '<list>'),
    ('negative', 'texttable, ttcol and c are deprecated',
     '<abstract><texttable><ttcol>h</ttcol><c>x</c></texttable></abstract>', False, '<texttable>'),
    ('negative', 'note title attribute is deprecated', '<note title="About"><t>x</t></note>', False, 'title attribute on <note>'),
    ('negative', 'empty organization without tidy', AUTHOR.format('<organization></organization>'), False, 'empty <organization>'),
    ('negative', 'tab without tidy', '<abstract><t>\tx</t></abstract>', False, '1 tabs'),
    ('boundary', 'organization of only spaces is empty', AUTHOR.format('<organization>  </organization>'), False, 'empty <organization>'),
    ('negative', 'NBSP outside BCP 14 rejected', '<abstract><t>a\u00a0b</t></abstract>', False, 'U+00A0'),
    ('boundary', 'ASCII DEL (U+007F) allowed', '<abstract><t>a\x7fb</t></abstract>', False, 'pass'),
    ('boundary', 'first non-ASCII after NBSP (U+00A1) rejected', '<abstract><t>\u00a1</t></abstract>', False, 'U+00A1'),
    ('corner', 'tidy keeps a named organization', AUTHOR.format('<organization>Org</organization>'), True, 'pass'),
    ('corner', 'tidy does not hide a deprecated element', '<abstract><t><spanx>x</spanx></t></abstract>', True, '<spanx>'),
    ('corner', 'tidy keeps NBSP inside a cell with text', '<abstract><table><tbody><tr><td>a\u00a0b</td></tr></tbody></table></abstract>', True, 'U+00A0'),
    ('corner', 'em dash is not ASCII', '<abstract><t>a\u2014b</t></abstract>', False, 'U+2014'),
]


def run(body, tidy):
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / 'draft.xml'
        path.write_text(HEAD + body + TAIL, encoding='utf-8')
        if tidy:
            check.tidy(path)
        try:
            check.nits(path)
        except AssertionError as error:
            return str(error)
        return 'pass'


def main():
    failures = 0
    for kind, description, body, tidy, expected in ROWS:
        result = run(body, tidy)
        ok = result == 'pass' if expected == 'pass' else expected in result
        failures += not ok
        print(f"{'ok' if ok else 'FAIL'}  {kind:8}  {description}: expected {expected!r}, got {result!r}")
    print(f'{len(ROWS) - failures} of {len(ROWS)} rows passed')
    sys.exit(1 if failures else 0)


if __name__ == '__main__':
    main()
