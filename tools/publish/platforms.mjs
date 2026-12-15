// Reviewed MultiPost-Extension source at the pinned revision.
// Each range removes a final publish path or an automatic rights declaration.
export const revision = '5522ca01100a58572de3a652aebd7851f5fa648a'
const platforms = [
  ['bilibili','哔哩哔哩','member.bilibili.com/platform/upload/video/frame',[[64,89],[259,260],[322,331]]],
  ['douyin','抖音','creator.douyin.com/creator-micro/content/upload',[[227,238]]],
  ['rednote','小红书','creator.xiaohongshu.com/publish/publish?target=video',[[245,264]]],
  ['kuaishou','快手','cp.kuaishou.com/article/publish/video',[[243,254]]],
  ['weixinchannel','微信视频号','channels.weixin.qq.com/platform/post/create',[[471,498],[516,531]]],
  ['youtube','YouTube','studio.youtube.com/',[[169,180]]],
  ['tiktok','TikTok','www.tiktok.com/tiktokstudio/upload',[[161,170]]],
  ['instagram','Instagram','www.instagram.com/',[[170,198]]],
  ['x','X','x.com/compose/post',[[105,160]]]
]

export function drafts(config) {
  if (!['all','global'].includes(config.scope)) throw Error('未知发布范围')
  return platforms.flatMap(([id,name,address,remove]) => {
    const global = ['youtube','tiktok','instagram','x'].includes(id)
    if (config.scope === 'global' && !global) return []
    if (['kuaishou','tiktok'].includes(id)) return []
    const english = config.language ? config.language === 'en' : global
    const {title,body,tags} = config[id] ?? config[english ? 'global' : 'zh']
    if (!title?.trim() || !body?.trim() || !tags.every(t => /^\S+$/.test(t))) throw Error('请检查稿件')
    const kind = ['instagram','x'].includes(id) ? 'dynamic' : 'video'
    return [{id,name,url:'https://' + address,kind,remove,headline:title,caption:body,labels:tags}]
  })
}

export function paired(zh, en) {
  if (zh.language !== 'zh' || en.language !== 'en' || zh.video === en.video ||
      [zh,en].some(c => c.scope !== 'all')) throw Error('请检查双语文件及发布范围')
  return [zh,en].flatMap(config => drafts(config).map(site => ({
    ...site, config, key: site.id + '-' + config.language,
    name: site.name + (config.language === 'zh' ? ' · 中' : ' · EN')
  })))
}
