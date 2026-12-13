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
      const png=await page.locator(".sheet").screenshot({scale:"device"});
      const data=await page.evaluate(async base64=>{
        const img=new Image();
        img.src="data:image/png;base64,"+base64;
        await img.decode();
        const canvas=document.createElement("canvas");
        canvas.width=img.width;
        canvas.height=img.height;
        canvas.getContext("2d").drawImage(img,0,0);
        return canvas.toDataURL("image/webp",.935);
      },png.toString("base64"));
      assert(data.startsWith("data:image/webp;base64,"));
      fs.writeFileSync(path.join(dir,record.file),Buffer.from(data.split(",")[1],"base64"));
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
