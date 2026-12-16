"""Splits the jeans out of MakeHuman's male_casualsuit04 into a jeans-only clothing asset.

Run from the folder that contains MakeHuman's `data` directory (with the 1.2 base assets installed):
    python3 make_jeans_asset.py
It writes data/clothes/male_jeans01/.
"""
import collections
import os

SRC = 'data/clothes/male_casualsuit04'
DST = 'data/clothes/male_jeans01'
SRC_UUID = '402c35f6-0cf4-4d22-af5b-0cc58fb2b617'
NEW_UUID = '5b0d6d1e-7c1f-4c63-9a55-6a1f3a2e9b01'
# Only hide body vertices this far (MakeHuman units, decimetres) below the waistband, so the
# stomach above the jeans stays intact.
WAIST_MARGIN = 1.0

os.makedirs(DST, exist_ok=True)
lines = open(f'{SRC}/male_casualsuit04.obj').read().split('\n')
v_lines = [l for l in lines if l.startswith('v ')]
vt_lines = [l for l in lines if l.startswith('vt ')]
f_lines = [l for l in lines if l.startswith('f ')]
verts = [tuple(map(float, l.split()[1:4])) for l in v_lines]
faces = [[tuple(int(a) if a else 0 for a in x.split('/')) for x in l.split()[1:]] for l in f_lines]

# The suit is two unconnected pieces (shirt and jeans); find them with a union-find.
parent = list(range(len(verts)))


def find(x):
    while parent[x] != x:
        parent[x] = parent[parent[x]]
        x = parent[x]
    return x


for face in faces:
    for corner in face[1:]:
        parent[find(corner[0] - 1)] = find(face[0][0] - 1)
pieces = collections.defaultdict(list)
for i in range(len(verts)):
    pieces[find(i)].append(i)
jeans = sorted(next(p for p in pieces.values() if min(verts[i][1] for i in p) < -5))
remap = {old: new for new, old in enumerate(jeans)}
kept_faces = [f for f in faces if f[0][0] - 1 in remap]
used_vt = sorted({c[1] for f in kept_faces for c in f})
vt_map = {old: new + 1 for new, old in enumerate(used_vt)}
with open(f'{DST}/male_jeans01.obj', 'w') as out:
    for i in jeans:
        out.write(v_lines[i] + '\n')
    for t in used_vt:
        out.write(vt_lines[t - 1] + '\n')
    for f in kept_faces:
        out.write('f ' + ' '.join(f'{remap[c[0] - 1] + 1}/{vt_map[c[1]]}' for c in f) + '\n')
top = max(verts[i][1] for i in jeans)

base = [tuple(map(float, l.split()[1:4])) for l in open('data/3dobjs/base.obj') if l.startswith('v ')]
text = open(f'{SRC}/male_casualsuit04.mhclo').read().split('\n')
verts_at = text.index('verts 0')
delete_at = text.index('delete_verts')
fit_lines = text[verts_at + 1:verts_at + 1 + len(verts)]
tokens = ' '.join(text[delete_at + 1:]).split()
hidden = []
i = 0
while i < len(tokens):
    if i + 2 < len(tokens) and tokens[i + 1] == '-':
        hidden += list(range(int(tokens[i]), int(tokens[i + 2]) + 1))
        i += 3
    else:
        hidden.append(int(tokens[i]))
        i += 1
hidden = [h for h in hidden if base[h][1] < top - WAIST_MARGIN]
header = [l.replace(SRC_UUID, NEW_UUID).replace('male_casualsuit04', 'male_jeans01')
          for l in text[:verts_at] if not l.startswith('#')]
with open(f'{DST}/male_jeans01.mhclo', 'w') as out:
    out.write('# Jeans only, split from male_casualsuit04\n' + '\n'.join(header) + '\nverts 0\n')
    out.write('\n'.join(fit_lines[i] for i in jeans) + '\ndelete_verts\n' + ' '.join(map(str, hidden)) + '\n')
material = open(f'{SRC}/male_casualsuit04.mhmat').read()
material = material.replace('male_casualsuit04_', '../male_casualsuit04/male_casualsuit04_')
material = material.replace('name male_casualsuit04', 'name male_jeans01')
open(f'{DST}/male_jeans01.mhmat', 'w').write(material)
print(f'jeans: {len(jeans)} vertices, hiding {len(hidden)} body vertices')
