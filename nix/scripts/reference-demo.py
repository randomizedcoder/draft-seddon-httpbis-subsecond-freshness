"""Run the pinned cache-chain illustration, or verify its sanitized bundle."""
import argparse
import csv
import hashlib
import importlib.util
import json
import math
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path

REV = 'ba93e9689fbd0e13648d14b4e9c2ae9bc539af7f'
URL = f'github:randomizedcoder/nginx/{REV}?dir=contrib/subsecond-cache'


def calculate(bundle):
    counts = json.loads((bundle / 'origin-counts.json').read_text())
    ages = {}
    with (bundle / 'samples.csv').open() as stream:
        for row in csv.DictReader(stream):
            ages.setdefault(row['path'], []).append(float(row['age_ms']))
    results = []
    for name, policy in [('second', 'max-age=1'), ('fine', 'max-age=0, max-age-ms=100')]:
        values = sorted(ages[name])
        def percentile(f):
            return round(values[max(0, math.ceil(f * len(values)) - 1)], 1)
        results.append({'path': '/' + name, 'policy': policy, 'responses': len(values),
                        'staleness_ms': {'mean': round(sum(values) / len(values), 1),
                                         'p50': percentile(.5), 'p90': percentile(.9),
                                         'p99': percentile(.99), 'max': round(values[-1], 1)},
                        'origin_requests_per_second': round(counts[name] / 10, 1)})
    return results


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, help='New local run directory outside the repository')
    p.add_argument('--verify', type=Path, help='Recompute a sanitized result bundle without Nix')
    args = p.parse_args()
    if args.verify:
        assert calculate(args.verify) == json.loads((args.verify / 'summary.json').read_text())['results']
        print('Published comparison reproduced')
        return
    if not args.output:
        p.error('--output is required; keep raw runs outside the public repository')
    output = args.output.resolve()
    for parent in [Path.cwd(), *Path.cwd().parents]:
        if (parent / 'draft-seddon-httpbis-subsecond-freshness.md').exists() and output.is_relative_to(parent):
            raise SystemExit('Keep demo output outside the public repository')
    output.mkdir(parents=True, exist_ok=False)
    if shutil.disk_usage(output).free < 2 * 1024**3:
        raise SystemExit('At least 2 GiB of free space required')
    metadata = json.loads(subprocess.check_output(['nix', 'flake', 'metadata', '--json', URL]))
    source = Path(metadata['path'])
    harness_dir = source / 'contrib/subsecond-cache'
    if not harness_dir.is_dir():
        harness_dir = source
    build = json.loads(subprocess.check_output(['nix', 'build', URL, '--no-link', '--json', '--no-write-lock-file']))
    binary = Path(build[0]['outputs']['out']) / 'sbin/nginx'
    spec = importlib.util.spec_from_file_location('pinned_layers', harness_dir / 'layers.py')
    harness = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(harness)
    bundle = output / 'published'
    bundle.mkdir()
    counts = {}
    original = harness.summarise
    with (bundle / 'samples.csv').open('w') as stream:
        writer = csv.writer(stream)
        writer.writerow(['path', 'age_ms'])
        def capture(name, policy, edge, origin, seconds):
            counts[name] = len(origin)
            for stamp, sent, _ in edge:
                if sent != '-':
                    writer.writerow([name, (stamp - float(sent)) * 1000])
            return original(name, policy, edge, origin, seconds)
        harness.summarise = capture
        sys.argv = ['layers.py', '--nginx', str(binary), '--layers', '5', '--seconds', '10',
                    '--connections', '4', '--fine-ms', '100', '--output', str(output / 'raw')]
        loads_before = os.getloadavg()
        harness.main()
    (bundle / 'origin-counts.json').write_text(json.dumps(counts, indent=2) + '\n')
    (bundle / 'summary.json').write_text(json.dumps({'results': calculate(bundle)}, indent=2) + '\n')
    manifest = {'source_revision': REV, 'flake': URL,
                'dependency_lock_sha256': hashlib.sha256((harness_dir / 'flake.lock').read_bytes()).hexdigest(),
                'binary_sha256': hashlib.sha256(binary.read_bytes()).hexdigest(),
                'binary_store_identifier': binary.parent.parent.name,
                'host': {'system': platform.system(), 'release': platform.release(),
                         'machine': platform.machine(), 'threads': os.cpu_count()},
                'load_before': loads_before, 'load_after': os.getloadavg(),
                'options': {'layers': 5, 'warmup_seconds': 2, 'seconds': 10, 'connections': 4,
                            'fine_ms': 100, 'delays_ms': [0] * 5},
                'command': 'nix run .#reference-demo -- --output RUN_DIRECTORY',
                'limits': 'One host, one run; nginx whole-second baseline has known age-accounting limitations.'}
    (bundle / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print('Only the published/ directory is suitable for publication; raw/ stays local.')


if __name__ == '__main__':
    main()
