import { test } from 'node:test'
import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'
import { mkdtempSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { accounts, journal, plan, submit } from './overseas.mjs'
import zh from './np19.zh.json' with {type:'json'}
import en from './np19.en.json' with {type:'json'}

const jobs=plan(zh,en)
test('paired jobs and exclusive reservations',()=>{
  assert.equal(jobs.length,6)
  assert.throws(()=>plan(en,zh))
  const root=mkdtempSync(join(tmpdir(),'receipts-'))
  for(const j of jobs){
    const entry=journal(root,j)
    assert.ok(!entry.existing())
    entry.write('reserved')
    assert.throws(()=>entry.write('reserved'),/EEXIST/)
    entry.write('published')
    assert.ok(journal(root,{...j,headline:'edited'}).existing())
  }
})
const forms={
  instagram:'<a href="/oopsyoudied88/" aria-label="oopsyoudied88的头像"></a><a href="#">帖子</a><button onclick="pick.click()">从电脑中选择</button><img alt="选择“裁剪”" width="30" height="30"><button>原版 “照片轮廓”图标</button><dialog open aria-label="编辑"><button>继续</button><input type=checkbox role=switch checked><span>oopsyoudied88</span><div role=textbox aria-label="添加配文..." contenteditable></div><button onclick="done(this)">分享</button></dialog>',
  x:'<nav><a href="/ggfd769092">个人资料</a></nav><div role=textbox aria-label="帖子文本" contenteditable></div><button>添加照片或视频</button><button role=menuitem onclick="pick.click()">上传</button><button>移除媒体</button><button onclick="done(this)">发帖</button>',
  youtube:'<button>上传视频</button><button onclick="pick.click()">选择文件</button><div role=textbox aria-label="添加一个可描述" contenteditable>default</div><div role=textbox aria-label="向观众介绍" contenteditable></div><input type=radio checked aria-label="不，内容不是面向儿童的"><a href="https://youtube.com/shorts/test">https://youtube.com/shorts/test</a><button role=tab>公开范围</button><input type=radio aria-label="公开"><button onclick="done(this)">发布</button>'
}
test('offline browser submissions, account mismatch and caption checks',async t=>{
  const b=await chromium.launch(process.env.PUBLISH_BROWSER_EXECUTABLE
    ? {executablePath: process.env.PUBLISH_BROWSER_EXECUTABLE}
    : {channel: process.env.PUBLISH_BROWSER || 'chrome'})
  t.after(()=>b.close())
  const ctx=await b.newContext({offline:true,serviceWorkers:'block'})
  const p=await ctx.newPage()
  p.setDefaultTimeout(3500)
  const root=mkdtempSync(join(tmpdir(),'receipts-'))
  let job
  await p.route('**/*',r=>{
    return r.fulfill({contentType:'text/html; charset=utf-8',body:
      '<style>div,a{display:block;min-height:22px;min-width:80px}</style><input hidden type=file id=pick><span>'+job.config.video+'</span>'+forms[job.id]+
      '<script>function done(el){el.insertAdjacentHTML("afterend","<span>已分享 你的帖子已发送</span>");el.disabled=true;document.body.dataset.sent=pick.files[0].name;}</script><dialog open aria-label="视频已发布" style="left:90%">OK</dialog>'})
  })
  job={...jobs[0],url:jobs[0].url+'channel/wrong'}
  await assert.rejects(submit(p,job,journal(root,job)),/频道不匹配/)

  for(const j of jobs) await t.test(j.key,async()=>{
    job=j.id==='youtube'?{...j,url:j.url+'channel/'+accounts.youtube}:j
    const log=journal(root,j)
    // Stop at submission acknowledgement. No live Studio polling in offline tests.
    await submit(p,job,{write:(state,url)=>{
      log.write(state,url)
      if(state==='submitted') throw Error('offline acknowledgement')
    }}).catch(e=>{if(j.id!=='youtube'||e.message!=='offline acknowledgement')throw e})
    assert.equal(await p.locator('body').getAttribute('data-sent'),j.config.video)
    assert.ok((await p.getByRole('textbox').allInnerTexts()).join('').replace(/\s/g,'').includes(j.text.replace(/\s/g,'')))
    assert.ok(log.existing())
  })
})
