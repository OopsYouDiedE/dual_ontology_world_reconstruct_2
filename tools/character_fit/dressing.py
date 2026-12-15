"""Released placket and elastic pullover fitting checks, separate from the pose."""
import json
import numpy as np
from sewing import read
from soma_fit import smooth
from pattern import attr


def swing(c,p,side):
    x,y,d=p.T
    # Swing each front out about the side seam. Keep the back in place.
    pivot=.88*c.chest
    radius=side*x-pivot
    angle=.76*smooth((d+5)/39)*smooth((c.chest+14-abs(x))/38)
    return np.column_stack((side*(pivot+radius*np.cos(angle)+d*np.sin(angle)),
                            y,d*np.cos(angle)-radius*np.sin(angle)))


def placket(c,ob,p):
    left,right=np.array(json.loads(ob['plackets']))
    assert not set(left).intersection(right)
    x,y,d=p.T
    side=np.sign(x)
    side[left]=1
    side[right]=-1
    # Fastener pairs are discrete material points. Never create an edge
    # between the front panels, including in the fully fastened rest pose.
    anchors=(np.linspace(c.s+45,c.waist-4,4) if ob['panel']=='Waistcoat' else
             np.arange(c.s+11,c.waist-6,30))
    levels=np.array([np.argmin(abs(y[left]-h)) for h in anchors])
    close=np.unique(levels)
    tags=np.zeros(len(p),int)
    tags[left[close]]=np.arange(1,len(close)+1)
    tags[right[close]]=-np.arange(1,len(close)+1)
    attr(ob.data,'button_pair','POINT','INT',tags)
    ob['closures']=len(close)
    # Distributed attachment targets leave the short unstiffened gaps free.
    q=swing(c,p,side)
    return q


def install(c):
    c.dress_modes={}
    for ob in c.parts:
        part,name=ob['article'],ob['panel']
        if part not in ('shirt','vest','tee'):continue
        knit=name in ('Tank top','Cotton jersey')
        if not knit and part=='tee':continue
        body=next((m for m in c.parts if m['article']==part and m.get('plackets')),None)
        if not knit and not body:continue
        p=read(c,ob)
        if knit:
            c.dress_modes[part]='stretch'
            x,y,d=p.T
            band=smooth((c.s+52-y)/74)*smooth((c.neck+48-abs(x))/47)
            q=p.copy()
            q[:,0]*=1+.23*band
            q[:,2]*=1+.17*band
            # The rest state is the recovered knit. Its two shoulders
            # remain connected while the neck binding expands.
        else:
            c.dress_modes[part]='open'
            if ob==body:
                q=placket(c,ob,p)
            elif name in ('Stand collar','Collar point','Button','Face','Collar seam','Waistcoat piping','Watch chain','Chain glint'):
                x,y,d=p.T
                if name=='Stand collar':
                    side=np.tile(np.where(np.arange(ob['ring'])<=ob['ring']//2,1.,-1.),len(x)//ob['ring'])
                    q=swing(c,p,side)
                elif name=='Waistcoat piping':
                    q=swing(c,p,np.where(x>=0,1.,-1.))
                else:
                    sign=1 if name in ('Button','Face','Collar seam','Watch chain','Chain glint') or x.mean()>0 else -1
                    q=swing(c,p,np.full(len(x),sign))
            else:continue
        if not ob.data.shape_keys:ob.shape_key_add(name='Basis')
        key=ob.shape_key_add(name='Dress')
        q=((q[:,[0,2,1]]-[0,0,c.foot])*[1,-1,-1]*c.scale).astype('f')
        key.data.foreach_set('co',q.ravel())
        control='Stretch neck' if knit else 'Release buttons'
        if control not in c.handle:
            c.handle[control]=0.
            c.handle.id_properties_ui(control).update(min=0.,max=1.)
        driver=key.driver_add('value').driver
        driver.type='AVERAGE'
        var=driver.variables.new()
        var.type='SINGLE_PROP'
        var.targets[0].id=c.handle
        var.targets[0].data_path='["'+control+'"]'
