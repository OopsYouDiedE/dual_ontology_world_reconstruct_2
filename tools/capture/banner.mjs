/** From repository root, after Blender renders. Requires FFmpeg with drawtext. */
import { execFileSync } from 'node:child_process'
import { existsSync } from 'node:fs'

const movie = process.argv.includes('--movie')
const folder = 'docs/trailer/social'
const work = '.runtime/airship'
const layouts = [
  // file, canvas width, height, title center, type size, ship center, ship size
  ['wide', 1500,500, 480,96, 1090,594],
  ['cover',1920,1080, 525,122, 1370,960],
  ['strip',1920,320, 780,90, 1340,402],
  ['youtube',2560,1440, 965,118, 1670,500],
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
  // Slight inset for the raised wing on sites that mask square uploads to a circle.
  execFileSync('ffmpeg',['-v','error','-y','-i',folder+'/avatar-hd.png','-vf',
    'scale=936:936:flags=lanczos,pad=1024:1024:44:44:color=black@0',folder+'/avatar-round.png'])
}
for (const [name,w,h,c,size,x,d] of layouts) {
  if (movie && name === 'youtube') continue
  const margin = Math.round(w*0.06)
  const skyH = Math.max(h,Math.round(w*0.52/2)*2)
  const motion = movie ? 'sin(2*PI*t/8)' : '0'
  const filters = [
    'scale='+(w+2*margin)+':'+skyH,
    ...(movie ? ['loop=loop=95:size=1:start=0','setpts=N'] : []),
    'crop='+w+':'+h+':'+margin+'*(1-'+motion+'):ih/2-oh/2',
    ...lettering('东方梦华录','ShopBrush',c,h/2-size*0.21,size,size*1.08),
    ...lettering('EAST OF BABEL','StationRoman',c,h/2+size*0.59,size*0.29,size*0.355)
  ]
  const graph = '[0:v]'+filters.join(',')+'[sky];[1:v]scale='+d+':'+d+
    ':flags=lanczos[ship];[sky][ship]overlay=x='+Math.round(x-d/2)+'+'+Math.round(w*.014)+'*'+motion+
    ':y='+Math.round(h/2-d*.47)+'+'+Math.round(d*.016)+'*'+motion+':format=auto:shortest=1'
  const inputs = movie ?
    ['-framerate','12','-i',work+'/sky.png','-framerate','12','-i',work+'/ship%03d.png'] :
    ['-i',work+'/sky.png','-i',folder+'/avatar-hd.png']
  const output = movie ?
    ['-an','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',folder+'/'+name+'.mp4'] :
    ['-frames:v','1','-q:v','2','-pix_fmt','yuvj444p',folder+'/'+name+'.jpg']
  execFileSync('ffmpeg',['-v','error','-y',...inputs,'-filter_complex',graph,...output],{stdio:'inherit'})
}
