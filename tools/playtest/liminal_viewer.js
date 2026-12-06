/* 阈限世界耐久试玩报告：3D 视图（由 liminal_soak.py 内联进 report.html，勿手工引用）。
 * 几何 = 各静态碰撞体的真实三角面（不透明、带深度遮挡）；轨迹点 / anchor / 事件都画在表面上，被楼板和墙挡住时就看不见。
 * 数据块：<script type="text/plain" id="d3-<场景id>"> = base64(zlib(二进制))，布局见 liminal_soak.py 的 pack_scene_data。 */
(function () {
  "use strict";
  const PERSONA_RGB = { wanderer: [0.22, 0.52, 0.95], tourist: [0.15, 0.72, 0.38], chaos: [0.95, 0.5, 0.12] };
  const FALLBACK_RGB = [0.7, 0.3, 0.8];
  let V = null; // 唯一的查看器实例（切场景时复用，避免 WebGL 上下文耗尽）

  // ── 矩阵（列主序） ──
  function mul(a, b) { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) { let s = 0; for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k]; o[c * 4 + r] = s; } return o; }
  function persp(fov, asp, n, f) { const t = 1 / Math.tan(fov / 2), o = new Float32Array(16); o[0] = t / asp; o[5] = t; o[10] = (f + n) / (n - f); o[11] = -1; o[14] = 2 * f * n / (n - f); return o; }
  function sub(a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]; }
  function cross(a, b) { return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]; }
  function norm(a) { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; }
  function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
  function lookAt(e, c, u) { const f = norm(sub(c, e)), s = norm(cross(f, u)), v = cross(s, f), o = new Float32Array(16); o[0] = s[0]; o[4] = s[1]; o[8] = s[2]; o[1] = v[0]; o[5] = v[1]; o[9] = v[2]; o[2] = -f[0]; o[6] = -f[1]; o[10] = -f[2]; o[12] = -dot(s, e); o[13] = -dot(v, e); o[14] = dot(f, e); o[15] = 1; return o; }

  const VS_MESH = `#version 300 es
in vec3 aPos; in vec3 aCol; uniform mat4 uVP; out vec3 vW; out vec3 vCol;
void main(){ vW=aPos; vCol=aCol; gl_Position=uVP*vec4(aPos,1.0); }`;
  const FS_MESH = `#version 300 es
precision highp float; in vec3 vW; in vec3 vCol; uniform float uClip; uniform vec3 uEye; uniform vec2 uYr; uniform float uFlat; out vec4 o;
void main(){
  if(vW.y>uClip) discard;
  vec3 n=normalize(cross(dFdx(vW),dFdy(vW)));
  float up=n.y;
  vec3 base = uFlat>0.5 ? vCol : (up>0.65 ? vec3(.83,.79,.69) : (up<-0.65 ? vec3(.36,.38,.44) : vec3(.60,.64,.73)));
  float l = 0.42 + 0.58*max(dot(n,normalize(vec3(.35,.9,.25))),0.0);
  float h = clamp((vW.y-uYr.x)/max(uYr.y-uYr.x,1.0),0.0,1.0);
  float shade = l*mix(.78,1.0,h);
  float d = length(uEye-vW);
  vec3 col = base*shade;
  col = mix(col, vec3(.96,.97,.98), clamp((d-60.0)/140.0,0.0,.5));
  o=vec4(col,1.0);
}`;
  const VS_PT = `#version 300 es
in vec3 aC; in vec2 aK; in vec3 aCol; uniform mat4 uVP; uniform float uR; uniform float uLift; out vec3 vW; out vec2 vK; out vec3 vCol;
void main(){ vec3 w=aC+vec3(aK.x*uR,uLift,aK.y*uR); vW=w; vK=aK; vCol=aCol; gl_Position=uVP*vec4(w,1.0); }`;
  const FS_PT = `#version 300 es
precision highp float; in vec3 vW; in vec2 vK; in vec3 vCol; uniform float uClip; out vec4 o;
void main(){ if(vW.y>uClip+0.15) discard; float r=length(vK); if(r>1.0) discard; o=vec4(vCol*(1.0-0.3*r*r),1.0); }`;

  function prog(gl, vs, fs) {
    const mk = (t, s) => { const sh = gl.createShader(t); gl.shaderSource(sh, s); gl.compileShader(sh); if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(sh)); return sh; };
    const p = gl.createProgram(); gl.attachShader(p, mk(gl.VERTEX_SHADER, vs)); gl.attachShader(p, mk(gl.FRAGMENT_SHADER, fs)); gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
    return p;
  }

  async function decode(id) {
    const el = document.getElementById("d3-" + id);
    if (!el) throw new Error("没有该场景的 3D 数据");
    const bin = atob(el.textContent.trim());
    const bytes = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    const buf = await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream("deflate"))).arrayBuffer();
    const dv = new DataView(buf), jl = dv.getUint32(0, true);
    const h = JSON.parse(new TextDecoder().decode(new Uint8Array(buf, 4, jl)));
    let off = (4 + jl + 3) & ~3;
    const take = (Ctor, n) => { const a = new Ctor(buf.slice(off, off + n * Ctor.BYTES_PER_ELEMENT)); off = (off + n * Ctor.BYTES_PER_ELEMENT + 3) & ~3; return a; };
    const vq = take(Uint16Array, h.nv * 3);
    const idx = h.idx32 ? take(Uint32Array, h.nt * 3) : take(Uint16Array, h.nt * 3);
    const pq = take(Uint16Array, h.np * 3);
    const pp = take(Uint8Array, h.np);
    const lo = h.lo, sc = [(h.hi[0] - lo[0]) / 65535, (h.hi[1] - lo[1]) / 65535, (h.hi[2] - lo[2]) / 65535];
    const verts = new Float32Array(h.nv * 3);
    for (let i = 0; i < h.nv; i++) for (let k = 0; k < 3; k++) verts[i * 3 + k] = lo[k] + vq[i * 3 + k] * sc[k];
    const pts = new Float32Array(h.np * 3);
    for (let i = 0; i < h.np; i++) for (let k = 0; k < 3; k++) pts[i * 3 + k] = lo[k] + pq[i * 3 + k] * sc[k];
    return { h, verts, idx, pts, pp };
  }

  function octa(out, cx, cy, cz, r, hgt, col) { // 竖向八面体标记（站在表面上，被墙/楼板遮挡）
    const P = [[cx + r, cy + hgt, cz], [cx - r, cy + hgt, cz], [cx, cy + hgt, cz + r], [cx, cy + hgt, cz - r], [cx, cy + hgt * 2, cz], [cx, cy, cz]];
    const F = [[0, 2, 4], [2, 1, 4], [1, 3, 4], [3, 0, 4], [2, 0, 5], [1, 2, 5], [3, 1, 5], [0, 3, 5]];
    for (const f of F) for (const i of f) out.push(P[i][0], P[i][1], P[i][2], col[0], col[1], col[2]);
  }

  function build(gl, S) {
    const h = S.h, d = {};
    // 几何
    const verts = [];
    d.meshN = S.idx.length;
    d.meshV = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, d.meshV);
    const mv = new Float32Array(h.nv * 6); for (let i = 0; i < h.nv; i++) { mv[i * 6] = S.verts[i * 3]; mv[i * 6 + 1] = S.verts[i * 3 + 1]; mv[i * 6 + 2] = S.verts[i * 3 + 2]; }
    gl.bufferData(gl.ARRAY_BUFFER, mv, gl.STATIC_DRAW);
    d.meshI = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, d.meshI); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, S.idx, gl.STATIC_DRAW);
    d.idxType = h.idx32 ? gl.UNSIGNED_INT : gl.UNSIGNED_SHORT;
    // 轨迹点：每点 6 个顶点（两个三角形拼成方块，片元里裁成圆），两种配色预先生成
    const n = h.np, ylo = h.lo[1], yhi = h.hi[1], corners = [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]];
    d.ptN = n * 6;
    d.ptBuf = {};
    for (const mode of ["persona", "height"]) {
      const a = new Float32Array(n * 6 * 8);
      for (let i = 0; i < n; i++) {
        let c;
        if (mode === "persona") c = PERSONA_RGB[h.personas[S.pp[i]]] || FALLBACK_RGB;
        else { const t = Math.min(1, Math.max(0, (S.pts[i * 3 + 1] - ylo) / Math.max(yhi - ylo, 1))); c = [0.2 + 0.75 * t, 0.35 + 0.3 * (1 - Math.abs(t - .5) * 2), 0.95 - 0.8 * t]; }
        for (let k = 0; k < 6; k++) { const o = (i * 6 + k) * 8; a[o] = S.pts[i * 3]; a[o + 1] = S.pts[i * 3 + 1]; a[o + 2] = S.pts[i * 3 + 2]; a[o + 3] = corners[k][0]; a[o + 4] = corners[k][1]; a[o + 5] = c[0]; a[o + 6] = c[1]; a[o + 7] = c[2]; }
      }
      const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, a, gl.STATIC_DRAW); d.ptBuf[mode] = b;
    }
    // anchor / 事件标记
    const A = [], M = [];
    const acol = { 0: [0.1, 0.65, 0.3], 1: [0.55, 0.55, 0.55], 2: [0.9, 0.1, 0.1] };
    for (const a of h.anchors) octa(A, a[1], a[2] + 0.02, a[3], 0.35, 0.7, acol[a[4]]);
    for (const m of h.marks) octa(M, m[1], m[2] + 0.02, m[3], 0.18, 0.4, m[4] === "stuck" ? [1.0, 0.55, 0.0] : [0.8, 0.0, 0.0]);
    d.anN = A.length / 6; d.evN = M.length / 6;
    d.anBuf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, d.anBuf); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(A), gl.STATIC_DRAW);
    d.evBuf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, d.evBuf); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(M), gl.STATIC_DRAW);
    return d;
  }

  function ensureViewer() {
    if (V) return V;
    const box = document.createElement("div"); box.className = "v3box";
    box.innerHTML = '<div class="v3bar"></div><canvas class="v3cv"></canvas><div class="v3msg"></div><div class="v3help muted">左键拖动旋转 · 右键 / Shift+左键平移 · 滚轮缩放 · 几何为碰撞体实面，点和标记被遮挡时不显示；用「剖切高度」可把上层楼板切掉看里面</div>';
    const cv = box.querySelector("canvas");
    const gl = cv.getContext("webgl2", { antialias: true });
    V = { box, cv, gl, S: null, d: null, st: { yaw: -0.8, pitch: 0.7, dist: 50, tgt: [0, 0, 0] }, opt: { pts: true, an: true, ev: true, mode: "persona", clip: 1e9, r: 0.32 }, dirty: false };
    if (!gl) { box.querySelector(".v3msg").textContent = "此浏览器不支持 WebGL2，无法显示 3D 视图。"; return V; }
    V.pm = prog(gl, VS_MESH, FS_MESH); V.pp = prog(gl, VS_PT, FS_PT);
    gl.enable(gl.DEPTH_TEST); gl.clearColor(0.93, 0.94, 0.96, 1);
    let drag = null;
    cv.addEventListener("contextmenu", e => e.preventDefault());
    cv.addEventListener("pointerdown", e => { drag = { x: e.clientX, y: e.clientY, pan: e.button !== 0 || e.shiftKey }; cv.setPointerCapture(e.pointerId); });
    cv.addEventListener("pointerup", () => { drag = null; });
    cv.addEventListener("pointermove", e => {
      if (!drag) return; const dx = e.clientX - drag.x, dy = e.clientY - drag.y; drag.x = e.clientX; drag.y = e.clientY; const st = V.st;
      if (drag.pan) {
        const f = norm([-Math.sin(st.yaw), 0, -Math.cos(st.yaw)]), r = [f[2] * -1, 0, f[0]]; const k = st.dist * 0.0016;
        st.tgt = [st.tgt[0] - r[0] * dx * k + f[0] * dy * k, st.tgt[1], st.tgt[2] - r[2] * dx * k + f[2] * dy * k];
      } else { st.yaw -= dx * 0.008; st.pitch = Math.max(-1.5, Math.min(1.5, st.pitch + dy * 0.008)); }
      draw();
    });
    cv.addEventListener("wheel", e => { e.preventDefault(); V.st.dist = Math.max(2, Math.min(600, V.st.dist * Math.exp(e.deltaY * 0.0012))); draw(); }, { passive: false });
    return V;
  }

  function draw() {
    const v = V; if (!v || !v.gl || !v.d || v.dirty) return; v.dirty = true;
    requestAnimationFrame(() => { v.dirty = false; render(); });
  }

  function render() {
    const { gl, cv, d, S, st, opt } = V; if (!d) return;
    const w = cv.clientWidth, hgt = cv.clientHeight, dpr = window.devicePixelRatio || 1;
    if (cv.width !== Math.round(w * dpr) || cv.height !== Math.round(hgt * dpr)) { cv.width = Math.round(w * dpr); cv.height = Math.round(hgt * dpr); }
    gl.viewport(0, 0, cv.width, cv.height); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    const eye = [st.tgt[0] + st.dist * Math.cos(st.pitch) * Math.sin(st.yaw), st.tgt[1] + st.dist * Math.sin(st.pitch), st.tgt[2] + st.dist * Math.cos(st.pitch) * Math.cos(st.yaw)];
    const vp = mul(persp(0.9, cv.width / cv.height, Math.max(0.05, st.dist * 0.02), 1500), lookAt(eye, st.tgt, [0, 1, 0]));
    const yr = [S.h.lo[1], S.h.hi[1]];
    // 1) 几何（实面，不剔除背面，写深度）
    gl.useProgram(V.pm);
    gl.uniformMatrix4fv(gl.getUniformLocation(V.pm, "uVP"), false, vp); gl.uniform1f(gl.getUniformLocation(V.pm, "uClip"), opt.clip);
    gl.uniform3fv(gl.getUniformLocation(V.pm, "uEye"), eye); gl.uniform2fv(gl.getUniformLocation(V.pm, "uYr"), yr);
    const aPos = gl.getAttribLocation(V.pm, "aPos"), aCol = gl.getAttribLocation(V.pm, "aCol");
    gl.uniform1f(gl.getUniformLocation(V.pm, "uFlat"), 0);
    gl.bindBuffer(gl.ARRAY_BUFFER, d.meshV); gl.enableVertexAttribArray(aPos); gl.vertexAttribPointer(aPos, 3, gl.FLOAT, false, 24, 0);
    gl.disableVertexAttribArray(aCol); gl.vertexAttrib3f(aCol, 0, 0, 0);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, d.meshI);
    gl.enable(gl.POLYGON_OFFSET_FILL); gl.polygonOffset(1, 1);
    gl.drawElements(gl.TRIANGLES, d.meshN, d.idxType, 0);
    gl.disable(gl.POLYGON_OFFSET_FILL);
    // 2) 标记（同样带深度测试）
    gl.uniform1f(gl.getUniformLocation(V.pm, "uFlat"), 1);
    gl.enableVertexAttribArray(aCol);
    for (const [on, buf, n] of [[opt.an, d.anBuf, d.anN], [opt.ev, d.evBuf, d.evN]]) {
      if (!on || !n) continue;
      gl.bindBuffer(gl.ARRAY_BUFFER, buf); gl.vertexAttribPointer(aPos, 3, gl.FLOAT, false, 24, 0); gl.vertexAttribPointer(aCol, 3, gl.FLOAT, false, 24, 12);
      gl.drawArrays(gl.TRIANGLES, 0, n);
    }
    // 3) 轨迹点：贴在表面上的小圆片（深度测试 + 偏移，被上层楼板 / 墙挡住时不可见）
    if (opt.pts && d.ptN) {
      gl.useProgram(V.pp);
      gl.uniformMatrix4fv(gl.getUniformLocation(V.pp, "uVP"), false, vp); gl.uniform1f(gl.getUniformLocation(V.pp, "uClip"), opt.clip);
      gl.uniform1f(gl.getUniformLocation(V.pp, "uR"), opt.r); gl.uniform1f(gl.getUniformLocation(V.pp, "uLift"), 0.05);
      const aC = gl.getAttribLocation(V.pp, "aC"), aK = gl.getAttribLocation(V.pp, "aK"), aC2 = gl.getAttribLocation(V.pp, "aCol");
      gl.bindBuffer(gl.ARRAY_BUFFER, d.ptBuf[opt.mode]);
      gl.enableVertexAttribArray(aC); gl.vertexAttribPointer(aC, 3, gl.FLOAT, false, 32, 0);
      gl.enableVertexAttribArray(aK); gl.vertexAttribPointer(aK, 2, gl.FLOAT, false, 32, 12);
      gl.enableVertexAttribArray(aC2); gl.vertexAttribPointer(aC2, 3, gl.FLOAT, false, 32, 20);
      gl.enable(gl.POLYGON_OFFSET_FILL); gl.polygonOffset(-2, -2);
      gl.drawArrays(gl.TRIANGLES, 0, d.ptN);
      gl.disable(gl.POLYGON_OFFSET_FILL);
    }
  }

  function bar(v) {
    const S = v.S, h = S.h, b = v.box.querySelector(".v3bar");
    const ymin = h.lo[1], ymax = h.hi[1];
    b.innerHTML = '<label><input type="checkbox" data-k="pts" checked> 轨迹点</label>'
      + '<label><input type="checkbox" data-k="an" checked> anchor</label>'
      + '<label><input type="checkbox" data-k="ev" checked> 事件</label>'
      + '<label>配色 <select data-k="mode"><option value="persona">按人格</option><option value="height">按高度</option></select></label>'
      + '<label>点大小 <input type="range" data-k="r" min="0.1" max="0.9" step="0.02" value="0.32"></label>'
      + '<label>剖切高度 <input type="range" data-k="clip" min="' + ymin.toFixed(1) + '" max="' + (ymax + 0.5).toFixed(1) + '" step="0.1" value="' + (ymax + 0.5).toFixed(1) + '"> <span class="v3cl">不剖</span></label>'
      + '<button data-a="top">俯视</button><button data-a="iso">斜视</button><button data-a="side">侧视</button>'
      + '<span class="v3leg"><i style="background:#1a9850"></i>anchor 已到访 <i style="background:#8c8c8c"></i>可达未到访 <i style="background:#e61a1a"></i>不可达 <i style="background:#ff8c00"></i>stuck <i style="background:#cc0000"></i>fell/其它</span>'
      + '<span class="v3per"></span>';
    b.querySelector(".v3per").innerHTML = h.personas.map(p => '<i style="background:rgb(' + (PERSONA_RGB[p] || FALLBACK_RGB).map(x => Math.round(x * 255)).join(',') + ')"></i>' + p).join(" ");
    const jump = document.createElement("div"); jump.className = "v3jump";
    jump.innerHTML = h.anchors.map((a, i) => '<button data-j="' + i + '" class="st' + a[4] + '">' + a[0] + ' y' + a[2].toFixed(1) + '</button>').join("");
    b.appendChild(jump);
    b.oninput = e => {
      const t = e.target, k = t.dataset.k; if (!k) return;
      if (t.type === "checkbox") v.opt[k] = t.checked;
      else if (k === "mode") v.opt.mode = t.value;
      else if (k === "r") v.opt.r = parseFloat(t.value);
      else if (k === "clip") { const c = parseFloat(t.value); v.opt.clip = c >= ymax + 0.4 ? 1e9 : c; b.querySelector(".v3cl").textContent = c >= ymax + 0.4 ? "不剖" : "y ≤ " + c.toFixed(1); }
      draw();
    };
    b.onclick = e => {
      const t = e.target, cx = (h.lo[0] + h.hi[0]) / 2, cz = (h.lo[2] + h.hi[2]) / 2, cy = (h.lo[1] + h.hi[1]) / 2, diag = Math.hypot(h.hi[0] - h.lo[0], h.hi[1] - h.lo[1], h.hi[2] - h.lo[2]);
      if (t.dataset.a) {
        v.st.tgt = [cx, cy, cz]; v.st.dist = diag * 1.1;
        if (t.dataset.a === "top") { v.st.pitch = 1.5; v.st.yaw = 0; v.st.dist = diag * 0.8; } else if (t.dataset.a === "side") { v.st.pitch = 0.08; v.st.yaw = 0.3; } else { v.st.pitch = 0.7; v.st.yaw = -0.8; }
        draw();
      } else if (t.dataset.j !== undefined) { const a = h.anchors[+t.dataset.j]; v.st.tgt = [a[1], a[2], a[3]]; v.st.dist = Math.min(v.st.dist, 22); draw(); }
    };
  }

  window.openView = async function (id) {
    const v = ensureViewer(), slot = document.getElementById("slot-" + id), btn = document.querySelector('[data-v3="' + id + '"]');
    if (v.box.parentElement === slot) { slot.removeChild(v.box); if (btn) btn.textContent = "3D 视图"; v.cur = null; return; }
    if (v.box.parentElement) { const ob = document.querySelector('[data-v3="' + v.cur + '"]'); if (ob) ob.textContent = "3D 视图"; }
    slot.appendChild(v.box); if (btn) btn.textContent = "收起 3D"; v.cur = id;
    const msg = v.box.querySelector(".v3msg"); msg.textContent = "正在解码…";
    try {
      v.S = await decode(id); v.d = build(v.gl, v.S); const h = v.S.h;
      v.opt.clip = 1e9; v.opt.mode = "persona"; v.opt.pts = v.opt.an = v.opt.ev = true; v.opt.r = 0.32;
      v.st.tgt = [(h.lo[0] + h.hi[0]) / 2, (h.lo[1] + h.hi[1]) / 2, (h.lo[2] + h.hi[2]) / 2];
      v.st.dist = Math.hypot(h.hi[0] - h.lo[0], h.hi[1] - h.lo[1], h.hi[2] - h.lo[2]) * 1.1; v.st.yaw = -0.8; v.st.pitch = 0.7;
      bar(v); msg.textContent = h.nt + " 个三角面 · " + h.np + " 个轨迹点（0.15 m 去重）"; draw();
    } catch (err) { msg.textContent = "3D 视图失败：" + err.message; }
  };
})();
