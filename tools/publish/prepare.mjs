import { createHash } from 'node:crypto'
import { readFileSync, realpathSync, existsSync } from 'node:fs'
import { join, basename, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import { stripTypeScriptTypes } from 'node:module'
import { execFileSync } from 'node:child_process'
import { revision } from './platforms.mjs'

export function verify({video, sha256}) {
  const root = realpathSync(fileURLToPath(new URL('../../docs/trailer/', import.meta.url)))
  if (basename(video) !== video || !/^[^:/\\]+\.mp4$/i.test(video)) throw Error('仅接受成片文件名')
  const path = realpathSync(join(root, video))
  if (dirname(path) !== root || createHash('sha256').update(readFileSync(path)).digest('hex') !== sha256)
    throw Error('成片路径或 SHA-256 不匹配')
  return path
}

const repo = fileURLToPath(new URL('../../.runtime/multipost-review', import.meta.url))
function git(...args) {
  return execFileSync('git',['--no-replace-objects','-C',repo,...args],{encoding:'utf8',windowsHide:true})
}

export function install() {
  if (!existsSync(join(repo,'.git'))) {
    execFileSync('git',['init',repo],{windowsHide:true})
  }
  try { git('cat-file','-e',revision) }
  catch {
    git('fetch','--no-tags','--depth=1','https://github.com/leaperone/MultiPost-Extension.git',revision)
  }
}

// Read only immutable Git objects, never the checkout or extension background scripts.
export function adapter(site) {
  const raw = git('cat-file','blob',revision + ':src/sync/' + site.kind + '/' + site.id + '.ts')
  const source = raw.split('\n')
    .filter((_,i) => !site.remove.some(([a,b]) => a <= i+1 && i+1 <= b))
    .join('\n').replace('export async function','async function')
    .replace('editor.innerHTML = videoDescription','editor.innerText = videoDescription')
  const js = stripTypeScriptTypes(source).replace(/^[\s\S]*?(?=async function)/, '')
  if (!js.startsWith('async function') || /isAutoPublish|publishButton|submitButton|shareButton|originalInput|originalCheckbox/.test(js))
    throw Error(site.name + ' 未通过手动发布检查')
  // Playwright serializes this function for the target tab. Copy and media are arguments.
  return new Function('return async ({input, url, data, dynamic}) => {\n' +
    'if (location.href !== url) throw Error("投稿页已变化");\n' +
    'const file = input.files[0], blob = URL.createObjectURL(file);\n' +
    'const video = {url:blob,name:file.name,size:file.size,type:file.type};\n' +
    'if(dynamic) data.videos=[video]; else data.video=video;\n' +
    'let changed=false; const track=e=>{if(e.target.files?.length) changed=true};\n' +
    'const root=document.querySelector("wujie-app")?.shadowRoot ?? document; root.addEventListener("change",track,true);\n' +
    'try { await (' + js + ')({data,isAutoPublish:false,platforms:[]}); return changed }\n' +
    'finally { URL.revokeObjectURL(blob); root.removeEventListener("change",track,true) } }')()
}

export async function prepare(page, site, config, state) {
  const path = verify(config)
  const target = new URL(site.url)
  const current = new URL(page.url())
  if (current.origin !== target.origin || !current.pathname.startsWith(target.pathname) ||
      /login|signin|accounts\/|challenge/.test(current.pathname))
    throw Error('请登录并返回官方投稿页')
  if (state.attached) throw Error('本页已尝试上传，请核对原页面')
  const run = adapter(site)
  const input = await page.evaluateHandle(() => {
    const root = document.querySelector('wujie-app')?.shadowRoot ?? document
    if ([...document.querySelectorAll('input[type=password]')].some(e => e.offsetWidth) ||
        [...root.querySelectorAll('input[type=file]')].some(e => e.files.length) ||
        [...root.querySelectorAll('[contenteditable=true],textarea,input[placeholder*="标题"],input[maxlength="80"]')]
          .some(e => e.offsetWidth && (e.value ?? e.innerText).trim()))
      throw Error('请确认已登录且投稿表单为空')
    const el = document.createElement('input')
    el.type = 'file'
    return el
  })
  try {
    await input.asElement().setInputFiles(path)
    state.attached = true
    const data = {title:site.headline,content:site.caption,tags:site.labels}
    const changed = await page.evaluate(run,{input,url:current.href,data,dynamic:site.kind === 'dynamic'})
    if (!changed) throw Error('未检测到文件选择事件，请检查页面')
    const found = await page.evaluate(({title,content}) => {
      const root = document.querySelector('wujie-app')?.shadowRoot ?? document
      const normalize = s => s.replace(/\s+/g,'')
      const fields = [...root.querySelectorAll('input,textarea,[contenteditable],#textbox,[data-placeholder]')]
        .map(e => normalize(e.value ?? e.textContent))
      return [title,content].every(s => fields.some(field => field.includes(normalize(s))))
    }, data)
    if (!found) throw Error('未能核实完整标题和正文，请核对平台表单')
  } finally { await input.dispose() }
}
