"""Control points on the unmodified *_six.png scans (image Y increases down).

The first five planes are separated by 45 degrees. The final oblique looks
from the opposite side. Landmark coordinates in each row describe that
particular drawing, and are not six separate sets of vertex coordinates.
"""
import numpy as np

ANGLES=(0,45,90,135,180,-30)
# Camera principal x at the head axis, scalp Y, height in pixels. The rear
# height is estimated from the ear and cranial landmarks, not the nape.
# Eyes, tip and lip seam are marked where visible. A hidden mark is None.
PLATES={
    'detective':[
        (272,20,369,204,278,322),(740,19,369,202,275,319),
        (1251,21,366,204,271,314),(256,502,365,None,None,None),
        (762,503,389,None,None,None),(1262,501,374,683,760,803)],
    'hale':[
        (270,22,354,190,243,285),(750,22,354,187,242,285),
        (1264,23,356,189,239,285),(244,523,376,None,None,None),
        (761,518,385,None,None,None),(1285,518,376,691,750,792)],
    'quer':[
        (257,30,357,213,280,320),(743,29,357,212,278,319),
        (1276,29,353,212,270,316),(239,538,349,None,None,None),
        (766,537,371,None,None,None),(1285,536,367,722,789,832)],
    'lucian':[
        (289,28,339,187,245,287),(734,29,336,185,239,284),
        (1249,28,339,190,246,292),(265,515,351,None,None,None),
        (765,514,360,None,None,None),(1261,513,340,665,721,767)]
}
# Measured ink edges below where the neck takes over the outside silhouette.
# Fit these internal contours only in the straight frontal and sagittal planes.
JAW={
    'detective':[[[280,92],[320,84],[331,78],[345,65],[365,48],[383,32],[388,21]],
       [[270,1289],[312,1280],[328,1275],[339,1263],[351,1239],[365,1214],[377,1184],[385,1156]]],
    'hale':[[[286,114],[318,112],[332,107],[339,101],[355,79],[369,54],[374,40]],
       [[268,1281],[303,1274],[325,1268],[335,1257],[345,1220],[357,1180],[369,1140],[376,1113]]],
    'quer':[[[289,102],[318,93],[331,87],[344,78],[354,66],[370,45],[382,25],[387,10]],
       [[284,1311],[311,1303],[332,1292],[345,1276],[356,1250],[365,1222],[376,1186],[381,1165]]],
    'lucian':[[[285,95],[316,92],[327,89],[336,78],[351,56],[362,37],[366,27]],
       [[275,1273],[307,1266],[320,1261],[328,1253],[339,1214],[351,1171],[362,1134],[366,1118]]]
}
# Ear study, coordinates of the tragus-side edge and the outer helix across
# the visible sagittal ear. Each station is on the 90 degree panel.
EARS={
    'detective':[[182,1315,1321],[188,1302,1334],[202,1291,1342],[222,1287,1344],
                 [244,1283,1335],[260,1283,1323],[275,1288,1308],[279,1295,1302]],
    'hale':[[169,1310,1316],[175,1296,1331],[192,1283,1343],[214,1278,1347],
            [239,1276,1340],[260,1277,1322],[275,1281,1306],[278,1288,1295]],
    'quer':[[194,1344,1350],[201,1327,1363],[215,1318,1371],[236,1310,1371],
            [257,1306,1359],[273,1306,1345],[287,1311,1324],[289,1314,1319]],
    'lucian':[[186,1303,1311],[191,1289,1324],[205,1279,1333],[227,1271,1338],
              [248,1265,1329],[265,1264,1310],[277,1274,1290],[280,1278,1284]]
}


def scan(key, image):
    """Read six head contours without changing the reference pixels."""
    views=[]
    for i,cam in enumerate(PLATES[key]):
        x0,top,height,*marks=cam
        first=512*(i%3)+14
        last=first+484
        pts=[]
        for y in range(top,top+height+1):
            g=image[y,first:last,1]
            idx=np.flatnonzero(g<142)
            if len(idx)<2:
                continue
            pts.append([y,int(first+idx[0]),int(first+idx[-1])])
        assert len(pts)>.94*height,(key,i,len(pts))
        views.append({'angle':ANGLES[i],'camera':[x0,top,height],'marks':marks,
                      'edges':pts[::2]+([] if len(pts)%2 else [pts[-1]])})
    from cameras import solve
    return {'views':solve(key,views),'jaw':JAW[key],'ear':EARS[key]}


def targets(plate, f):
    """Observed left and right, and their confidence, in units of head height.

    A horizontal ray sees either cranial bone, the ear, or the neck. The
    latter two cannot constrain the skull. Keep real outlines on the far
    cheek, and include the two hand-picked jaw polylines where applicable.
    """
    output=[]
    for i,view in enumerate(plate['views']):
        x0,y0,h=view['camera']
        samples=np.asarray(view['edges'])
        y=y0+h*f
        left=np.interp(y,samples[:,0],samples[:,1])
        right=np.interp(y,samples[:,0],samples[:,2])
        a=np.ones_like(f)
        b=np.ones_like(f)
        if i==0:
            a[(f>.44)&(f<.73)]=0
            jaw=np.asarray(plate['jaw'][0])
            inner=np.interp(y,jaw[:,0],jaw[:,1])
            q=y>=jaw[0,0]
            left[q]=x0-inner[q]
            right[q]=x0+inner[q]
            a[q]=1
            b=a.copy()
        if i==1:
            b[f>.43]=0
        if i==2:
            jaw=np.asarray(plate['jaw'][1])
            inner=np.interp(y,jaw[:,0],jaw[:,1])
            q=y>=jaw[0,0]
            right[q]=inner[q]
            b[(f>.625)&(~q)]=0
            # The jaw hinge is a boundary against the neck, not the full
            # support extent on the back. Use it only below the lobule.
            b[q]=.60*(f[q]>.79)
        if i==3:
            b[f>.63]=0
            a[f>.956]=0
        if i==4:
            a[f>.43]=0
            b[f>.43]=0
        if i==5:
            a[f>.43]=0
        ok=(f>.029)&(f<.978)
        output.append((((left-x0)/h,a*ok),((right-x0)/h,b*ok)))
    return output
