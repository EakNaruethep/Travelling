# Python port of tools/build-map.ps1 + build-final.ps1 (photos taken from the existing index.html)
import json, math, os, re, sys, time, urllib.request
T = sys.argv[1]; OLD = sys.argv[2]; OUT = sys.argv[3]
J = lambda p: json.load(open(p, encoding='utf-8-sig'))
P = J(f'{T}/data/map-points.json'); cache = f'{T}/build/osrm-cache'; os.makedirs(cache, exist_ok=True)
unit = 'กม.'
def f1(v): return f'{v:.1f}'
def leg(a, b):
    f = f'{cache}/{a}_{b}.json'
    if not os.path.exists(f):
        A, B = P[a], P[b]
        u = f"https://router.project-osrm.org/route/v1/driving/{A['lng']},{A['lat']};{B['lng']},{B['lat']}?overview=full&geometries=geojson"
        r = json.load(urllib.request.urlopen(u, timeout=30))['routes'][0]
        json.dump({'km': round(r['distance']/1000, 1), 'min': round(r['duration']/60), 'coords': r['geometry']['coordinates']}, open(f, 'w'))
        time.sleep(0.4)
    return json.load(open(f))
def build_map(days, pins, pxkm, grid=2, scale=5, labels=None):
    legs = []
    for d in days:
        for i in range(len(d['route'])-1):
            g = leg(d['route'][i], d['route'][i+1])
            legs.append(dict(day=d['name'], color=d['color'], a=d['route'][i], b=d['route'][i+1], **g))
    keys = list(dict.fromkeys(k for l in legs for k in (l['a'], l['b'])))
    lats = [P[k]['lat'] for k in keys] + [c[1] for l in legs for c in l['coords']]
    lngs = [P[k]['lng'] for k in keys] + [c[0] for l in legs for c in l['coords']]
    mnla, mxla, mnlo, mxlo = min(lats), max(lats), min(lngs), max(lngs)
    lat0 = (mnla+mxla)/2; kmX = 111.32*math.cos(math.radians(lat0)); kmY = 110.57
    pL, pR, pT, pB = 190, 230, 50, 60
    W = int((mxlo-mnlo)*kmX*pxkm+pL+pR); H = int((mxla-mnla)*kmY*pxkm+pT+pB)
    X = lambda lo: (lo-mnlo)*kmX*pxkm+pL; Y = lambda la: (mxla-la)*kmY*pxkm+pT
    s = [f"<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 {W} {H}' width='100%' style='background:#111217;border-radius:4px;font-family:Sarabun,Segoe UI,sans-serif'>"]
    g = 0
    while g <= W-pL: s.append(f"<line x1='{pL+g:g}' y1='0' x2='{pL+g:g}' y2='{H}' stroke='#1f2228' stroke-width='1'/>"); g += grid*pxkm
    g = 0
    while g <= H: s.append(f"<line x1='0' y1='{pT+g:g}' x2='{W}' y2='{pT+g:g}' stroke='#1f2228' stroke-width='1'/>"); g += grid*pxkm
    for l in legs:
        pts = ' '.join(f'{f1(X(c[0]))},{f1(Y(c[1]))}' for c in l['coords'])
        s.append(f"<polyline points='{pts}' fill='none' stroke='{l['color']}' stroke-width='3.5' stroke-opacity='.85' stroke-linejoin='round' stroke-linecap='round'/>")
    for l in legs:
        m = l['coords'][len(l['coords'])//2]; x, y = X(m[0]), Y(m[1])
        s.append(f"<g><rect x='{f1(x-26)}' y='{f1(y-9)}' width='52' height='18' rx='9' fill='#181b1f' stroke='{l['color']}' stroke-width='1'/><text x='{f1(x)}' y='{f1(y+4)}' font-size='11' fill='{l['color']}' text-anchor='middle'>{f1(l['km'])} {unit}</text></g>")
    seq = {}
    if pins:
        for i, k in enumerate(days[0]['route']): seq.setdefault(k, []).append(chr(65+i))
    for k in keys:
        pt = P[k]; x, y = X(pt['lng']), Y(pt['lat'])
        dx = float(pt.get('dx', 10)); dy = float(pt.get('dy', 4)); anc = pt.get('anchor', 'start')
        fill = '#fade2a' if k == 'chill' else '#e6e7eb'
        if pins:
            col = '#fade2a' if k == 'chill' else days[0]['color']; let = '/'.join(seq[k]); pw = max(11, 5+4*len(let))
            s.append(f"<g transform='translate({f1(x)},{f1(y)})'><g class='pin pin-{k}'><ellipse class='pulse' cx='0' cy='0' rx='9' ry='3.5' fill='{col}' opacity='.5'/><path d='M0,0 C-4,-8 -{pw},-12 -{pw},-21 A{pw},11 0 1 1 {pw},-21 C{pw},-12 4,-8 0,0 Z' fill='{col}' stroke='#111217' stroke-width='1.5'/><text x='0' y='-17' text-anchor='middle' font-size='12' font-weight='700' fill='#111217'>{let}</text></g></g>")
        else:
            s.append(f"<circle cx='{f1(x)}' cy='{f1(y)}' r='{7 if k=='chill' else 5}' fill='{fill}' stroke='#111217' stroke-width='2'/>")
        s.append(f"<text x='{f1(x+dx)}' y='{f1(y+dy)}' font-size='12.5' fill='{fill}' text-anchor='{anc}' stroke='#111217' stroke-width='3.5' paint-order='stroke'>{(labels or {}).get(k, pt['label'])}</text>")
    sy = H-25
    s.append(f"<line x1='{pL}' y1='{sy}' x2='{pL+scale*pxkm:g}' y2='{sy}' stroke='#8e95a3' stroke-width='3'/><text x='{pL}' y='{sy-8}' font-size='11' fill='#8e95a3'>0</text><text x='{pL+scale*pxkm:g}' y='{sy-8}' font-size='11' fill='#8e95a3' text-anchor='middle'>{scale} {unit}</text>")
    s.append(f"<g transform='translate({W-30},34)'><polygon points='0,-18 7,4 0,0 -7,4' fill='#8e95a3'/><text y='18' font-size='12' fill='#8e95a3' text-anchor='middle'>N</text></g>")
    ly = 18
    for d in days:
        s.append(f"<line x1='{W-200}' y1='{ly}' x2='{W-175}' y2='{ly}' stroke='{d['color']}' stroke-width='4'/><text x='{W-168}' y='{ly+4}' font-size='12' fill='{d['color']}'>{d['name']}</text>"); ly += 18
    s.append('</svg>')
    return ''.join(s), [dict(day=l['day'], a=l['a'], b=l['b'], km=l['km'], min=l['min']) for l in legs]
days = J(f'{T}/data/map-days.json')
maps = {}
for n in (1, 2, 3):
    svg, lg = build_map(J(f'{T}/data/map-day{n}.json'), True, 40); maps[n] = (svg, lg)
    open(f'{T}/data/map-legs-day{n}.json', 'w', encoding='utf-8').write(json.dumps(lg, ensure_ascii=False, indent=4))
allsvg, alllg = build_map(days, False, 26)
drive = [dict(name='ขาไป 30 ธ.ค. (ออก 09:00)', color='#7cc493', route=['home', 'banmai'])]
dsvg, dlg = build_map(drive, False, 3, grid=20, scale=50, labels={'banmai': 'ปากช่อง · บ้านไม้ชายน้ำ'})
open(f'{T}/data/map-legs.json', 'w', encoding='utf-8').write(json.dumps(alllg, ensure_ascii=False, indent=4))
# photos from old page
old = open(OLD, encoding='utf-8').read()
photos = {m.group(1): re.findall(r'<img alt="[^"]*" src="([^"]+)"', m.group(2)) for m in re.finditer(r'<div class="pics k-([a-z]+)"><div class="pt">.*?</div>(.*?)</div>', old, re.S)}
html = open(f'{T}/build/template.html', encoding='utf-8-sig').read()
alias = {'market': 'midwinter'}; pincss = []
parts = html.split('<div class="dayrow">')
for n in range(1, min(len(parts), len(days)+1)):
    d = days[n-1]; seq = {}
    for i, k in enumerate(d['route']): seq.setdefault(k, []).append(chr(65+i))
    def sub(m):
        k = m.group(3); pk = alias.get(k, k)
        if pk not in seq: return m.group(0)
        col = '#fade2a' if pk == 'chill' else d['color']
        pincss.append(f".dayrow:has(.row:hover .k-{k}) .pin-{pk} > path, .dayrow:has(.row:hover .k-{k}) .pin-{pk} > text{{animation:pinb .55s ease-in-out infinite}}\n.dayrow:has(.row:hover .k-{k}) .pin-{pk} > .pulse{{animation:pinpulse 1.1s ease-out infinite}}\n")
        return m.group(1) + f"<span class='seq' style='background:{col}'>" + '/'.join(seq[pk]) + '</span>' + m.group(2)
    parts[n] = re.sub(r'(<div class="time">[^<]*</div><div>)((?:(?!<div class="row).)*?\{\{PICS:(\w+)\|)', sub, parts[n], flags=re.S)
html = '<div class="dayrow">'.join(parts)
def pics(m):
    k, t = m.group(1), m.group(2)
    if not photos.get(k): return f'<div class="pics k-{k}" style="display:none"></div>'
    return f'<div class="pics k-{k}"><div class="pt">📷 {t}</div>' + ''.join(f'<img alt="{t}" src="{u}">' for u in photos[k]) + '</div>'
html = re.sub(r'\{\{PICS:([a-z]+)\|([^}]+)\}\}', pics, html)
html = html.replace('{{MAP}}', '<div style="margin:12px 0">' + allsvg + '</div>')
bkin = '<div class="leg"><span>กรุงเทพฯ → Khao Yai Farm Village</span><span>170.4 กม. · ~2 ชม.+</span></div>'
bkout = '<div class="leg"><span>อืมม!..มิลค์ → กรุงเทพฯ</span><span>155.5 กม. · ~2 ชม.+</span></div>'
for n in (1, 2, 3):
    d = days[n-1]; svg, lg = maps[n]
    s = [f"<div class='daymap'><h3 style='color:{d['color']}'>🗺️ เส้นทาง{d['name']}</h3>{svg}<div class='legday'>"]
    if n == 1:
        dsv = dsvg.replace("<svg ", "<svg class='drive' ", 1)
        s = [f"<div class='daymap'><h3 style='color:{d['color']}'>🗺️ เส้นทาง{d['name']}</h3>"
             f"<div class='sub'>🏠 จากบ้านถึงปากช่อง</div>{dsv}<div class='legday'><div class='leg'><span>บ้าน (แถว สน.ประเวศ) → บ้านไม้ชายน้ำ</span><span>{dlg[0]['km']:g} กม. · ~{dlg[0]['min']//60} ชม. {dlg[0]['min']%60} นาที (30 ธ.ค. เผื่อ 3–3.5 ชม.)</span></div></div>"
             f"<div class='sub'>📍 ในพื้นที่เขาใหญ่</div>{svg}<div class='legday'>"]
    tot = 0.0
    for l in lg:
        tot += l['km']; s.append(f"<div class='leg'><span>{P[l['a']]['label']} → {P[l['b']]['label']}</span><span>{l['km']:g} กม. · ~{l['min']} นาที</span></div>")
    if n == 3:
        h = leg(d['route'][-1], 'home'); s.append(f"<div class='leg'><span>{P[d['route'][-1]]['label']} → 🏠 บ้าน (ประเวศ)</span><span>{h['km']:g} กม. · ~{h['min']//60} ชม. {h['min']%60} นาที (1 ม.ค. เผื่อ 3.5–4 ชม.)</span></div>")
    s.append(f"<div class='leg tot'><span>รวมขับในพื้นที่เขาใหญ่</span><span>{round(tot,1):g} กม.</span></div></div><small>เวลาขับตอนรถไม่ติด ช่วงปีใหม่เผื่อเพิ่ม 30–50%</small></div>")
    html = html.replace('{{DAYMAP:%d}}' % n, ''.join(s))
css = ('  .legday{background:#111217;border:1px solid #2c3235;border-radius:10px;padding:8px 12px;margin:10px 0 6px}\n'
 '  .leg{display:flex;justify-content:space-between;gap:8px;font-size:13px;padding:3px 0;border-bottom:1px dashed #2c3235}\n'
 '  .leg span:first-child{flex:1 1 45%}\n  .leg span:last-child{flex:1 1 55%;text-align:right;color:#3ddc84;font-weight:600}\n  .leg.tot{border-bottom:none;font-weight:700}\n  .daymap .sub{font-size:13px;color:#73bf69;margin:6px 0 4px}\n  .daymap svg.drive{max-height:34vh;margin:0 auto}\n'
 '  .seq{display:inline-block;min-width:20px;height:20px;padding:0 5px;box-sizing:border-box;border-radius:10px 10px 10px 2px;color:#111217;font-weight:700;font-size:12px;text-align:center;line-height:20px;margin-right:6px;vertical-align:1px}\n'
 '  .pin > path, .pin > text{transform-box:fill-box;transform-origin:50% 100%}\n  .pin > text{transform-origin:50% 0}\n'
 '  .pin > .pulse{transform-box:fill-box;transform-origin:center;opacity:0}\n'
 '  @keyframes pinb{0%,100%{transform:translateY(0)}45%{transform:translateY(-14px)}60%{transform:translateY(-14px)}}\n'
 '  @keyframes pinpulse{0%{transform:scale(.6);opacity:.8}100%{transform:scale(3.2);opacity:0}}\n' + ''.join(pincss) + '</style>')
html = html.replace('</style>', css, 1)
open(OUT, 'w', encoding='utf-8').write(html)
print(len(html), 'tokens left', len(re.findall(r'\{\{', html)), 'imgs', html.count('<img '), 'svg', html.count('<svg'), 'daymaps', html.count("class='daymap'"))
for n in (2, 3): print(maps[n][1])
