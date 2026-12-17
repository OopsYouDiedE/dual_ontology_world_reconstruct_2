"""Orthographic camera fit to the oblique head studies. Run from project root."""
import json
from pathlib import Path
import numpy as np

OUT = Path("docs/design/character_fit/models")
# Correspondences in head space (mm, X right, Y up, Z anterior) and original
# hair-sheet pixels. Pupil centres, medial and lateral canthi, nasal apex,
# corners and centre of the mouth, anterior chin pad and visible earlobe.
STUDIES = {
    "detective": [
        [-27.8,0,69.4,810,944], [27.8,0,69.4,916,957],
        [-13.7,-2.5,73,828,948], [13.7,-2.5,73,889,956],
        [46.5,1.4,52.7,949,949], [0,-34.4,94,829,1026],
        [-18,-52,66.5,838,1045], [18,-52,66.5,908,1056],
        [0,-55.4,77,862,1057], [0,-86,65,884,1109], [51,-39,6,1022,979]],
    "quer": [
        [-28.8,0,70.4,778,916], [28.8,0,70.4,860,934],
        [-13.7,-2.6,74.3,793,924], [13.7,-2.6,74.3,834,928],
        [48.3,5.4,54,900,921], [0,-31.8,93.9,786,978],
        [-18,-47,68,797,995], [18,-47,68,851,1007],
        [0,-49,81.5,816,1007], [0,-80,65,838,1049], [54,-31,5,966,964]]
}


def project(points,angles):
    a,b,r = np.radians(angles)
    x,y,z = points.T
    u = x*np.cos(a)-z*np.sin(a)
    v = (x*np.sin(a)+z*np.cos(a))*np.sin(b)-y*np.cos(b)
    return np.column_stack((u*np.cos(r)+v*np.sin(r),v*np.cos(r)-u*np.sin(r)))


def solve(rows, weights=None):
    points,marks = rows[:,:3],rows[:,3:]
    if weights is None:
        weights = np.array([1,1,.6,.6,.5,1,.7,.7,.9,.8,.65])
    params = np.array([45.,45.,0.,1.9,900.,900.])
    active = np.arange(6)

    def image(p):
        return project(points,p[:3])*p[3]+p[4:]

    for i in range(30):
        residual = marks-image(params)
        w = np.repeat(np.sqrt(weights/np.maximum(1,np.linalg.norm(residual,axis=1)/9)),2)
        jac = np.stack([((image(params+step)-image(params))/.0001).ravel()
                        for step in np.eye(6)[active]*.0001],axis=1)
        delta = np.linalg.lstsq(jac*w[:,None],residual.ravel()*w,rcond=None)[0]
        params[active] += delta
        if np.linalg.norm(delta)<1e-6:
            break
    prediction = image(params)
    error = np.linalg.norm(marks-prediction,axis=1)
    return dict(angles=params[:3].round(2).tolist(),scale=round(float(params[3]),5),
                origin=params[4:].round(3).tolist(),pixels=prediction.round(2).tolist(),
                mean=round(float(error.mean()),2))



# Same marks picked on the illustration and the first Godot render, in the
# enlarged inspection grid. Last column is approximate view depth (mm).
# Use the skin ray intersection where visible, ocular depth for pupils and
# local support depth at silhouettes where the ray misses the mesh.
LABELS = ["远瞳","近瞳","远眼内角","近眼内角","近眼外角","鼻尖","远嘴角","近嘴角","唇缝中央","颏下点","近眉头","近眉峰","眉梢","鼻底","鼻翼","下颌角前缘","远颧","远颊下段","颏前缘","下颌前段","上睑中央","下睑中央","外侧下睑","内侧下睑","下唇底","唇峰","鼻孔内端","下唇高光","上睑褶","远下睑","颏左缘","颏右缘","下颌中段","近侧唇缘"]
GRID = {
    "detective": [
        [129,205,144,211,41],
        [465,245,457,240,68],
        [181,217,195,224,51],
        [379,242,363,248,65],
        [593,219,600,202,61],
        [189,461,209,474,60],
        [217,528,226,517,23],
        [437,565,436,545,41],
        [316,571,307,575,39],
        [368,735,368,741,17],
        [304,182,299,186,71],
        [479,144,482,151,79],
        [619,137,596,120,71],
        [232,500,245,510,37],
        [295,480,321,488,48],
        [667,538,668,515,12],
        [113,381,140,381,16],
        [211,562,224,562,11],
        [281,700,277,712,7],
        [491,678,469,675,13],
        [465,233,457,223,68],
        [479,270,458,268,68],
        [551,249,546,238,64],
        [396,260,401,262,66],
        [332,614,314,619,37],
        [276,566,277,576,36],
        [259,490,273,498,57],
        [341,586,322,591,40],
        [500,206,509,193,71],
        [124,224,142,225,42],
        [315,725,316,735,5],
        [418,724,417,724,6],
        [576,612,551,614,11],
        [385,571,382,558,40],
    ],
    "quer": [
        [150,159,170,168,32],
        [478,220,468,216,69],
        [211,197,205,187,42],
        [377,214,375,220,61],
        [640,190,646,183,65],
        [183,410,204,426,58],
        [228,482,241,497,30],
        [444,527,441,516,46],
        [316,530,307,533,44],
        [389,695,362,710,20],
        [314,135,313,138,67],
        [519,90,515,84,80],
        [604,89,555,81,78],
        [250,454,252,455,45],
        [284,437,310,439,50],
        [664,556,649,585,22],
        [111,294,165,294,12],
        [237,528,241,518,9],
        [316,668,305,680,6],
        [517,651,515,659,14],
        [478,204,470,190,68],
        [487,258,474,251,68],
        [561,240,560,224,67],
        [425,230,420,239,65],
        [337,581,318,577,45],
        [276,521,267,530,40],
        [262,440,273,441,53],
        [348,551,296,554,46],
        [492,179,485,167,74],
        [148,196,183,189,32],
        [344,688,337,704,6],
        [439,685,405,701,9],
        [557,628,557,637,19],
        [390,535,381,529,47],
    ],
}
HOLDOUT = [12,16,17,22,23,24,26,27,28,29,30,31,33]


# Re-read on the re-rendered trial, using the same inspection grids.
# These observations are valid only for this revision and its recorded pose.
TRIAL = {
    "detective": ([34.10,24.14,5.11], [
        [148,198],[461,244],[193,222],[362,247],[607,203],[201,479],
        [226,518],[435,548],[305,577],[366,746],[299,184],[487,155],
        [597,124],[242,511],[318,488],[680,515],[148,381],[224,562],
        [275,713],[478,675],[461,224],[461,270],[550,240],[401,263],
        [313,622],[274,575],[270,498],[318,594],[510,192],[149,214],
        [316,739],[417,727],[562,614],[382,561],
    ]),
    "quer": ([42.73,20.55,3.27], [
        [167,154],[468,217],[200,175],[374,220],[648,181],[201,424],
        [241,500],[445,513],[307,532],[362,705],[313,138],[515,87],
        [555,84],[253,454],[310,440],[660,575],[169,294],[241,518],
        [311,675],[515,647],[470,196],[478,257],[560,231],[421,242],
        [318,577],[270,529],[273,442],[296,555],[485,169],[180,182],
        [337,696],[407,697],[560,631],[383,529],
    ]),
}


def refine(name,first):
    # Undo the first camera to attach the measured points to the head.
    u,v,k = (770,880,3.2) if name=="detective" else (740,875,4)
    grid = np.asarray(GRID[name])
    marks = grid[:,:2]/k+[u,v]
    observed = grid[:,2:4]/k+[u,v]
    basis = project(np.eye(3),first["angles"])
    forward = np.cross(basis[:,1],basis[:,0])
    local = ((observed-first["origin"])/first["scale"])@basis.T + grid[:,4:]*forward
    weights = np.array([.8,1,.65,1,.6,1,.7,.8,.8,1,.8,.7,0,.7,.6,.5,
                        0,0,.6,.6,.5,.5,0,0,0,.35,0,0,0,0,0,0,.55,0])
    assert list(np.flatnonzero(weights==0)) == HOLDOUT
    fit = solve(np.column_stack([local,marks]),weights=weights)
    angles,measured = TRIAL[name]
    if not np.allclose(angles,fit["angles"],atol=.01):
        raise ValueError("Render and annotate the changed trial before comparison")
    actual = np.asarray(measured)/k+[u,v]
    metrics = []
    for group in (weights>0,weights==0,np.ones(len(weights),dtype=bool)):
        metrics.append([round(float(np.linalg.norm((p-marks)[group],axis=1).mean()),3)
                        for p in (observed,actual)])
    accepted = all(after<before for before,after in metrics)
    return dict(fit=fit if accepted else first,first=first,trial=fit,accepted=accepted,
                prior=observed.round(3).tolist(),measured=actual.round(3).tolist(),
                marks=marks.round(3).tolist(),labels=LABELS,held=HOLDOUT,metrics=metrics)


# Front and profile picks in source pixels. Mirror the visible profile
# for paired anchors. The near ear and canthus are less certain.
PAIRS = {
    "detective": [[269,260,803,236],[381,250,803,236],[411,249,833,225],
                  [329,321,739,301],[297,365,803,345],[370,360,803,345],
                  [333,363,778,349],[337,432,800,418],[444,328,955,309]],
    "quer": [[242,257,794,243],[343,253,794,243],[371,246,823,229],
             [294,310,743,294],[263,343,800,327],[331,340,800,327],
             [297,345,777,334],[299,402,799,390],[394,314,919,302]]
}


def triangulate(name, data):
    import sys
    sys.dont_write_bytecode = True
    from contour_tracks import SHEETS
    sheet = SHEETS[int(name=="quer")]
    cx,cy,s,a = sheet["center"]
    sx,sy,t = sheet["profile"]
    u,v,h,k = np.array(PAIRS[name]).T
    x = ((u-cx)*np.cos(a)-(v-cy)*np.sin(a))*s
    down = ((v-cy)*np.cos(a)+(u-cx)*np.sin(a))*s
    side = (k-sy)*down[7]/(k[7]-sy)
    xyz = np.column_stack((x,-(down+side)/2,94-(h-sx)*t))
    ids = [0,1,4,5,6,7,8,9]
    target = np.vstack((np.array(data["marks"])[ids],STUDIES[name][-1][3:]))
    rows = np.column_stack((xyz,target))
    w = np.array([.7,1,.55,1,.6,.8,.85,1,.4])
    pose = solve(rows,w)
    samples = np.array([solve(rows,w*(np.arange(len(w))!=i))["angles"] for i in range(len(w))])
    print(name,pose["angles"],pose["mean"], samples.min(0),samples.max(0))
    return dict(pose=pose,target=target.tolist(),ids=ids,points=xyz.round(2).tolist(),pairs=PAIRS[name],
                limits=np.array([samples.min(0),samples.max(0)]).round(1).tolist())


if __name__ == "__main__":
    data = {}
    for name,study in STUDIES.items():
        data[name] = refine(name,solve(np.array(study)))
        data[name]["joint"] = triangulate(name,data[name])
        print(name,data[name]["metrics"],data[name]["fit"]["angles"])
    (OUT/"portrait_views.js").write_text("const portraitViews="+json.dumps(data,ensure_ascii=False,separators=(",",":"))+"\n",encoding="utf8")
