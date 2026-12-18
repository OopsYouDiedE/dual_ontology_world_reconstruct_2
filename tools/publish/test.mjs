import { test } from 'node:test'
import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'
import config from './first.json' with {type:'json'}
import zh from './np19.zh.json' with {type:'json'}
import en from './np19.en.json' with {type:'json'}
import { drafts, paired } from './platforms.mjs'
import { verify, prepare, install } from './prepare.mjs'

test('scope and file guard', () => {
  assert.equal(drafts(config).length,7)
  assert.equal(drafts({...config,scope:'global'}).length,3)
  assert.throws(() => verify({...config,sha256:'bad'}))
  assert.throws(() => verify({...config,video:'../Overhead.mp4'}))
})

const forms = {
  bilibili:'<span>上传完成</span><input type=text maxlength=80><div class="ql-editor" contenteditable="true"></div><input placeholder="按回车键Enter创建标签">',
  douyin:'<input placeholder="作品标题"><div class="zone-container editor-kit-container editor editor-comp-publish" contenteditable="true"></div>',
  rednote:'<span class="title"></span><input type=text><div contenteditable="true"></div>',
  weixinchannel:'<input placeholder="填写短标题有机会获得更多流量"><div data-placeholder="添加描述" contenteditable="true"></div>',
  kuaishou:'<div contenteditable="true"></div>',
  youtube:'<ytcp-icon-button id="upload-icon"></ytcp-icon-button><div id="title-textarea"><div id="textbox" contenteditable></div></div><div id="description-textarea"><div id="textbox" contenteditable></div></div>',
  tiktok:'<div class="public-DraftEditor-content" contenteditable="true"></div>',
  instagram:'<svg aria-label="New post"></svg><div role="button" tabindex="0">Next</div><div contenteditable="true" spellcheck="true" role="textbox" tabindex="0" data-lexical-editor="true"></div>',
  x:'<div data-contents="true" contenteditable="true"></div>'
}
test('offline MultiPost forms', async t => {
  install()
  const browser = await chromium.launch(process.env.PUBLISH_BROWSER_EXECUTABLE
    ? {executablePath: process.env.PUBLISH_BROWSER_EXECUTABLE}
    : {channel: process.env.PUBLISH_BROWSER || 'chrome'})
  t.after(() => browser.close())
  const page = await browser.newPage({serviceWorkers:'block',offline:true})
  let html
  await page.route('**/*', route => route.fulfill({contentType:'text/html; charset=utf-8', body:html}))
  const jobs = paired(zh,en)
  assert.equal(new Set(jobs.map(s => s.key)).size,14)
  for (const site of jobs) await t.test(site.key, async () => {
    const config = site.config
    assert.equal(/[一-龥]/.test(site.headline), config.language === 'zh')
    html = `<input type=file hidden accept="video/*" onchange="uploads++">
      ${forms[site.id]}
      <div class="original-input-wrp"><input type=checkbox class="ant-checkbox-input"></div>
      <button>发布</button><button>发表</button><button>Post</button><button>Share</button>
      <span class="submit-add">投稿</span>
      <script>
      var posted=false,uploads=0
      document.onclick=e=>{if(e.target.matches('button,.submit-add,input[type=checkbox]'))posted=true}
      document.onpaste=e=>{e.target.textContent+=e.clipboardData.getData('text/plain')}
      const later=window.setTimeout
      window.setTimeout=(fn,ms)=>later(fn,ms>=10000?2000:5)
      </script>`
    await page.goto(site.url)
    const state = {}
    await prepare(page,site,config,state)
    await assert.rejects(prepare(page,site,config,state),/本页已尝试/)
    assert.deepEqual(await page.evaluate(() => [posted,uploads,document.querySelector('input').files[0].size]), [false,1,(await import('node:fs')).statSync(verify(config)).size])
    const text = await page.evaluate(() => document.body.innerText + [...document.querySelectorAll('input')].map(e=>e.value).join(' '))
    assert.ok(text.includes(site.headline), text)
    assert.ok(text.includes(site.caption.split('\n')[0]), text)
  })
  await page.goto('https://example.org/')
  await assert.rejects(prepare(page,drafts(config)[0],config,{}), /请登录/)
})
