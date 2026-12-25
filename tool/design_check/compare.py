"""Compares the text on every screen with the Figma frames (figma_text.json).

  cd app   && flutter build web --debug --no-web-resources-cdn -t test/dump_text.dart -o build/dump
  cd admin && flutter build web --debug --no-web-resources-cdn -t test/dump_text.dart -o build/dump
  python tool/design_check/compare.py
"""
import base64, json, os, re, sys
sys.stdout.reconfigure(encoding='utf8')
from concurrent.futures import ThreadPoolExecutor
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(os.path.dirname(here))
sys.path.insert(0, os.path.dirname(here))
from web_run import run

figma = json.load(open(os.path.join(here, 'figma_text.json'), encoding='utf8'))
mine = {}
with ThreadPoolExecutor(2) as x:
    for log in x.map(run, [os.path.join(root, a, 'build', 'dump') for a in ('app', 'admin')]):
        for l in log:
            m = re.search(r'DUMP\|(\w+)\|([A-Za-z0-9+/=]+)', l)
            if m: mine[m[1]] = json.loads(base64.b64decode(m[2]).decode('utf8'))
json.dump(mine, open(os.path.join(root, 'app', 'build', 'dump.json'), 'w', encoding='utf8'), ensure_ascii=False)
norm = lambda t: re.sub(r'\s+', ' ', t).strip().lower()
total = same = 0
for k in sorted(figma):
    if len(sys.argv) > 1 and k not in sys.argv[1:]: continue
    if k not in mine: print(k, 'NOT RENDERED'); continue
    left = list(mine[k]); gone = []; style = []
    for t, size, w, fx, fy in figma[k]:
        total += 1
        c = [m for m in left if norm(m[0]) == norm(t)]
        if not c: gone.append(t); continue
        m = min(c, key=lambda m: (abs(m[1] - size) > .6, abs(m[2] - w), abs(m[3] - fx) + abs(m[4] - fy))); left.remove(m); same += 1
        if size and w and (abs(m[1] - size) > .6 or m[2] != w): style.append(f'{t[:26]!r} {size:g}/{w}00 is {m[1]:g}/{m[2]}00')
    if gone or left or style:
        print(f'{k}  missing: {gone}\n     extra: {[m[0] for m in left]}\n     style: {style}')
print(f'{same} of {total} texts match')
