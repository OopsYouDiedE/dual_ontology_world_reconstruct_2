from cloth_vbd import *
dst=prepare(sys.argv[1])
pairs=sorted(set((index(i,u,v),index(j,a,b)) for i,u,v,j,a,b in seams if index(i,u,v)!=index(j,a,b)))
pins=np.unique(pairs)
with (dst/'input.txt').open('w') as f:
    print(N,len(tri),len(pins),file=f)
    for a in [flat,orig[:N],tri,pins]:np.savetxt(f,a,fmt='%.12g')
    print(len(orig)-N,len(body),len(pairs),file=f)
    for a in [orig[N:],body,pairs]:np.savetxt(f,a,fmt='%.12g')
