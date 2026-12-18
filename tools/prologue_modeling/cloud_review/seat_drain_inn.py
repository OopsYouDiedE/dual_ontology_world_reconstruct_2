from pathlib import Path
import sys
p=Path(sys.argv[-1]);s=p.read_text()
a=s.index('    # --- 1) Small Walnut')
b=s.index('    # --- 5) Two 2F Balcony',a)
s=s[:a]+'    # Retire obsolete frontage furniture until the new independent floor is ready.\n'+s[b:]
a=s.index('        # Bottom angled splash elbow')
b=s.index('        # Wrought-iron',a)
s=s[:a]+'''        # All collars preserve the old roof hopper and do not grow a sidewalk lip.
        # Close the 0.25 m open stub into a small stone-backed plinth drain socket.
        copper.add_cylinder((dx,dy,0.095),radius=0.062,depth=0.33,segments=10)
        bronze.add_cylinder((dx,dy,0.08),radius=0.081,depth=0.038,segments=10)
        dark_stone.add_cylinder((dx,dy,-0.095),radius=0.098,depth=0.22,segments=12)
'''+s[b:]
a=s.index('        # Grounded stone pedestal base extending')
b=s.index('\n',s.index('        dark_stone.add_cylinder',a))
s=s[:a]+'''        # The tall standalone pedestal is not a support once the porch is lifted.
        # Return the bowl inward to the stone plinth using a modest bridge pad; local
        # underside continues into the plinth, with no new sidewalk support legs.
        stone.add_box_minmax(3.51,rx+.20,ry-.15,ry+.15,-.19,0.0)
        dark_stone.add_cylinder((rx,ry,-0.075),radius=.156,depth=.15,segments=12)'''+s[b:]
s=s.rsplit('if __name__',1)[0]
d={'__name__':'detail'}
exec(compile(s,str(p),'exec'),d)
d['OUT_PATH']=str(Path(__file__).parent/'TimberInnSeatedDrain.glb')
d['main']()
