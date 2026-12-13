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
  const pages = document.querySelectorAll(specimen ? ".ink-comparison.sheet" :
    ".sheet,.sheet-blueprint,.folio,.newspaper-page,.page");
  const seen = new Set();
  const stock = editions.dataset.stock;
  const paperFactor = ["official", "illustrated", "fine"].includes(stock) ? .89 : 1;
  for (const [i, page] of [...pages].entries()) {
    if (page.matches(".sheet-blueprint") || page.closest(".sheet-blueprint")) continue;
    const seed = hash(file + "|" + i);
    const filterFor = (group, prominent, plate = "") => {
      const id = "press-ink-" + i + "-" + (prominent ? "d" : "t") + group + plate;
      if (seen.has(id)) return id;
      seen.add(id);
      const s = hash(seed + "|" + group + "|" + prominent);
      const rand = (shift) => ((hash(String(s ^ shift)) >>> 8) / 16777215);
      const f = node("filter", {id, x:"-12%", y:"-12%", width:"124%", height:"124%",
        "color-interpolation-filters":"sRGB"}, defs);
      if (!prominent) {
        // Small text is not a distressed display face. Retain the original
        // silhouette and ink density so a thin serif remains legible.
        node("feOffset", {in:"SourceGraphic",dx:"0",dy:"0"},f);
        return id;
      }
      // A plate has mostly solid ink. Pinholes are sparse, clustered in a
      // few localized pressure zones, and leave neighboring strokes alone.
      // The first four masks are explicitly placed for 帝 / 國 / 官 / 報.
      const zones = {
        a:[[29,39,8,13],[58,13,7,9],[67,47,9,4]],
        b:[[22,72,6,12],[72,23,8,5]],
        c:[[56,15,6,8],[28,34,7,5]],
        d:[[37,42,7,12],[72,60,8,8]]
      };
      const centers = zones[plate] || [[24+rand(24)*45,22+rand(23)*52,7,11],
        [22+rand(27)*54,20+rand(28)*55,8,8]];
      let state = s || 1;
      const next = () => {
        state ^= state << 13; state ^= state >>> 17; state ^= state << 5;
        return (state >>> 0) / 4294967296;
      };
      let pores = "";
      for (const [x,y,rx,ry] of centers) {
        const count = plate ? 65 : 22;
        for (let n=0;n<count;n++) {
          const angle=next()*Math.PI*2, dist=Math.sqrt(next());
          const cx=x+Math.cos(angle)*dist*rx, cy=y+Math.sin(angle)*dist*ry;
          const radius=(.14+Math.pow(next(),2.8)*(plate?1.18:.68))*paperFactor;
          const ry2=radius*(.42+.65*next());
          pores += `<path opacity="${(.74+next()*.26).toFixed(2)}" d="M ${(cx-radius).toFixed(2)} ${cy.toFixed(2)} q ${radius.toFixed(2)} ${(-ry2*1.6).toFixed(2)} ${(radius*1.8).toFixed(2)} ${(-ry2*.23).toFixed(2)} q ${(-radius*.38).toFixed(2)} ${(ry2*1.2).toFixed(2)} ${(-radius*1.8).toFixed(2)} ${(ry2*.23).toFixed(2)} Z"/>`;
        }
      }
      const pattern = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" preserveAspectRatio="none">${pores}</svg>`;
      node("feImage",{href:"data:image/svg+xml,"+encodeURIComponent(pattern),preserveAspectRatio:"none",result:"pinholes"},f);
      node("feMorphology",{in:"SourceAlpha",operator:"erode",radius:plate?".95":".62",result:"core"},f);
      node("feComposite",{in:"pinholes",in2:"core",operator:"in",result:"internalLoss"},f);
      node("feComposite",{in:"SourceAlpha",in2:"core",operator:"out",result:"rim"},f);
      node("feComposite",{in:"pinholes",in2:"rim",operator:"in",result:"edgeLoss"},f);
      node("feComposite",{in:"internalLoss",in2:"edgeLoss",operator:"over",result:"inkLoss"},f);
      node("feComposite",{in:"SourceGraphic",in2:"inkLoss",operator:"out"},f);
      return id;
    };
    const walker = document.createTreeWalker(page, NodeFilter.SHOW_TEXT);
    const jobs = [];
    for (let text = walker.nextNode(); text; text = walker.nextNode()) {
      const el = text.parentElement;
      if (!text.data.trim() || !el || el.closest("svg,script,style,textarea,rt,.press-ink-run,[data-ink-exclude]")) continue;
      if (el.closest(".sheet,.sheet-blueprint,.folio,.newspaper-page,.page") !== page) continue;
      if (!el.closest("h1,h2,h3,h4,h5,h6,p,td,th,caption,li,figcaption,.cover-title,.gazette-legal .tiers-4,[class*='mast'],[class*='headline'],[class*='title']")) continue;
      jobs.push(text);
    }
    for (const [j, text] of jobs.entries()) {
      const el = text.parentElement;
      // Avoid effects on white knockouts: missing ink there should not knock out the paper.
      const color = getComputedStyle(el).color;
      const channels = color.match(/[\d.]+/g)?.slice(0, 3).map(Number) || [];
      if (channels.length === 3 && Math.min(...channels) > 165) continue;
      const prominent = parseFloat(getComputedStyle(el).fontSize) >= 23;
      const plate = ({帝:"a",國:"b",官:"c",報:"d"})[text.data.trim()] || "";
      const id = filterFor(hash(seed + ":" + j) % 8, prominent, el.closest(".gazette-cover .cover-title") ? plate : "");
      const run = document.createElement("span");
      run.className = "press-ink-run";
      run.style.setProperty("--press-ink-filter", `url("#${id}")`);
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
      article.textContent = plain;
      dialog.scrollTop = 0;
    };
    prev.onclick = () => { if (index>0) {index--; show();} };
    next.onclick = () => { if (index<leaves.length-1) {index++; show();} };
    close.onclick = () => dialog.close();
    use.onclick = () => { show(); dialog.showModal(); close.focus(); };
  }
  document.documentElement.dataset.pressInk = "ready";
})();
