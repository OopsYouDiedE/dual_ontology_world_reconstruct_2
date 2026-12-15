"""Check the registered stride for visible hosiery above the skirt.

This checks the image-space failure at the kneecap. It is not a blanket
claim of zero garment contacts (layers intentionally touch at seams).
"""
import torch
from video_probe import Figure,dr,SPAN,H,tensor


def main():
    b=Figure('quer',dr.RasterizeCudaContext())
    names=[]
    for _,(vis,_,n,p,_) in b.info['batches'].items():
        if '1' in vis:names.extend([p]*(n//3))
    stock=tensor([s=='stockings' for s in names]).bool()
    peak=0
    for t in [0.,.25,.5,.75,.875,.94,1.]:
        bad=[]
        for angle in range(-180,180,15):
            r=b.raster(b.clip(t,angle))[0,:,:,3].long()
            y,x=torch.where(stock[r-1]&(r>0))
            z=(y/H-.5)*SPAN+.93
            above=int((z>.515).sum())
            if above:
                bad.append((angle,above,round(float(z.max()),3)))
            peak=max(peak,above)
        print('Gesture',t,'visible above knee limit',bad,flush=True)
    assert peak==0,peak


if __name__=='__main__':
    main()
