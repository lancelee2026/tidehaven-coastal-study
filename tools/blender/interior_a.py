"""A furnished room assembled from separately versioned Blender collections."""
from mathutils import Euler,Matrix

def place_fitted(slot,label,x,y,z,dimensions,yaw=0):
    library=library_meshes(choices[slot])
    corners=bounds(library)
    low=V(tuple(min(p[i] for p in corners) for i in range(3)))
    high=V(tuple(max(p[i] for p in corners) for i in range(3)))
    source_size=high-low
    factors=[(d/source_size[i]) if d is not None else 1 for i,d in enumerate(dimensions)]
    matrix=Matrix.Translation(V((x,y,z)))@Euler((0,0,yaw)).to_matrix().to_4x4()@Matrix.Diagonal((*factors,1))
    instances=[]
    for template in library:
        item=bpy.data.objects.new(label,template.data)
        scene.collection.objects.link(item);item.matrix_world=matrix@template.matrix_world;instances.append(item)
    bpy.context.view_layer.update()
    return instances

def furniture_block(objects):
    corners=bounds(objects)
    walk_blocks.append([min(p.x for p in corners),max(p.x for p in corners),
                        min(p.y for p in corners),max(p.y for p in corners)])

def cast_surface(objects):
    verts=[];faces=[]
    for o in objects:
        offset=len(verts);verts.extend(o.matrix_world@v.co for v in o.data.vertices)
        faces.extend(tuple(offset+i for i in p.vertices) for p in o.data.polygons)
    locator=BVHTree.FromPolygons(verts,faces)
    def surface(x,y):
        return locator.ray_cast(V((x,y,floor+1.5)),V((0,0,-1)))[0]
    return surface

if choices['coffeeTable']=='oak-shelf-tevy':
    coffee=place_fitted('coffeeTable','Furniture | library oak coffee table',-3.14,3.62,floor,(1.34,.80,.468),pi/2)
    furniture_block(coffee)
    group('Furniture | living table tray')
    tray(-2.89,3.93,floor+.469,.111)
    bowl(-2.92,3.32,floor+.469,.089,.043,'Celadon')
    for x0,y0,angle in [(-2.92,3.29,.42),(-2.90,3.35,.3),(-2.95,3.34,-.5)]:
        cushion('Brushed glass',(x0,y0,floor+.510),(.035,.023,.014),.66,angle)
    # Put the wicker basket on the open half of the actual lower shelf.
    place(read_asset(public/'wicker_basket_01.glb'),'Collected | coffee shelf basket',-3.11,3.97,
          floor+.142*.468/.420+.002,.140,2,-.29)

if choices['bookcase']=='worn-bookcase-polyhaven':
    shelf=place_fitted('bookcase','Cabinet | library worn bookcase',-.352,.745,floor,(1.03,.421,2.30),-pi/2)
    furniture_block(shelf)
    group('Cabinet | collected books and shells')
    books=read_asset(public/'book_encyclopedia_set_01.glb')
    for y,z,span,turn in [(.59,.392,.19,-.15),(.80,.960,.237,-.11),(.48,1.663,.231,.10)]:
        place(books,'Collected | open bookcase volume set',-.343,y,floor+z*2.30/2.063+.003,span,2,-pi/2+turn)
    plate_z=floor+.672*2.30/2.063+.003
    bowl(-.397,.605,plate_z,.102,.039,'Celadon')
    place(read_asset(public/'ceramic_vase_02.glb'),'Collected | bookcase ceramic',-.347,1.035,floor+1.663*2.30/2.063+.003,.162,2,.4)
    place(read_asset(public/'wicker_basket_01.glb'),'Collected | bookcase bottom basket',-.35,.97,floor+.108*2.30/2.063+.003,.132,2,.1)
    if choices['bookcaseVine']=='bookcase-vine':
        vessel(-.41,.445,floor+2.30,.086,.14,'Celadon')
        place_fitted('bookcaseVine','Furniture | library trailing vine',-.485,.34,floor+1.125,(.31,.25,1.29),-.16)

if choices['seaCurtains']=='sea-open-linen':
    place_fitted('seaCurtains','Curtains | library drawn sea linen',-.342,3.66,floor+.84,(4.91,.21,2.01),-pi/2)
if choices['livingRug']=='indigo-coastal-kilim':
    place_fitted('livingRug','Furniture | library indigo kilim',-2.86,3.66,floor+.004,(3.57,2.87,.022),pi/2)
elif choices['livingRug']=='rug-oushak':
    place_fitted('livingRug','Furniture | archived Oushak in living room',-2.73,3.61,floor+.004,(None,None,None))
if choices['diningRug']=='honey-braided-rug':
    place_fitted('diningRug','Furniture | library braided dining rug',-6.30,4.64,floor+.003,(2.72,2.01,.016))

if choices['readingLamp']=='pleated-birch-lamp':
    # Existing window-side settle becomes a small reading corner.
    place_fitted('readingLamp','Furniture | library birch reading lamp',-1.82,.43,floor+.579,(.235,.39,.393),pi/2)

if choices['diningTable']=='farmhouse-table-polyhaven':
    table=place_fitted('diningTable','Furniture | library farmhouse table',-6.30,4.64,floor,(1.66,.90,.787))
    furniture_block(table)
    tabletop=cast_surface(table)
    cx,cy=-6.30,4.64
    near_edge=.441;outer_edge=.461;cloth_width=.365
    group('Furniture | fitted dining runner')
    def runner(u,v):
        x=cx+(u-.5)*cloth_width+.010*sin(v*pi*1.3)
        offset=(v-.5)*1.27;away=abs(offset);side=1 if offset>=0 else -1
        ripple=.005*sin(u*10*pi+v*2.4)**2
        if away<=near_edge:
            y=cy+offset;hit=tabletop(x,y)
            return x,y,(hit.z if hit else floor+.786)+.004+ripple
        t=(away-near_edge)/(.635-near_edge)
        # The fabric arcs out before falling. Its inside face clears the thick wooden edge.
        y=cy+side*(near_edge+(outer_edge-near_edge)*(1-math.exp(-t*19))+.016*t+.015*t*sin(u*pi*5)**2)
        z=floor+.790+ripple-.144*t**1.13
        return x,y,z
    sheet('Deck stripe',104,33,runner,lambda u,v:(u*.90,v*.73))
    for side_v in (0,1):
        for j in range(28):
            x,y,z=runner((j+.5)/28,side_v)
            rod('Canvas cord',(x,y,z),(x+.005*sin(j*4),y+(side_v*2-1)*.011,z-.027-.008*sin(j)),.0023,.0010,6)
    group('Furniture | dining arrangements')
    for x,y,a in [(-6.855,4.54,.16),(-5.78,4.81,-.13)]:
        hit=tabletop(x,y)
        assert hit is not None,(x,y)
        z=hit.z+.002
        tray(x,y,z,.137);bowl(x,y,z+.005,.118,.020);bowl(x,y,z+.021,.075,.017,'Celadon')
        for shift in [-.12,.139]:
            bar('Weathered brass',(x+shift,y-.077,z+.003),(x+shift+.011*a,y+.077,z+.009),.008)
    bowl(-6.29,4.47,floor+.800,.111,.057,'Worn oak')
    for x,y,hcol,angle in [(-6.33,4.45,'Honey',.4),(-6.25,4.46,'Earthenware',1.0),(-6.28,4.50,'Honey',-.5)]:
        cushion(hcol,(x,y,floor+.877),(.074,.062,.063),.90,angle)
    if choices['diningFlowers']=='field-jug-tevy':
        place_fitted('diningFlowers','Furniture | library stoneware and dried stems',-6.31,4.93,floor+.802,(.33,.27,.46),.17)
objs.extend(model_objects())
