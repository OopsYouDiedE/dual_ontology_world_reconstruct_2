/* Run at project root with Node + Playwright. Routes are in-process only. */
const {chromium}=require('playwright'),path=require('node:path'),assert=require('node:assert/strict')
const fs=require('node:fs')
;(async()=>{
for(const dir of ['artifacts/figure_fit/review','docs/design/character_fit'])fs.mkdirSync(dir,{recursive:true})
const browser=await chromium.launch({executablePath:process.env.CHROME_PATH,headless:true,args:['--disable-gpu']})
try{
const page=await browser.newPage()
page.on('pageerror',e=>{throw e})
page.setDefaultTimeout(300000)
page.on('console',m=>console.log(m.text()))
await page.setViewportSize({width:1600,height:1000})
const base=path.resolve('docs/design/character_fit')
await page.route('http://review.local/**',route=>{
  const rel=decodeURIComponent(new URL(route.request().url()).pathname).slice(1)
  if(rel==='favicon.ico') return route.fulfill({status:204})
  const file=path.resolve(base,rel)
  return file.startsWith(base+path.sep)?route.fulfill({path:file}):route.abort()
})
await page.goto('http://review.local/review.html?book')
await page.waitForFunction(()=>document.documentElement.dataset.ready==='book'||document.querySelector('#load').textContent.includes('未能'))
assert.equal(await page.locator('#load').isHidden(),true,await page.locator('#load').textContent())
await page.emulateMedia({media:'print'})
const results=await page.evaluate(()=>[...document.querySelectorAll('.page')].map(el=>[el.id,el.scrollWidth,el.scrollHeight]))
console.log(results.filter(([id,w,h])=>w>1600||h>1000))
assert.equal(results.length,36)
assert.deepEqual(results.filter(([id,w,h])=>w>1600||h>1000),[])
await page.evaluate(async()=>{for(const c of document.querySelectorAll('canvas')){const im=new Image();im.src=c.toDataURL('image/jpeg',.946);await im.decode();c.replaceWith(im)}})
await page.pdf({path:'docs/design/character_fit/CharacterReview.pdf',printBackground:true,preferCSSPageSize:true,outline:true})
for(const id of ['cast','actions','detective-layers','detective-pose','quer-pose','faces','summary','lucian-turn','eyes','ears','down45','seams','training','hip']){
 await page.locator('#sheet-'+id).screenshot({path:'artifacts/figure_fit/review/'+id+'.png'})
}
console.log('proof done',results.length)
}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
