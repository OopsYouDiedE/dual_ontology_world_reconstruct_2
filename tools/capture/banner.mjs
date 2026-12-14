/** Compose the original Hill1915 and multigravity shots with the project typefaces. */
import { execFileSync } from 'node:child_process'
import { existsSync, writeFileSync } from 'node:fs'

const movie = process.argv.includes('--movie')
const folder = 'docs/trailer/social'
const work = '.runtime/airship'
const layouts = [
  ['wide',1500,500,88],
  ['cover',1920,1080,118],
  ['strip',1920,320,102],
  ['youtube',2560,1440,136],
]

function ffmpeg(...args) {
  execFileSync('ffmpeg',['-v','error','-y',...args],{stdio:'inherit'})
}

function lettering(text,font,x,y,size,step,color) {
  return [...text].flatMap((c,i) => {
    if (c === ' ') return []
    const center = Math.round(x + (i-(text.length-1)/2)*step)
    return ['drawtext=fontfile=assets/typography/'+font+'.ttf:text='+c+
      ':fontcolor='+color+':fontsize='+Math.round(size)+':x='+center+
      '-text_w/2:y='+Math.round(y)+'+ascent/2:y_align=baseline']
  })
}

// One static translucent ink wash covers the join across both moving cameras.
function titleLayer(w,h) {
  const pixels = Buffer.alloc(w*h*4)
  for (let x=0;x<w;x++) {
    const distance = Math.abs(x-w/2)/w
    const u = Math.min(1,Math.max(0,(distance-.065)/.29))
    const alpha = Math.round(255*(1-.93*u*u*(3-2*u)))
    for (let y=0;y<h;y++) {
      const i = (y*w+x)*4
      pixels.set([9,25,35,alpha],i)
    }
  }
  writeFileSync(work+'/title.rgba',pixels)
}

if (!movie && !process.argv.includes('--banners-only')) {
  for (const [name,n] of [['avatar',480],['avatar-round',1024],['avatar-hd',2048]]) {
    const ship = Math.round(n*.92)
    const graph = '[0:v]scale='+n+':'+n+'[sky];'+
      '[1:v]scale='+ship+':'+ship+':flags=lanczos[s];'+
      '[sky][s]overlay=(W-w)/2:(H-h)/2:format=rgb,format=rgb24'
    ffmpeg('-i',work+'/street.png','-i',work+'/portrait.png',
      '-filter_complex',graph,'-frames:v','1',folder+'/'+name+'.png')
  }
} else if (movie) {
  for (let i=0;i<=48;i++) {
    for (const set of ['hill','atrium']) {
      if (!existsSync(work+'/'+set+'/take'+String(i).padStart(2,'0')+'.png'))
        throw Error('Missing '+set+' frame '+i)
    }
  }
}

for (const [name,w,h,size] of layouts) {
  if (movie && name === 'youtube') continue
  titleLayer(w,h)
  const inputs = movie ?
    ['-framerate','12','-i',work+'/hill/take%02d.png',
     '-framerate','12','-i',work+'/atrium/take%02d.png'] :
    ['-i',work+'/hill.png','-i',work+'/atrium.png']
  const narrow = name === 'strip'
  const labels = [
    ...lettering('东方梦华录','ShopBrush',w/2,h/2-size*.22,size,size*1.07,'0xffefd0'),
    ...lettering('EAST OF BABEL','StationRoman',w/2,h/2+size*(narrow ? .69 : .64),
      size*(narrow ? .42 : .29),size*(narrow ? .4 : .335),'0xedc488')
  ]
  const side = (i,focus,height=h,offset=.5) => '['+i+':v]trim=end_frame=49,scale='+w/2+':'+height+
    ':force_original_aspect_ratio=increase,crop='+w/2+':'+h+':(iw-ow)*'+focus+':(ih-oh)*'+offset+',setsar=1[p'+i+'];'
  // Keep the lanterns and suspended bridge clear of the title on mobile.
  const mobile = name === 'youtube'
  const graph = (mobile ? side(0,.145)+side(1,.825,1900,.99) : side(0,.29)+side(1,.64))+
    '[p0][p1]hstack=shortest=1[street];[street][2:v]overlay=format=auto,'+labels.join(',')+
    (movie ? ',format=yuv420p,split[a][b];[b]trim=start_frame=1:end_frame=48,reverse,setpts=PTS-STARTPTS[r];[a][r]concat=n=2:v=1:a=0' : '')
  const output = movie ?
    ['-an','-r','12','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-movflags','+faststart',folder+'/'+name+'.mp4'] :
    ['-frames:v','1','-q:v','2','-pix_fmt','yuvj444p',folder+'/'+name+'.jpg']
  ffmpeg(...inputs,'-f','rawvideo','-pixel_format','rgba','-video_size',w+'x'+h,
    '-i',work+'/title.rgba','-filter_complex',graph,...output)
}
