/* Stable edition/page seeds: impressions differ across leaves, not on every reload. */
(() => {
  "use strict";
  const ns = "http://www.w3.org/2000/svg";
  const node = (tag, attrs, parent) => {
    const el = document.createElementNS(ns, tag);
    for (const [key, value] of Object.entries(attrs)) el.setAttribute(key, value);
    parent.append(el);
    return el;
  };
  const hash = (text) => {
    let n = 2166136261;
    for (let i = 0; i < text.length; i++) n = Math.imul(n ^ text.charCodeAt(i), 16777619);
    return n >>> 0;
  };
  const editions = document.querySelector('#press-fresh-paper');
  if (!editions) return;
  const defs = node("defs", {}, node("svg", {
    class: "press-ink-defs", width: 0, height: 0, "aria-hidden": "true", focusable: "false",
    style: "position:absolute;pointer-events:none"
  }, document.body));
  const file = decodeURIComponent(location.pathname).split("/").slice(-2).join("/");
  // The type specimen has one comparison strip. Leave its font switchers and proofs alone.
  const specimen = editions.hasAttribute("data-ink-specimen");
  const pageSelector = ".sheet,.sheet-blueprint,.folio,.newspaper-page,.page";
  const pages = document.querySelectorAll(specimen ? ".ink-comparison .sheet" : pageSelector);
  // Frequencies are in CSS pixels, independent of the length and orientation of
  // the line. A wide headline must not stretch a defect across multiple letters.
  const stockGain = {
    illustrated: .57, fine: .64, technical: .70, official: .78,
    restricted: .86, trade: .94, industrial: 1.02, newsprint: 1.10, evening: 1.16
  };
  const sizeGain = {large: 1, head: .64, sub: .36, small: .29};
  const headings = '[data-ink-role="display"],h1,h2,h3,h4,h5,h6,[role="heading"],.v-head,.mast-en,.banner-kicker,.banner-deck,[class*="-title"],[class*="-head"],.headline,.title';
  const curve = [0,0,0,0,0,0,.002,.005,.012,.033,.095,.32,.85,1,1,1,1];
  const makeFilter = (id, seed, weight) => {
    const f = node("filter", {id, x:"-8%", y:"-15%", width:"116%", height:"130%",
      "color-interpolation-filters":"sRGB"}, defs);
    // Paper tooth breaks up solid strokes. Broader variations of pressure
    // affect the chance of a void, rather than painting white on the page.
    const grain = (result, baseFrequency, salt) => node("feTurbulence", {
      type:"fractalNoise", baseFrequency, numOctaves:2,
      seed: (hash(seed + salt) % 65521) + 1, result
    }, f);
    grain("fiber", ".52 .71", "fiber");
    grain("pressure", ".035 .068", "pressure");
    node("feComposite", {in:"fiber", in2:"pressure", operator:"arithmetic",
      k2:.63, k3:.37, result:"field"}, f);
    // Keep most of the ink, with a steep tail for occasional open paper.
    const loss = node("feComponentTransfer", {in:"field", result:"loss"}, f);
    node("feFuncA", {type:"table", tableValues:curve.map(x => Math.min(1,x*weight)).join(" ")}, loss);
    // Local under-pressure can take a few adjacent millimetres out of a
    // solid. Retain a ragged grain inside the weak spot and spare small type.
    node("feComposite", {in:"pressure", in2:"fiber", operator:"arithmetic",
      k2:.83, k3:.17, result:"dry"}, f);
    const patches = node("feComponentTransfer", {in:"dry", result:"patches"}, f);
    const patchCurve = [0,0,0,0,0,0,0,0,0,0,.014,.28,.92,1,1,1,1];
    node("feFuncA", {type:"table", tableValues:patchCurve.map(x => Math.min(1,x*weight*weight)).join(" ")}, patches);
    node("feComposite", {in:"patches", in2:"loss", operator:"over", result:"voids"}, f);
    node("feDisplacementMap", {in:"SourceGraphic", in2:"fiber",
      xChannelSelector:"R", yChannelSelector:"G", scale:1.95*weight, result:"edge"}, f);
    // Preserve a fraction of the original stroke where fine serifs would break.
    node("feComposite", {in:"edge", in2:"SourceGraphic", operator:"arithmetic",
      k2:.70, k3:.30, result:"impression"}, f);
    node("feComposite", {in:"impression", in2:"voids", operator:"out"}, f);
  };
  // A periodic opacity map shared by all rules of one stock. Three scales
  // create dry islands, broken edges and pinholes. No bitmap of the page.
  const maps = new Map();
  const ruleMap = gain => {
    if (maps.has(gain)) return maps.get(gain);
    const canvas = document.createElement("canvas");
    const side = canvas.width = canvas.height = 768;
    const ctx = canvas.getContext("2d");
    if (!ctx) return "linear-gradient(black,black)";
    const pixels = ctx.createImageData(side, side);
    let state = 17523;
    const random = () => ((state = Math.imul(state,1664525)+1013904223 >>> 0) / 4294967296);
    const field = (dx,dy) => {
      const w = side/dx, h = side/dy;
      const values = Float32Array.from({length:w*h}, random);
      const at = (i,j) => values[(j%h)*w + i%w];
      return (x,y) => {
        const i = Math.floor(x/dx), j = Math.floor(y/dy);
        const u = x/dx-i, v = y/dy-j;
        return (at(i,j)*(1-u)+at(i+1,j)*u)*(1-v) + (at(i,j+1)*(1-u)+at(i+1,j+1)*u)*v;
      };
    };
    const broad = field(24,16), rough = field(6,4);
    for (let y=0; y<side; y++) for (let x=0; x<side; x++) {
      const tooth = random();
      const dry = .65*broad(x,y) + .21*rough(x,y) + .14*tooth;
      const loss = Math.max(0,(dry-.685)*7*gain*gain,(tooth-.92)*9*gain);
      pixels.data[(y*side+x)*4+3] = 255*(1-loss);
    }
    ctx.putImageData(pixels,0,0);
    const url = 'url("' + canvas.toDataURL() + '")';
    maps.set(gain,url);
    return url;
  };
  const canMask = CSS.supports("mask-composite", "add");
  const ruled = el => {
    if (el.closest("[data-ink-exclude],svg,.sheet-blueprint") || el.matches("img,canvas,button")) return false;
    const style = getComputedStyle(el);
    if (!["block","flex","grid","flow-root","inline-block","inline-flex","table-cell","table"].includes(style.display) ||
        style.maskImage !== "none" || style.boxShadow !== "none" || style.borderImageSource !== "none") return false;
    if (el.matches(":empty") && (el.matches("hr,[class*=rule],[class*=-line]") ||
        Math.min(el.offsetWidth,el.offsetHeight)<=6) && style.backgroundColor !== "rgba(0, 0, 0, 0)") return true;
    if (!["Top","Bottom","Left","Right"].some(side =>
      ["solid","double","dashed","dotted"].includes(style["border"+side+"Style"]) &&
      parseFloat(style["border"+side+"Width"]) > 0)) return false;
    return el.matches(":empty") || (el.scrollWidth <= el.clientWidth+1 && el.scrollHeight <= el.clientHeight+1);
  };
  for (const [i, page] of [...pages].entries()) {
    if (page.closest(".sheet-blueprint")) continue;
    // Compare stocks at exactly the same grain positions in the specimen.
    const stock = specimen ? page.dataset.stock : editions.dataset.stock;
    const seed = hash(file + (editions.dataset.issue || "") + "|" + (specimen ? 0 : i));
    const seen = new Set();
    const filterFor = (group, size) => {
      const id = `press-ink-${i}-${size}-${group}`;
      if (!seen.has(id)) {
        makeFilter(id, seed + "|" + size + "|" + group, (stockGain[stock] ?? 1) * sizeGain[size]);
        seen.add(id);
      }
      return id;
    };
    const walker = document.createTreeWalker(page, NodeFilter.SHOW_TEXT);
    // Read all computed styles before changing the DOM. Body copy, fine
    // figures and reversed type keep their original outlines and spacing.
    const runs = [];
    for (let text = walker.nextNode(); text; text = walker.nextNode()) {
      const el = text.parentElement;
      if (!text.data.trim() || !el || el.closest("svg,script,style,textarea,button,rt,.press-ink-run,[data-ink-exclude]")) continue;
      if (el.closest(pageSelector) !== page) continue;
      const style = getComputedStyle(el);
      const px = parseFloat(style.fontSize);
      if (!el.closest(headings) && (px < 18 || el.matches(".fit.prose"))) continue;
      const channels = style.color.match(/[\d.]+/g)?.slice(0, 3).map(Number) || [];
      if (channels.length === 3 && Math.min(...channels) > 165) continue;
      const size = px >= 56 ? "large" : px >= 28 ? "head" : px >= 18 ? "sub" : "small";
      runs.push({text, size, group:runs.length % 8});
    }
    const rules = canMask ? [page, ...page.querySelectorAll("*")].filter(el =>
      el.closest(pageSelector) === page && ruled(el)) : [];
    if (rules.length) {
      page.style.setProperty("--press-rule-map", ruleMap(stockGain[stock] ?? 1));
      rules.forEach((el, j) => {
        const offset = hash(seed + "|rule|" + j);
        el.style.setProperty("--press-rule-offset", (offset % 384) + "px " + ((offset >>> 16) % 384) + "px");
        el.classList.add("press-ink-rule");
        if (el.matches(":empty") && Math.min(el.offsetWidth,el.offsetHeight)<=6)
          el.classList.add("press-ink-stroke");
      });
    }
    for (const {text, size, group} of runs) {
      const id = filterFor(group, size);
      const run = document.createElement("span");
      run.className = "press-ink-run";
      run.style.setProperty("--press-ink-filter", 'url("#' + id + '")');
      text.before(run);
      run.append(text);
    }
  }
  // Separate, explicit reading mode; it never restyles the archived sheet.
  const leaves = [...pages].filter(p => !p.matches(".sheet-blueprint") && !p.parentElement.closest(".sheet,.folio,.newspaper-page,.page"));
  const en = document.documentElement.lang.toLowerCase().startsWith("en");
  if (!specimen && leaves.length && typeof HTMLDialogElement !== "undefined") {
    const create = (tag, cl, content) => {
      const el = document.createElement(tag);
      if (cl) el.className = cl;
      if (content) el.textContent = content;
      return el;
    };
    const use = create("button","press-read-toggle",en ? "Read larger text" : "放大正文");
    const dialog = create("dialog","press-accessible-reader");
    dialog.setAttribute("aria-label",en ? "Newspaper reading view" : "报刊正文阅读");
    const nav = create("nav");
    const prev = create("button","",en ? "Previous page" : "上一版");
    const next = create("button","",en ? "Next page" : "下一版");
    const close = create("button","",en ? "Close" : "关闭");
    const count = create("span");
    count.setAttribute("aria-live","polite");
    const article = create("article");
    article.tabIndex = 0;
    nav.append(prev,next,count,close);
    dialog.append(nav,article);
    document.body.append(use,dialog);
    let index=0;
    const show = () => {
      count.textContent = `${index+1} / ${leaves.length}`;
      prev.disabled = index === 0;
      next.disabled = index === leaves.length-1;
      const plain = leaves[index].innerText.replace(/[\n\t ]*\n(?:[\t ]*\n){2,}/g,"\n\n").trim();
      article.textContent = leaves[index].dataset.reading || plain;
      dialog.scrollTop = 0;
    };
    prev.onclick = () => { if (index>0) {index--; show();} };
    next.onclick = () => { if (index<leaves.length-1) {index++; show();} };
    close.onclick = () => dialog.close();
    use.onclick = () => { show(); dialog.showModal(); close.focus(); };
  }
  document.documentElement.dataset.pressInk = "ready";
})();
