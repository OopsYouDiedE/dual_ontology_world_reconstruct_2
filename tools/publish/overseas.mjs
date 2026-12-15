import { chromium } from 'playwright-core'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { homedir } from 'node:os'
import { pathToFileURL } from 'node:url'
import { parseArgs } from 'node:util'
import { paired } from './platforms.mjs'
import { verify } from './prepare.mjs'

export const accounts = {youtube:'UCik1h9o74NXvLc20R9b6Ssg',instagram:'oopsyoudied88',x:'ggfd769092'}
const directory = join(process.env.LOCALAPPDATA || homedir(),'EastOfBabel','Publisher')
const record = job => createHash('sha256').update([job.id,accounts[job.id],job.config.sha256].join('/')).digest('hex')
const role = (p,r,name) => p.getByRole(r,{name,exact:true})
const button = (p,name) => role(p,'button',name)
const wait = (locator,timeout=60000) => locator.waitFor({state:'visible',timeout})
const timeout = 45*60*1000
const norm = s => s.replace(/\s+/g,'')
export function plan(zh,en) {
  return paired(zh,en).filter(s=>Object.hasOwn(accounts,s.id)).map(s=>({
    ...s, path:verify(s.config), text:[s.headline,s.caption,s.labels.map(t=>'#'+t).join(' ')].join('\n\n')
  }))
}
export function journal(root,job) {
  const file=join(root,record(job)+'.json')
  return {
    existing:()=>existsSync(file),
    read:()=>JSON.parse(readFileSync(file,'utf8')),
    write:(state,url='')=>writeFileSync(file,JSON.stringify({
      key:job.key,account:accounts[job.id],video:job.config.video,sha256:job.config.sha256,
      state,url,time:new Date().toISOString()
    },null,2),{flag:state==='reserved'?'wx':'w'})
  }
}
async function copy(field,text) {
  await field.click()
  await field.press('Control+a')
  await field.press('Backspace')
  await field.page().keyboard.insertText(text)
  const actual=await field.innerText()
  if(norm(actual)!==norm(text)) throw Error('文案回读不一致')
}
async function upload(p,control,job,log) {
  if(new URL(p.url()).origin!==new URL(job.url).origin) throw Error('投稿地址已变化')
  if(verify(job.config)!==job.path) throw Error('文件已变化')
  const [chooser]=await Promise.all([p.waitForEvent('filechooser'),control.click()])
  log.write('reserved')
  await chooser.setFiles(job.path)
}
export async function submit(p,j,log) {
  await p.goto(j.url,{waitUntil:'domcontentloaded',timeout:90000})
  const account=accounts[j.id]
  if(new URL(p.url()).origin!==new URL(j.url).origin) throw Error('请登录目标平台')
  if(j.id==='youtube'){
    await wait(button(p,'上传视频'))
    const u=new URL(p.url())
    if(u.origin!=='https://studio.youtube.com'||u.pathname.split('/')[2]!==account) throw Error('频道不匹配')
    await button(p,'上传视频').click()
    await upload(p,button(p,'选择文件'),j,log)
    const title=p.getByRole('textbox',{name:/添加一个可描述/})
    await wait(title,90000)
    const filename=p.getByText(j.config.video,{exact:true})
    await wait(filename.first())
    await copy(title,j.headline)
    await copy(p.getByRole('textbox',{name:/向观众介绍/}),j.text.slice(j.headline.length+2))
    if(!await role(p,'radio','不，内容不是面向儿童的').isChecked()) throw Error('请核对受众')
    const url=await p.getByRole('link',{name:/^https:\/\/youtube.com\/shorts\//}).getAttribute('href')
    await role(p,'tab','公开范围').click()
    await role(p,'radio','公开').click()
    if(!await role(p,'radio','公开').isChecked()) throw Error('未选中公开')
    log.write('submitting',url)
    await button(p,'发布').click()
    await wait(p.getByRole('dialog',{name:/正在上传视频|视频已发布|正在处理视频/}),90000)
    log.write('submitted',url)
    // Keep the uploading page open. Check the channel's own Shorts listing.
    const studio=await p.context().newPage()
    try {
      await studio.goto(j.url,{waitUntil:'domcontentloaded',timeout:90000})
      await role(studio,'menuitem','内容').click()
      await role(studio,'tab','Shorts').click()
      const id=new URL(url).pathname.split('/').pop()
      const row=studio.getByRole('row').filter({has:studio.locator('a[href*="/video/'+id+'/"]')})
      const deadline=Date.now()+timeout
      while(Date.now()<deadline){
        const state=await row.innerText({timeout:12000}).catch(()=>'')
        if(norm(state).includes(norm(j.headline)) && /(?:^|\s)公开(?:\s|$)/.test(state)) return url
        await new Promise(resolve=>setTimeout(resolve,30000))
        await studio.reload({waitUntil:'domcontentloaded',timeout:90000})
      }
      throw Error('已提交，未核实公开状态')
    } finally {await studio.close()}
  }
  if(j.id==='instagram'){
    await wait(role(p,'link',account+'的头像').first())
    await role(p,'link','帖子').click()
    await upload(p,button(p,'从电脑中选择'),j,log)
    await role(p,'img','选择“裁剪”').click()
    await button(p,'原版 “照片轮廓”图标').click()
    await button(p,'继续').click()
    const edit=role(p,'dialog','编辑')
    await wait(edit)
    if(!await edit.getByRole('switch').isChecked()) throw Error('视频声音未开启')
    await button(edit,'继续').click()
    await wait(p.getByRole('dialog').getByText(account,{exact:true}))
    await copy(role(p,'textbox','添加配文...'),j.text)
    log.write('submitting')
    await button(p,'分享').click()
    await wait(p.getByRole('dialog').getByText(/已分享|分享成功|已发布/).first(),timeout)
    return 'https://www.instagram.com/'+account+'/'
  }
  if(j.id!=='x') throw Error('平台未启用')
  await wait(p.getByRole('navigation').locator('a[href="/'+account+'"]').first())
  const field=role(p,'textbox','帖子文本')
  await wait(field)
  if(await field.innerText().then(t=>t.trim())) throw Error('发现已有稿件')
  await button(p,'添加照片或视频').click()
  await upload(p,role(p,'menuitem','上传'),j,log)
  await copy(field,j.text)
  const media=button(p,'移除媒体')
  await wait(media)
  const send=button(p,'发帖')
  const until=Date.now()+timeout
  while(!await send.isEnabled() && Date.now()<until){
    if(!await media.isVisible() || await p.getByText(/上传失败|无法上传|处理失败/).first().isVisible())
      throw Error('视频附件失效')
    await new Promise(resolve=>setTimeout(resolve,2000))
  }
  if(!await send.isEnabled() || !await media.isVisible() || norm(await field.innerText())!==norm(j.text))
    throw Error('发帖前附件或文案未通过核对')
  log.write('submitting')
  await send.click({timeout:3000})
  await wait(p.getByText(/你的帖子已发送|帖子已发布|已发送你的帖子/).first(),120000)
  return 'https://x.com/'+account
}

async function main(){
  const {values:v}=parseArgs({options:{
    zh:{type:'string'},en:{type:'string'},send:{type:'boolean'},login:{type:'boolean'},manifest:{type:'boolean'}
  }})
  if(Boolean(v.zh)!==Boolean(v.en)) throw Error('请同时提供 --zh 和 --en')
  if(v.manifest && (v.login || v.send)) throw Error('清单导出不能与登录或发送一起执行')
  if(v.login && v.send) throw Error('登录和发送不能同时执行')
  const read=path=>JSON.parse(readFileSync(path,'utf8'))
  const jobs=plan(read(v.zh??new URL('np19.zh.json',import.meta.url)),
                  read(v.en??new URL('np19.en.json',import.meta.url)))
  const root=join(directory,'receipts')
  const handled=read(new URL('overseas-history.json',import.meta.url))
  const tasks=jobs.map(j=>{
    const log=journal(root,j)
    const receipt=log.existing()?log.read():handled.find(r=>r.sha256===j.config.sha256 &&
      r.account===accounts[j.id])
    return {key:j.key,account:accounts[j.id],platform:j.id,language:j.config.language,
      upload:j.url,file:j.path,sha256:j.config.sha256,title:j.headline,body:j.caption,
      tags:j.labels,caption:j.text,state:receipt?.state??'pending',receipt:receipt?.url??null,
      skip:Boolean(receipt)}
  })
  if(v.manifest){
    console.log(JSON.stringify(tasks,null,2))
    return
  }
  const pending=jobs.filter((j,i)=>{
    const task=tasks[i]
    console.log(j.key,task.account,j.config.video,j.headline,task.skip?'已登记，跳过':'待发',task.state,task.receipt??'')
    return !task.skip
  })
  if(!v.login && (!v.send || !pending.length)) return
  mkdirSync(root,{recursive:true})
  const ctx=await chromium.launchPersistentContext(directory,{
    channel:process.env.PUBLISH_BROWSER||'chrome',headless:false,viewport:null,locale:'zh-CN'
  })
  if(v.login){
    console.log('请登录三个账号后关闭浏览器。此模式不会上传。')
    await Promise.all(jobs.slice(0,3).map(async j=>{
      const p=await ctx.newPage()
      await p.goto(new URL(j.url).origin,{waitUntil:'domcontentloaded',timeout:90000})
    }))
    if(ctx.pages().length) await new Promise(resolve=>ctx.once('close',resolve))
    return
  }
  let failed=false
  await Promise.all(Object.keys(accounts).map(async id=>{
    for(const j of pending.filter(job=>job.id===id)){
      const log=journal(root,j)
      try {
        const p=await ctx.newPage()
        const result=await submit(p,j,log)
        log.write('published',result)
        console.log(j.key,'已核实',result)
        await p.close()
      } catch(e) {
        failed=true
        console.error(j.key,e.message.split('\n')[0],'保留该平台页面，核实后再处理。')
        break
      }
    }
  }))
  if(!failed) await ctx.close()
  else {
    process.exitCode=1
    if(ctx.pages().length) await new Promise(resolve=>ctx.once('close',resolve))
  }
}

if(process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) await main()
