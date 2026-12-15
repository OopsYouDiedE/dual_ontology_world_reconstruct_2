"""UV islands, drawing layers, and simplified normals for the portrait material."""
from math import pi
import bpy
import numpy as np
from soma_face import MARKS

# One physical article per collection. Inner panels in a complete outfit can
# differ from the full garment used for an isolated view (e.g. a tucked shirt).
PIECE = {
    'Face and neck':'head', 'Hair':'hair', 'Spectacles':'glasses',
    'Eyeballs':'eyes','Ocular muscles':'muscles','Lid strokes':'lids',
    'Anatomy':'anatomy', 'Study feet':'feet', 'Hands':'hands',
    'Footwear':'shoes','Study wear':'tee','Trousers and shirt':'pants',
    'Shirt':'shirt','Exposed shirt':'_shirt','Chesterfield':'coat',
    'Dungarees':'overalls','Shoulder straps':'overalls','Work jacket':'jacket',
    'Waist rag':'towel','Split culottes':'culottes','Blouse':'shirt','Bolero':'jacket',
    'Scarf':'scarf','Host suit':'pants','Bloused shirt':'shirt','Cravat':'cravat',
    'Frock coat':'coat','Shoulder mantle':'cape','Work trousers':'pants',
    'Crossed undershirt':'shirt','Happi and crest':'happi','Shoulder bag':'bag',
    'School trousers':'pants','Band collar':'shirt','Tunic':'jacket',
    'Uniform skirt':'skirt','Duty jacket':'jacket','Peaked cap':'cap',
    'Town suit':'pants','Shirtsleeves':'shirt','Town coat':'coat','Bowler':'hat',
    'Striped kimono':'kimono','Fringed shawl':'shawl'
}

UV_TILES={
    'Overcoat':1,'Topcoat':1,'Pressed trousers':5,'Sleeve':3,
    'Shirt':7,'Cotton jersey':7,'Work shirt':7,'Tank top':7,'Undershirt':7,
    'Jacket':8,'Rolled lining':9,'Canvas return':9,'Bib':11,'Chest pocket':11,
    'Tied towel':14,'Turnup':15,'Cropped jacket':16,'Uniform':16,'Duty tunic':16,
    'Split leg':17,'Box pleats':17,'Cutaway skirt':20,'Mantle':22,'Waistcoat':23,
    'Bow leaf':24,'Cravat tail':24,'Vamp':25,'Boot quarter':27,'Spat':28,
    'Bare arm':29,'Palm':30,'Swept lock':31,'Rolled jacket sleeve':3,'Wide work sleeve':3,
    'Robe':2,'Happi':2,'Tee sleeve':3,'Cotton sleeve':3,'Kimono sleeve':3,
    'Training shorts':7,'Spat apron':28,'Cravat fan':24,'Scarf tail 1':19,'Scarf tail 2':19,
}

def article(c,ob):
    p,name=ob['panel'],ob['piece']
    item=PIECE[name]
    if p in ('Bare arm','Chest','Inner wrist','Throat','Leg'):
        return 'limbs'
    if p=='Neck':
        return 'neck'
    if p in ('Foot form','Toe'):
        return 'feet'
    if p=='Training shorts':
        return 'shorts'
    if p in ('Belt','Tongue','Buckle','Duty belt'):
        return 'belt'
    if p in ('Stocking','Sock','Puttee'):
        return {'Stocking':'stockings','Sock':'tabi','Puttee':'puttees'}[p]
    if p in ('Spat','Spat apron') or (c.key=='lucian' and name=='Footwear' and p in ('Button','Face','Welt')):
        return 'spats'
    if p=='Tucked vest':return '_vest'
    if p in ('Tank top','Undershirt'):
        return 'vest'
    if p in ('White cuff','Shirt cuff','Cream sleeve cuff'):
        return '_shirt'
    if p in ('Necktie','Tie knot','Tie','Small knot'):
        return '_tie' if ob['fit_states']=='1' else 'tie'
    if p in ('Waistcoat','Waistcoat piping','Button','Face','Watch chain','Chain glint') and name in ('Host suit','Town suit'):
        return 'vest'
    if p in ('Obi','Obi cord','Obi knot'):
        return 'obi'
    if p in ('Sash','Rope coil','Knot','Hanging cord') and c.key=='porter':
        return 'rope'
    if p in ('Headband','Tie end'):
        return 'band'
    if p in ('Stand collar','Collar point','Collar seam','Shirt front','Shirt inset','Bib') and name in ('Cravat','Duty jacket','Town suit'):
        return 'shirt' if c.key=='official' else '_shirt'
    if name=='Tunic' and p=='Cuff':
        return '_shirt'
    return item


def style(c,ob):
    name=ob['panel']
    item=article(c,ob)
    drawing=ob.get('drawing')
    if drawing:
        return {'portrait':'portrait','ear':'helix','crown':'crown'}[drawing]
    if name=='Neck' and c.key in MARKS:
        return 'throat'
    if name=='Skull and jaw':
        return 'face'
    if item=='eyes':return 'ocular'
    if item=='lids':return 'line'
    if item in ('head','glasses'):
        return 'nose' if name=='Nose bridge' else 'ear' if name=='Ear' else 'line'
    if item=='hair':
        return 'hair' if name in ('Roots','Swept lock','Bun') else 'line'
    if item in ('limbs','hands','neck') and name!='Knuckle ink':
        return 'skin'
    if name in ('Vamp','Boot quarter'):
        return 'leather'
    if name in UV_TILES or name=='Tucked vest':
        return 'cloth'
    if name in ('Lace','Lapel edge','Centre front','Slant pocket','Pressed edge','Knuckle ink'):
        return 'line'
    return 'trim'


def coordinates(mesh,scale,foot):
    a=np.empty((len(mesh.vertices),3),dtype=np.float32)
    mesh.vertices.foreach_get('co',a.ravel())
    a/=scale
    a[:,1]*=-1
    a[:,2]=foot-a[:,2]
    return a


def egg_normals(c,v):
    # Transfer from a single ellipsoid in the same rest pose. Brow and lip
    # geometry do not perturb the light terminator.
    ref=v.copy()
    ref[:,0]/=getattr(c,'portrait_width',c.head)
    ref[:,1]=-(v[:,1]-c.shift+3.)/39.
    ref[:,2]=(.5*(getattr(c,'portrait_top',c.top)+getattr(c,'portrait_chin',c.chin))-v[:,2])/(.60*c.h)
    ref/=np.maximum(.0001,np.linalg.norm(ref,axis=1)[:,None])
    return ref


def uv_map(c,ob,v):
    """Use material-space coordinates on the rest mesh, before shape keys.
    Sleeves and trouser legs follow their individual rows from cuff to shoulder.
    Back surfaces have their own island so the mouth cannot repeat on the nape.
    """
    me=ob.data
    p=ob['panel']
    tile=UV_TILES.get(p,0)
    x,d,y=v.T
    right=float(x.mean())>0
    if p=='Pressed trousers' and c.key=='hale':
        tile=12
    if p=='Vamp' and c.solid:
        tile=26
    if tile in (3,5,9,12,17,20) and right:
        tile+=1
    if ob['ink']=='face':
        tile={'hale':33,'quer':34,'conductor':34,'lucian':35,'elder':35}.get(c.key,32)
    col=np.empty(len(me.loops),np.int32)
    me.loops.foreach_get('vertex_index',col)
    n=ob.get('ring',len(v))
    ring=x.reshape(-1,n)
    span=np.ptp(ring,axis=1)
    u=(ring-ring.min(axis=1)[:,None])/np.maximum(span[:,None],.1)
    u=u.ravel()
    t=(y-y.min())/max(float(np.ptp(y)),.1)
    side=d.reshape(-1,n)
    mid=(side.max(axis=1)+side.min(axis=1))*.5
    front=d-np.repeat(mid,n)
    if tile in (20,21):
        # Hem ink follows the changing length of each vertical gore.
        top=y.reshape(-1,n)[0]
        end=y.reshape(-1,n)[-1]
        t=((y.reshape(-1,n)-top)/np.maximum(1,end-top)).ravel()
        u=np.tile(np.linspace(0,1,n),len(x)//n)
    if tile==31:
        u=np.tile(np.arange(n)/n,len(x)//n)
        t=np.repeat(np.linspace(0,1,len(x)//n),n)
    if tile in (25,26):
        # Shoe artwork runs down the instep onto the toe cap.
        t=(d-d.min())/np.ptp(d)
        front=np.ones_like(d)
    if ob['ink']=='throat':
        tile=36+list(MARKS).index(c.key)
        t=.5+(y-c.portrait_chin)/(.8*(c.portrait_chin-c.portrait_top))
    if 32<=tile<36:
        u=.5+x/(2.1*c.head)
        t=(y-c.eye)/max(1,c.chin-c.eye)
        front=d-c.shift
    if tile==14 and n>=3:
        u=np.tile(np.linspace(0,1,n),len(x)//n)
    # Choose one island per polygon. Never interpolate through a neighbouring tile.
    offsets=np.empty(len(me.polygons),np.int32)
    me.polygons.foreach_get('loop_start',offsets)
    size=np.diff(np.r_[offsets,len(col)])
    is_back=np.repeat(np.add.reduceat(front[col],offsets)<0,size)
    rear={1:2,8:2,11:0,16:2,23:2,29:0,30:0}.get(tile,tile)
    if tile>=32: rear=0
    maps=np.where(is_back,rear,tile)
    # 8 x 5 tiles with two texels of inset. V grows down on the drawing.
    uv=np.stack([((maps%8)+.01+.98*np.clip(u[col],0,1))/8,
                 1-((maps//8)+.006+.988*np.clip(t[col],0,1))/5],axis=1).astype(np.float32)
    if ob.get('drawing')=='crown':
        # Unroll the combed surface, including an explicit seam at the nape.
        u=(col%n).astype(np.float32)
        corner=np.repeat(np.maximum.reduceat(u,offsets),size)
        u[(u==0)&(corner==n-1)]=n
        uv[:,0]=(.5+u*(1279/n))/1280
        uv[:,1]=1-(.5+(col//n)*(511/(c.crown_rows-1)))/512
    layer=me.uv_layers.new(name='Pigment')
    layer.data.foreach_set('uv',uv.ravel())
    ob['tile']=tile


def finish(c):
    for ob in c.parts:
        if ob.get('anatomy'):
            continue
        ob['ink']=style(c,ob)
        ob['article']=article(c,ob)
        v=coordinates(ob.data,c.scale,c.foot)
        if 'Pigment' not in ob.data.uv_layers:
            uv_map(c,ob,v)


def transfer_light(c):
    # Blender custom split normals also change vertex.normal on export.
    # Store the geometric normals in the inspection mesh first.
    from human import normals
    normals(c)
