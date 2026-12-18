from pathlib import Path
import sys
p=Path(__file__).parent
src=Path(sys.argv[-1])
base=src.read_text().replace('        nt = mat.node_tree','        mat.use_nodes = True\n        nt = mat.node_tree')
# The original arcade has substantial real voussoirs/soffits. Replace only the
# specific blank panes before the old individual wooden and brass frames.
marker='        # Ornate outer BRASS'
k=base.index(marker)
base=base[:k]+'''        # Separate inner shop behind front frame: shaded colored glass and recessed hardwood.
        x_pane = X0 + 1.19
        wood = display_wood
        if is_door_bay:
            for lo, hi in ((by-.97,by-.044),(by+.044,by+.97)):
                wood.add_box(x_pane-.035,x_pane+.04,lo,hi,.36,1.25)
                for yy in (lo+.22,hi-.22):
                    wood.add_box(x_pane-.085,x_pane-.040,yy-.025,yy+.025,.43,1.13)
                iron.add_box(x_pane-.025,x_pane+.035,lo,lo+.07,1.25,3.49)
                iron.add_box(x_pane-.025,x_pane+.035,hi-.07,hi,1.25,3.49)
                teal_deep.add_box(x_pane+.04,x_pane+.065,lo+.07,hi-.07,1.25,3.51)
        else:
            wood.add_box(x_pane-.08,x_pane+.14,by-.99,by+.99,1.57,1.66)
            wood.add_box(x_pane+.21,x_pane+.31,by-.97,by+.97,1.66,3.45)
            xx=x_pane+.04
            for z in (1.69,2.17,2.64):
                wood.add_box(xx-.155,xx+.21,by-.96,by+.96,z-.034,z)
                for j in range(4):
                    yy=by-.68+j*.44
                    brass.add_box(xx+.02,xx+.13,yy-.09,yy+.09,z,z+.19+(j%2)*.07)
        # Fanlights are separate shaded panels, never emission blocking the full arch.
        for fj in range(12):
            lo=-1.04+2.08*fj/12
            hi=-1.04+2.08*(fj+1)/12
            roof=3.52+(1.105**2-max(abs(lo),abs(hi))**2)**.5
            teal_deep.add_box(x_pane+.02,x_pane+.04,by+lo+.002,by+hi-.002,3.52,roof)
'''+base[k:]
base=base.replace('shop_glow.add_box(\n                x_sf_back, X0 + 0.74, by - g_open_r + 0.04, by + g_open_r - 0.04, z_sf_bot + 0.72, z_g_spring + g_open_r - 0.04\n            )','')
base=base.replace('shop_glow.add_box(\n                X0 + 1.04, X0 + 1.12, by - g_open_r + 0.04, by + g_open_r - 0.04, z_sf_bot, z_g_spring + g_open_r - 0.04\n            )','')
# Move the local backing toward the rear for three actual C-shaped rooms, not mere polygon colour.
base=base.replace('dark_stone.add_box(X0 + 1.12, X1 - 0.55, Y0 + 0.58, Y1 - 0.58, -1.80, 13.55)', '''dark_stone.add_box(X0 + 1.62, X1 - .55,Y0+.58,Y1-.58,-1.80,5.20)
    dark_stone.add_box(X0 + 1.12, X1 - .55,Y0+.58,Y1-.58,5.20,13.55)''')
# Widen the setback depth gradient to leave 1.42m in front unchanged in thickness.
base=base.replace('    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)', '''
    for v in merged.data.vertices:
        p=v.co
        z_weight=max(0.0,min(1.0,(6.12-p.z)/(6.12-5.25)))
        x_weight=max(0.0,min(1.0,(-p.x+.65)/3.15))
        p.x += 1.88*z_weight*x_weight
    front=-3.96+1.88
    shop=-3.96+1.19+1.88
    print("ARCADE",front,shop,shop-front)
    assert abs(shop-front-1.19)<1.e-6
    bpy.ops.wm.save_as_mainfile(filepath=OUTPUT_PATH.replace(".glb",".blend"))
    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)''')
j=base.index('    # Merge all material')
base=base[:j]+'''    support = MeshBuilder("M_AlleyBrackets", mats["WroughtIron"])
    for y0 in (-5.75,-1.9,1.9,5.75):
        support.add_box(-3.94,-2.01,y0-.11,y0+.11,5.39,5.62)
        support.add_box(-3.26,-2.03,y0-.092,y0+.092,5.24,5.39)
    objects.append(support.finalize(col))
'''+base[j:]
d={'__name__':'trial'}
exec(compile(base.rsplit('if __name__',1)[0],str(src),'exec'),d)
d['OUTPUT_PATH']=str(p/'RedBrickTealArcade.glb')
d['build_redbrick_teal_building']()
