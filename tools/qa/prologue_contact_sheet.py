"""Build a local contact sheet with an A/B wipe and measured first-hit coordinates."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / 'artifacts' / 'ink'
PAGE = '''<!doctype html><html lang="zh"><meta charset="utf-8">
<title>东方梦华录｜序章构景校样</title>
<style>
*{box-sizing:border-box}body{background:#101a26;color:#e0e7ef;font:15px/1.6 system-ui;margin:2vw auto;width:min(94vw,1280px)}
h1{font:600 29px serif;letter-spacing:.06em}small,p{color:#acbdd2}button,a{color:#acd3ef}button{border:1px solid #3c5367;background:none;padding:7px 12px;cursor:pointer;margin:0 6px 6px 0}button.active{background:#ffe0ab;color:#172d3e}
figure{margin:8px 0;position:relative;aspect-ratio:16/9;cursor:crosshair;background:#26354a}img,canvas{position:absolute;width:100%;height:100%;inset:0}#cut{position:absolute;top:0;bottom:0;border-left:1px solid white;pointer-events:none}
label{display:flex;align-items:center;gap:15px}input{flex:1;accent-color:#edb871}output{color:#ffd9a5;display:block;min-height:2em;overflow-wrap:anywhere}svg{background:#172538;width:100%}a{margin-right:1em}summary{cursor:pointer}nav{margin:16px 0 10px}
</style>
<small>EAST OF BABEL　／　PROLOGUE　　·　　GODOT 4.8　/　FORWARD+　/　1280 × 720　/　__TIME__</small>
<h1>山城序章 · 构景校样</h1>
<p>同一关卡装配，冻结角色与飞艇初始姿态。拖动滑杆比较材质与天空，指向画面查询最近的结构采样点。深度图不含角色、雾与界面。</p>
<nav></nav>
<label>__LEFT__ <input id="split" type="range" min="0" max="100" value="28"> __RIGHT__</label>
<figure><img id="plain" alt="__LEFT__"><img id="paint" alt="__RIGHT__"><canvas width="64" height="36"></canvas><span id="cut"></span></figure>
<label><button id="depth">切换深度图</button><a id="old">__LEFT__原图</a><a id="newpic">__RIGHT__原图</a><a href="space_faces.json">空间审计 JSON</a></label><output></output>
<h2>白模通路 · XZ 俯视</h2><p id="summary"></p>
<svg viewBox="-25 -70 240 82" role="img" aria-label="路线，浅色为高处"></svg>
<details><summary>共面复核 · 七机位首命中</summary><p id="audit"></p><div id="pairs"></div></details>
<script>
const data=__DATA__, q=s=>document.querySelector(s), figure=q('figure'), canvas=q('canvas'),ctx=canvas.getContext('2d');
const titles=['坡巷飞艇','跨巷廊桥','临崖栈道','魁星广场','帝国大道','云桥望塔','山城鸟瞰'];
let grid=[], showDepth=false;
function wipe(){const v=q('#split').value+'%';q('#paint').style.clipPath=`inset(0 0 0 ${v})`;q('#cut').style.left=v;canvas.style.display=showDepth?'block':'none'}
function select(i){const v=Object.values(data.views)[i];q('#plain').src=q('#old').href=`__A__${i+1}.png`;q('#paint').src=q('#newpic').href=`__B__${i+1}.png`;
 document.querySelectorAll('nav button').forEach((el,j)=>el.classList.toggle('active',i===j));
 grid=[];ctx.fillStyle='#18233b';ctx.fillRect(0,0,64,36);
 for(const s of v.visible){const [x,y,k,a,b,c,r]=s;grid[y*64+x]=s;ctx.fillStyle=`hsl(${Math.min(218,Math.log1p(r)*41)},68%,62%)`;ctx.fillRect(x,y,1,1)}
 q('output').textContent=`可见结构 ${v.visible.length} / 2304 格　·　近暖远冷　·　深色为空景`;wipe()}
titles.forEach((title,i)=>{const b=document.createElement('button');b.textContent=`0${i+1}  ${title}`;b.onclick=()=>select(i);q('nav').append(b)});
figure.onpointermove=e=>{const rect=figure.getBoundingClientRect(),x=Math.floor(64*(e.clientX-rect.left)/rect.width),y=Math.floor(36*(e.clientY-rect.top)/rect.height),s=grid[64*y+x];q('output').textContent=s?`${s[2]}　·　XYZ (${s.slice(3,6).map(v=>v.toFixed(2)).join(', ')}) m　·　距相机 ${s[6].toFixed(2)} m　·　面 ${s[7]}`:'空景 / 未采到结构'};
q('#depth').onclick=()=>{showDepth=!showDepth;wipe()};q('#split').oninput=wipe; select(Math.min(4, Math.max(0, Object.keys(data.views).length - 1)));
let length=0;
for (const leg of data.legs){const route=data.route.slice(leg.offset,leg.offset+leg.count);for(let j=1;j<route.length;j++){
 const a=route[j-1],b=route[j];length+=Math.hypot(...a.map((v,k)=>v-b[k]));const l=document.createElementNS('http://www.w3.org/2000/svg','line');
 for(const [k,v] of Object.entries({x1:a[0],y1:a[2],x2:b[0],y2:b[2],stroke:`hsl(${197-a[1]*7},72%,${44+a[1]*1.6}%)`,'stroke-width':1.35,'stroke-linecap':'round'}))l.setAttribute(k,v); q('svg').append(l)}}
q('#summary').textContent=`${data.legs.length} 段　·　${length.toFixed(1)} m　·　不可达 ${data.blocked.length} 段　·　检查异常 ${data.issues.length} 项　·　起点在左，终点为塔前广场`;
const f=data.faces||{overlaps:0,sampled_pairs:0,sampled_mixed:0,groups:{}};q('#audit').textContent=`全场同向重叠 ${f.overlaps} 对，其中采样命中 ${f.sampled_pairs} 对，异材质 ${f.sampled_mixed} 对。几何命中不等于画面闪烁。`;
for (const [k,g] of Object.entries(f.groups)) for(const r of g.sampled||[]){const el=document.createElement('p');el.textContent=`${k.split(' | ')[0]}　·　${r[4]} / ${r[5]}　·　${r[2]}　·　${r[3].toFixed(4)} m²`;q('#pairs').append(el)}
</script></html>'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--night', action='store_true', help='compare daytime and night gouache')
    parser.add_argument('--dir', type=Path, default=ROOT, help='artifacts directory containing PNGs and space_faces.json')
    args = parser.parse_args()
    root = args.dir
    night = args.night
    a, b = ('paint', 'night') if night else ('plain', 'paint')
    left, right = ('日间漫绘', '夜间漫绘') if night else ('原 PBR', '漫绘 PBR')
    page = (PAGE.replace('__TIME__', '日夜对照' if night else '16:30')
            .replace('__A__', a).replace('__B__', b)
            .replace('__LEFT__', left).replace('__RIGHT__', right))
    problems = []
    faces_path = root / 'space_faces.json'
    if not faces_path.is_file():
        problems.append(f'missing {faces_path}')
    for i in range(1, 8):
        for prefix in (a, b):
            path = root / f'{prefix}{i}.png'
            if not path.is_file():
                problems.append(f'missing {path}')
                continue
            with path.open('rb') as image:
                header = image.read(24)
            if header[:8] != b'\x89PNG\r\n\x1a\n' or header[16:24] != b'\0\0\x05\0\0\0\x02\xd0':
                problems.append(f'expected 1280x720 PNG: {path}')
    if problems:
        raise SystemExit('Cannot build contact sheet:\n  - ' + '\n  - '.join(problems))
    data = json.loads(faces_path.read_text(encoding='utf-8'))
    target = root / ('day-night.html' if night else 'review.html')
    payload = json.dumps(data, separators=(',', ':')).replace('<', r'\u003c')
    target.write_text(page.replace('__DATA__', payload), encoding='utf-8')
    print(target)


if __name__ == '__main__':
    main()
