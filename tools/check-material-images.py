"""Check frozen material/cookie comparisons, not subjective visual quality.
OpenAI Codex, 2026-09-24. Requires Pillow and numpy.
"""
from pathlib import Path
import argparse
import hashlib
import json
import numpy as np
from PIL import Image

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('profile', type=Path)
parser.add_argument('--lights', action='store_true')
parser.add_argument('--missing', action='store_true')
args = parser.parse_args()
root = args.profile
if args.missing:
    cases = {name: f'ezquake{i:03}.png' for i, name in enumerate(
        ('off', 'on', 'water-off', 'water-on'))}
    pairs = [('off', 'on'), ('water-off', 'water-on')]
    exact = set(pairs)
    log = (root / 'qw/qconsole.log').read_text(errors='replace')
    assert 'MATERIAL_MAP loaded=0' in log
    for name in ('environment', 'waterreflect'):
        assert f'GFX_SELECTED r_cv_{name} enabled=0' in log, name
elif args.lights:
    cases = {name: f'ezquake{i:03}.png' for i, name in enumerate(
        ('off', 'cookies', 'coronas', 'return'))}
    pairs = [('off', 'cookies'), ('cookies', 'coronas'), ('off', 'return')]
    exact = {('off', 'return')}
    log = (root / 'qw/qconsole.log').read_text(errors='replace')
    assert 'RTLIGHTS loaded=1 invalid=0 overflow=0 cookies-missing=0 coronas=1' in log, 'Loose light override was not used'
else:
    cases = {x['name']: x['shot'] for x in json.loads((root / 'material-cases.json').read_text(encoding='utf-8-sig'))}
    pairs = [('normal0', 'normal'), ('normal', 'specular'), ('specular', 'gloss'),
             ('gloss', 'roughness'), ('roughness', 'environment'),
             ('environment', 'metal'), ('metal', 'workflow-off'),
             ('workflow-off', 'workflow-on'), ('metal', 'metal-off'),
             ('metal-off', 'mirror'), ('mirror', 'mirror-off'),
             ('mirror-off', 'parallax'), ('parallax', 'relief'),
             ('relief8', 'relief48'), ('relief48', 'depth-zero'),
             ('depth-fade', 'depth-return'), ('legacy', 'legacy-return'),
             ('model-style-off', 'model-style-on'),
             ('water-legacy', 'water-hdr-msaa'), ('water-hdr-msaa', 'water-waves'),
             ('water-waves', 'water-tint'), ('water-tint', 'water-reflection'),
             ('dm6', 'external-dm6')]
    exact = {('legacy', 'legacy-return')}
images, hashes = {}, {}
for name, file in cases.items():
    paths = list(root.rglob(file))
    assert len(paths) == 1, f'Missing or ambiguous screenshot: {file}'
    images[name] = np.asarray(Image.open(paths[0]).convert('RGB'), dtype=np.int16)
    assert images[name].max() > 8, f'Empty/black test view: {name}'
    hashes[name] = hashlib.sha256(paths[0].read_bytes()).hexdigest()
results = []
for left, right in pairs:
    difference = np.abs(images[left] - images[right])
    changed = int(np.count_nonzero(np.any(difference, axis=-1)))
    result = dict(left=left, right=right, changedPixels=changed,
                  meanAbsoluteChannelDifference=float(difference.mean()),
                  maxChannelDifference=int(difference.max()))
    results.append(result)
    print(json.dumps(result))
    assert (changed == 0 if (left, right) in exact else changed > 0), f'Unexpected image comparison: {left} / {right}'
output = dict(author='OpenAI Codex', date='2026-09-24', profile=root.name,
              comparisons=results, screenshotSHA256=hashes)
(root / 'material-image-results.json').write_text(json.dumps(output, indent=2) + '\n')
print('PASS: frozen image comparisons')
