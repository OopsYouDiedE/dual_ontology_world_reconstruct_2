// Run with Node, playwright-core and Chrome. Does not require a local server.
const {chromium} = require("playwright-core");
const {pathToFileURL} = require("node:url");
const path = require("node:path");
const fs = require("node:fs");
const assert = require("node:assert/strict");
const dir = path.resolve(__dirname,"../../../../assets/newspaper/proofs");
const url = pathToFileURL(path.join(__dirname,"index.html")).href;
const ids = Array.from({length:39},(_,i)=>i===38?"SP-01":"NP-"+String(i+1).padStart(2,"0"));
const output = [];
const only = process.argv.find(s=>s.startsWith("--only="))?.slice(7);
if(only)assert(ids.includes(only));
const checkOnly = process.argv.includes("--check");

// Inspect the actual rendered type, including any system substitutions for single glyphs.
async function checkFonts(client) {
  const {root} = await client.send("DOM.getDocument");
  const {nodeIds} = await client.send("DOM.querySelectorAll",{
    nodeId:root.nodeId,selector:".sheet .press-ink-run, .sheet .prose"
  });
  await Promise.all(nodeIds.map(async nodeId=>{
    const {fonts} = await client.send("CSS.getPlatformFontsForNode",{nodeId});
    for(const f of fonts)assert(f.isCustomFont && f.familyName.startsWith("Press"),JSON.stringify(f));
    assert(fonts.length<=1,JSON.stringify(fonts));
  }));
}

async function saveSheet(page,sheet,file) {
  const png=await sheet.screenshot({scale:"device"});
  const data=await page.evaluate(async base64=>{
    const img=new Image();
    img.src="data:image/png;base64,"+base64;
    await img.decode();
    const canvas=document.createElement("canvas");
    canvas.width=1800;
    canvas.height=Math.round(img.height*1800/img.width);
    canvas.getContext("2d").drawImage(img,0,0,canvas.width,canvas.height);
    return canvas.toDataURL("image/webp",.935);
  },png.toString("base64"));
  assert(data.startsWith("data:image/webp;base64,"));
  fs.writeFileSync(path.join(dir,file),Buffer.from(data.split(",")[1],"base64"));
}

// A complete newspaper is typeset once in its archive. Capture the four printed
// sheets directly, including their local fonts, page rules and accessible text.
async function travelIssue(page,id) {
  const meta=await page.evaluate(id=>{
    const {name,date,issue,theme}=editions[id];
    return {id,name,date,issue,theme};
  },id);
  await page.goto(await page.locator("iframe").evaluate(el=>el.src));
  await page.locator('html[data-press-ink="ready"]').waitFor({state:"attached"});
  await page.addStyleTag({content:".press-read-toggle{display:none!important}"});
  const sheets=page.locator("section.sheet");
  assert.equal(await sheets.count(),4);
  const records=[];
  for(let i=0;i<4;i++){
    const sheet=sheets.nth(i);
    const info=await sheet.evaluate(async el=>{
      await el.ownerDocument.fonts.ready;
      await Promise.all([...el.querySelectorAll("img")].map(im=>im.decode()));
      const inner=el.querySelector(".sheet-inner");
      const {width,height}=el.getBoundingClientRect();
      const tables=[...el.querySelectorAll(".schedule table")];
      const boxes=[inner,...inner.querySelectorAll("article,p,h2,h3,td,th,tr,table,footer")];
      return {tables:tables.length,vertical:tables.every(t=>{
          const cells=t.querySelectorAll("td,th");
          return t.offsetHeight>t.offsetWidth && [...cells].every(c=>getComputedStyle(c).writingMode==="vertical-rl");
        }),reading:el.dataset.reading,height:Math.round(1000*height/width),
        overflow:Math.max(...boxes.map(b=>Math.max(b.scrollHeight-b.clientHeight,b.scrollWidth-b.clientWidth))),
        ink:!!el.querySelector(".press-ink-run")};
    });
    assert(info.vertical && info.tables===[1,3,3,1][i], "NP-19 table layout "+(i+1));
    assert(info.overflow<=1 && info.ink && info.reading.length>400, "NP-19 sheet "+(i+1)+" overflow "+info.overflow);
    const file=i?"np_19_"+(i+1)+".webp":"np_19.webp";
    if(!checkOnly && (!only||id===only))await saveSheet(page,sheet,file);
    records.push({file,reading:info.reading,height:info.height});
  }
  assert(records[0].reading.includes("鐵道與山水遊覽報"));
  assert(records[0].reading.includes("十圓可遊西湖否"));
  const groups=await sheets.first().locator("#wire > span").allTextContents();
  assert.deepEqual(groups,["〇一三二","一一七〇","〇〇一三","三九五四"]);
  assert(records[0].reading.replace(/\s/g,"").includes(groups.join("")));

  assert(records[3].reading.includes("六圓五角八分"));
  const copy=records.map(r=>r.reading).join("\n");
  const clock=/([01][0-9]|2[0-3])時[0-5][0-9]分/g;
  assert.equal(copy.match(clock)?.length,26,"NP-19 train and boat times");
  assert(!/[0-9０-９]/.test(copy.replace(clock,"")),"NP-19 non-clock numerals must be Chinese");
  return {...meta,...records[0],status:"旅行周报",continuations:records.slice(1)};
}

async function worker(browser,queue) {
  const page=await browser.newPage({viewport:{width:1120,height:2440},deviceScaleFactor:checkOnly?1:1.8});
  const client=await page.context().newCDPSession(page);
  await client.send("DOM.enable");
  await client.send("CSS.enable");
  const errors=[];
  page.on("pageerror",e=>errors.push(e.message));
  page.on("requestfailed",r=>errors.push(r.url()));
  await page.route(/^https?:/,route=>route.abort());
  while(queue.length){
    const id=queue.shift();
    await page.goto(url+"?id="+id);
    if(id==="NP-19"){
      output[ids.indexOf(id)]=await travelIssue(page,id);
      assert.deepEqual(errors,[]);
      continue;
    }
    await page.waitForSelector('html[data-press-ink="ready"]',{timeout:12000});
    const info=await page.evaluate(async()=>{
      await document.fonts.ready;
      await Promise.all(Array.from(document.images,img=>img.decode()));
      const sheet=document.querySelector(".sheet");
      const id=document.querySelector("#press").value;
      const {name,date,issue,theme}=editions[id];
      const problems=[];
      for(const e of sheet.querySelectorAll("div,b,i")){
        const style=getComputedStyle(e);
        if(e.scrollWidth>e.clientWidth+1||e.scrollHeight>e.clientHeight+1)
          problems.push("overflow "+e.textContent.slice(0,8));
        if(e.matches(".fit")&&(!e.textContent||parseFloat(style.fontSize)<8))problems.push("bad body");
        if(e.matches("[data-ink-role]")&&e.textContent.trim()&&!e.querySelector(".press-ink-run"))
          problems.push("uninked "+e.textContent.slice(0,8));
        if(["Top","Bottom","Left","Right"].some(side=>parseFloat(style["border"+side+"Width"])>0)
            &&style.maskImage==="none")problems.push("rule "+e.className);
      }
      return {id,name,date,issue,theme,reading:sheet.dataset.reading,height:sheet.offsetHeight,
        status:document.querySelector("#state").textContent.split("　｜　")[0],problems};
    });
    const {problems,...record}=info;
    assert.equal(record.id,id);
    if(errors.length||problems.length)throw Error(id+" "+[...errors,...problems].join(", "));
    await checkFonts(client);
    record.file=id.toLowerCase().replace("-","_")+".webp";
    if(!checkOnly && (!only||id===only)){
      await saveSheet(page,page.locator(".sheet"),record.file);
    }
    output[ids.indexOf(id)]=record;
  }
}
(async()=>{
  const browser=await chromium.launch({headless:true,
    ...(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{channel:"chrome"}),
    args:["--disable-gpu","--disable-background-networking"]});
  try{
    const queue=ids.slice();
    await Promise.all([worker(browser,queue),worker(browser,queue)]);
    if(!checkOnly)fs.writeFileSync(path.join(dir,"index.json"),JSON.stringify(output,null,2)+"\n");
    console.log("Validated",output.length,"editions in",browser.version());
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
