/** From repository root, after Blender renders. Requires FFmpeg with drawtext. */
import { execFileSync } from 'node:child_process'
import { existsSync } from 'node:fs'

const movie = process.argv.includes('--movie')
const folder = 'docs/trailer/social'
const work = '.runtime/airship'
const layouts = [
  // width, height, title center, type size, ship center, ship size, skyline crop
  ['wide', 1500,500, 537,154,90, 1050,145,408, .64],
  ['cover',1920,1080, 638,438,126, 1360,365,733, .5],
  ['strip',1920,320, 758,125,82, 1320,122,326, .50],
  ['youtube',2560,1440, 962,663,115, 1660,655,454, .5],
]

function lettering(text, font, x, y, size, step) {
  return [...text].flatMap((c,i) => {
    if (c === ' ') return []
    const center = Math.round(x + (i-(text.length-1)/2)*step)
    return ['drawtext=fontfile=assets/typography/'+font+'.ttf:text='+c+
      ':fontcolor=0x102937:fontsize='+Math.round(size)+':x='+center+
      '-text_w/2:y='+Math.round(y)+'+ascent/2:y_align=baseline']
  })
}

if (movie) {
  for (let i=0; i<96; i++) {
    if (!existsSync(work+'/ship'+String(i).padStart(3,'0')+'.png')) throw Error('Missing frame '+i)
  }
}
if (!movie) {
  // Only the intermediate Blender layer has alpha. Flatten every public size.
  for (const [name,n] of [['avatar',480],['avatar-round',1024],['avatar-hd',2048]]) {
    const ship = Math.round(n*.92)
    const graph = '[0:v]crop=1620:1620:1328:0,scale='+n+':'+n+'[sky];'+
      '[1:v]scale='+ship+':'+ship+':flags=lanczos[s];'+
      '[sky][s]overlay=(W-w)/2:(H-h)/2:format=rgb,format=rgb24'
    execFileSync('ffmpeg',['-v','error','-y','-i',work+'/city.png','-i',work+'/portrait.png',
      '-filter_complex',graph,'-frames:v','1',folder+'/'+name+'.png'])
  }
}
for (const [name,w,h,c,cy,size,x,y,d,crop] of layouts) {
  if (movie && name === 'youtube') continue
  const skyW = Math.max(w,Math.ceil(h*4096/2160))
  const motion = movie ? 'sin(2*PI*t/8)' : '0'
  const filters = [
    'scale='+skyW+':-2',
    ...(movie ? ['loop=loop=95:size=1:start=0','setpts=N'] : []),
    'crop='+w+':'+h+':(iw-ow)/2:(ih-oh)*'+crop,
    ...lettering('东方梦华录','ShopBrush',c,cy-size*0.21,size,size*1.08),
    ...lettering('EAST OF BABEL','StationRoman',c,cy+size*0.62,size*0.3,size*0.335)
  ]
  const graph = '[0:v]'+filters.join(',')+'[sky];[1:v]scale='+d+':'+d+
    ':flags=lanczos[ship];[sky][ship]overlay=x='+Math.round(x-d/2)+'+'+Math.round(w*.014)+'*'+motion+
    ':y='+Math.round(y-d*.47)+'+'+Math.round(d*.016)+'*'+motion+':format=auto:shortest=1'
  const inputs = movie ?
    ['-framerate','12','-i',work+'/city.png','-framerate','12','-i',work+'/ship%03d.png'] :
    ['-i',work+'/city.png','-i',work+'/portrait.png']
  const output = movie ?
    ['-an','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',folder+'/'+name+'.mp4'] :
    ['-frames:v','1','-q:v','2','-pix_fmt','yuvj444p',folder+'/'+name+'.jpg']
  execFileSync('ffmpeg',['-v','error','-y',...inputs,'-filter_complex',graph,...output],{stdio:'inherit'})
}
