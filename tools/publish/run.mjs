import { chromium } from 'playwright-core'
import { pathToFileURL } from 'node:url'
import { join } from 'node:path'
import { homedir } from 'node:os'
import { setTimeout as sleep } from 'node:timers/promises'
import zh from './np19.zh.json' with {type:'json'}
import en from './np19.en.json' with {type:'json'}
import { paired } from './platforms.mjs'
import { verify, prepare, install, adapter } from './prepare.mjs'

const sites = paired(zh, en)
install()
sites.forEach(adapter)
const videos = [zh,en].map(c => pathToFileURL(verify(c)).href)
const check = process.argv.includes('--check')
const browser = check && process.env.PUBLISH_BROWSER_EXECUTABLE
  ? {executablePath: process.env.PUBLISH_BROWSER_EXECUTABLE}
  : {channel: process.env.PUBLISH_BROWSER || 'chrome'}
const context = await chromium.launchPersistentContext(
  check ? '' : join(process.env.LOCALAPPDATA || homedir(), 'EastOfBabel', 'Publisher'),
  {...browser, headless: check, offline: check, viewport: null}
)
const panel = context.pages()[0] || await context.newPage()
const url = new URL('./panel.html',import.meta.url).href
const sessions = new Map()
async function update(id, message, allow) {
  if (panel.isClosed() || panel.url() !== url) return
  await panel.evaluate(([id, message, allow]) => {
    const row = document.getElementById(id)
    row.querySelector('span').textContent = message
    row.querySelector('button:last-child').disabled = !allow
  }, [id, message, allow])
}

async function handle(id, action) {
  const site = sites.find(s => s.key === id)
  if (!site) return
  let state = sessions.get(id)
  if (state?.busy) return
  if (action === 'open' && (!state?.page || state.page.isClosed())) {
    state = {busy:true}
    sessions.set(id, state)
    try {
      state.page = await context.newPage()
      await state.page.goto(site.url, {waitUntil:'domcontentloaded', timeout:30000})
      await update(id, '请登录并核对账号', true)
    } catch {
      await update(id, '打开失败，请关闭该平台标签后重试', false)
    } finally { state.busy = false }
  } else if (state?.page && !state.page.isClosed()) {
    if (action === 'open') return state.page.bringToFront()
    if (action !== 'fill' || state.done || state.attached) return
    state.busy = true
    try {
      await update(id, '正在检查投稿页并预填…', false)
      await prepare(state.page, site, site.config, state)
      state.done = true
      await update(id, '已选视频并读回文案，请核对上传进度和标签', false)
    } catch (e) {
      await update(id, (state.attached ? '请检查原页，避免重复上传 · ' : '') + e.message.split('\n')[0], !state.attached)
    } finally { state.busy = false }
  } else await update(id, '请重新打开平台', false)
}

try {
  await panel.goto(url)
  await panel.evaluate(data => render(data), {sites, videos})
  if (check) {
    await panel.waitForFunction(n => document.querySelectorAll('article').length === n &&
      [...document.querySelectorAll('video')].every(v=>v.readyState >= 1), sites.length, {timeout:5000})
    console.log('Offline preview OK', sites.length, await panel.locator('video').evaluateAll(v => v.map(x=>x.duration)))
  } else {
    while (!panel.isClosed() && panel.url() === url) {
      const commands = await panel.evaluate(() => queue.splice(0))
      for (const command of commands) handle(...command).catch(console.error)
      await sleep(250)
    }
  }
} finally { await context.close() }
