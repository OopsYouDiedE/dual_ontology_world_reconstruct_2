import { chromium } from 'playwright-core'
import { pathToFileURL } from 'node:url'
import { join } from 'node:path'
import { homedir } from 'node:os'
import { setTimeout as sleep } from 'node:timers/promises'
import config from './first.json' with {type:'json'}
import { drafts } from './platforms.mjs'
import { verify, prepare, install, adapter } from './prepare.mjs'

const sites = drafts(config)
install()
sites.forEach(adapter)
const video = pathToFileURL(verify(config)).href
const check = process.argv.includes('--check')
const context = await chromium.launchPersistentContext(
  check ? '' : join(process.env.LOCALAPPDATA || homedir(), 'EastOfBabel', 'Publisher'),
  {channel: process.env.PUBLISH_BROWSER || 'chrome', headless: check, offline: check, viewport: null}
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
  const site = sites.find(s => s.id === id)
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
      await prepare(state.page, site, config, state)
      state.done = true
      await update(id, '已选视频并读回文案，请核对上传进度和标签', false)
    } catch (e) {
      await update(id, (state.attached ? '请检查原页，避免重复上传 · ' : '') + e.message.split('\n')[0], !state.attached)
    } finally { state.busy = false }
  } else await update(id, '请重新打开平台', false)
}

try {
  await panel.goto(url)
  await panel.evaluate(data => render(data), {sites, video, name: config.video})
  if (check) {
    await panel.waitForFunction(n => document.querySelectorAll('article').length === n &&
      document.querySelector('video').readyState >= 1, sites.length, {timeout:5000})
    console.log('Offline preview OK', sites.length, await panel.locator('video').evaluate(v => v.duration))
  } else {
    while (!panel.isClosed() && panel.url() === url) {
      const commands = await panel.evaluate(() => queue.splice(0))
      for (const command of commands) handle(...command).catch(console.error)
      await sleep(250)
    }
  }
} finally { await context.close() }
