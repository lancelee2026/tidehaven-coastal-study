import numpy as np
from functools import lru_cache
def h(x,y):
    return float(surface_z(x,y))
def tint(col,g=1):
    if isinstance(col,str):col=rgb(col)
    return (*[min(1,c*g) for c in col],1)
def pick(cols):return tint(rng.choice(cols),U(.84,1.12))
# Terrain and extended coastal sweep share the exact edge vertices.
def terrain(xv,yv,m):
    X,Y=np.meshgrid(xv,yv);Z=height(X,Y);rows,cols=X.shape
    verts=list(zip(X.flatten(),Y.flatten(),Z.flatten()))
    fs=[]
    for j in range(rows-1):
        for i in range(cols-1):
            a=j*cols+i;fs.extend([(a,a+1,a+cols+1),(a,a+cols+1,a+cols)])
    uv=[tuple(((verts[k][0]-xmin)/(xmax-xmin),(verts[k][1]-ymin)/(ymax-ymin)) for k in f) for f in fs] if m=='Ground' else None
    mesh(m,verts,fs,uv,shade=True)

group('Land | cove and intertidal shelf');terrain(gx,gy,'Ground')
group('Land | distant bluffs')
for xa,ya in [(np.linspace(-190,-34,36),gy),(np.concatenate((np.linspace(-190,xmin,36)[:-1],gx)),np.linspace(71,255,70)),(np.concatenate((np.linspace(-190,xmin,36)[:-1],gx)),np.linspace(-265,-38,80))]:terrain(xa,ya,'Far meadow')
group('Land | winding stone steps')
path_rng=random.Random(619)
y=-3.71
while y>-11.42:
    u=min(1,(-y-1.6)/10.4)
    x=-6.45+9.1*u*u*(3-2*u)+path_rng.uniform(-.11,.11)
    sides=path_rng.randint(7,10);spin=path_rng.uniform(-.34,.34)
    rx=path_rng.uniform(.33,.52);ry=path_rng.uniform(.20,.31)
    outline=[]
    for j in range(sides):
        a=j*2*pi/sides;r=path_rng.uniform(.79,1.10)
        dx=rx*r*cos(a);dy=ry*r*sin(a)
        outline.append((dx*cos(spin)-dy*sin(spin),dx*sin(spin)+dy*cos(spin)))
    vs=[]
    for scale,level in [(.92,-.12),(1.0,.022),(.92,.056)]:
        for dx,dy in outline:
            px=x+dx*scale;py=y+dy*scale
            vs.append((px,py,h(px,py)+level+.008*dx/rx))
    fs=[tuple(reversed(range(sides))),tuple(range(2*sides,3*sides))]
    fs += [(i*sides+j,i*sides+(j+1)%sides,(i+1)*sides+(j+1)%sides,(i+1)*sides+j) for i in range(2) for j in range(sides)]
    mesh('Granite',vs,fs,[tuple(((vs[k][0]+.4*vs[k][2])/1.5,(vs[k][1]+.6*vs[k][2])/1.5) for k in f) for f in fs])
    y-=path_rng.uniform(.47,.64)
# Layered, sea-worn granite groups with asymmetric fracture planes.
obstacles=[]
def boulder(x,y,z,rx,ry,rz,emit=True):
    if emit and rz>.22:obstacles.append([x,y,rx*.82,ry*.82])
    n=9;phase=U(0,pi);base=[(cos(j*2*pi/n+phase)*U(.79,1.15),sin(j*2*pi/n+phase)*U(.86,1.13)) for j in range(n)]
    vs=[]
    for level,rad in [(-.38,.80),(.04,1),(.47,.92),(.82,.58),(.92,.31)]:
        for dx,dy in base:
            vs.append((x+(dx*rad+level*.19)*rx,y+(dy*rad-level*.16)*ry,z+rz*(level+U(-.10,.09)+.11*dx)))
    # Preserve the original random sequence for planting and non-selected rock groups.
    if not emit:return
    fs=[(k*n+j,k*n+(j+1)%n,(k+1)*n+(j+1)%n,(k+1)*n+j) for k in range(4) for j in range(n)]+[tuple(range(4*n,5*n))]
    # Bury the lowest ring under each local slope sample, including downhill corners.
    for k in range(n):
        px,py,pz=vs[k];vs[k]=(px,py,min(pz,h(px,py)-.085))
    fs.append(tuple(reversed(range(n))))
    uv=[]
    for f in fs:
        normal=(V(vs[f[1]])-V(vs[f[0]])).cross(V(vs[f[2]])-V(vs[f[0]]))
        drop=max(range(3),key=lambda i:abs(normal[i]));a,b=[i for i in range(3) if i!=drop]
        uv.append(tuple((vs[k][a]/1.6,vs[k][b]/1.6) for k in f))
    for name,wet in [('Granite',False),('Salt-dark granite',True)]:
        idx=[i for i,f in enumerate(fs) if (sum(vs[k][2] for k in f)/len(f)<.10+.07*sin(x*.9+y*.4))==wet]
        if idx:mesh(name,vs,[fs[i] for i in idx],[uv[i] for i in idx],shade=True)
for yc,count in [(-19,17),(-7.6,11),(1.4,6),(10,19),(18,7),(30,20),(43,35),(61,11)]:
    group('Rock garden | tide '+str(yc))
    for i in range(count):
        y=yc+U(-2.4,2.4);x=float(shore(y))+U(-3.9,2.4);s=U(.18,1.18)*(1.3 if yc>25 else 1)
        boulder(x,y,h(x,y),s*U(.78,1.3)*(.62 if yc==-7.6 else 1),s*U(.60,1.25)*(.62 if yc==-7.6 else 1),s*U(.48,.83)*(.58 if yc==-7.6 else 1),emit=yc!=-7.6 or choices['tidepoolRocks']=='legacy-shore-rocks')
def leaf(m,p,angle,length,width,tilt,col):
    p=V(p);direction=V((cos(angle),sin(angle),tilt));side=V((-sin(angle)*width,cos(angle)*width,.12*width))
    mid=p+direction*length*.55
    mesh(m,[p,mid+side,mid+V((0,0,width*.54)),mid-side,p+direction*length+V((0,0,-.22*length))],[(0,2,1),(0,3,2),(1,2,4),(2,3,4)],color=col,shade=True)
greens=['758c45','8e9f4f','576e3d','6a8444','a6ae57','486c3f']
barks=['8b8064','887957','776851']
def tree(x,y,scale,seed):
    group('Wind-pruned trees | '+str(seed))
    base=V((x,y,h(x,y)-.035));lean=U(-.22,.22)
    def twig(p,a,L,r,lev):
        direction=V((cos(a),sin(a),U(.49,.91) if lev>1 else U(.18,.87)))
        if lev==4:direction=V((.20+lean,.10,1.))
        mid=p+direction*L*.47;end=p+direction*L+V((L*.1,0,L*.13))
        rod('Bark',p,mid,r,r*.76,8,pick(barks));rod('Bark',mid,end,r*.76,r*.54,7,pick(barks))
        if lev:
            for j in range(3 if lev in (2,3) else 2):
                an=a+(j-.7)*1.53+U(-.65,.62)
                twig(end if j else mid,an,L*U(.55,.82),r*.53,lev-1)
        else:
            for k in range(6):
                an=a+U(-2.5,2.5);start=mid.lerp(end,U(.12,1));leng=U(.30,.60)*scale
                finish=start+V((cos(an)*leng,sin(an)*leng,U(.1,.31)*scale))
                rod('Bark',start,finish,.011*scale,.003*scale,4,pick(barks))
                for j in range(8):
                    v=(j+.4)/8;at=start.lerp(finish,v)
                    leaf('Canopy',at,an+(1 if j%2 else -1)*U(.61,1.35),U(.13,.25)*scale,U(.036,.065)*scale,U(.0,.75),pick(greens))
    twig(base,U(0,6),1.54*scale,.19*scale,4)
# Rose boughs drape over posts and along the pergola, blooms made of cupped petals.
def blossom(p,rad,palette,petals=7):
    col=pick(palette);p=V(p);phase=U(0,6.28)
    for j in range(petals):
        a=phase+j*2*pi/petals
        leaf('Petal',p,a,rad,rad*(.44 if petals<9 else .21),U(.02,.45),col)
    n=6;mesh('Petal',[p+V((0,0,.014))]+[p+V((rad*.24*cos(j*2*pi/n),rad*.24*sin(j*2*pi/n),.006)) for j in range(n)],[(0,1+j,1+(j+1)%n) for j in range(n)],color=tint('e7af4d'))
rose=['f2b4b2','ffe4ce','dc8f98','f7e4dd']
loadscript('rose_detail.py')
group('Roses | pergola climbing beds')
for x in (-8.02,-4.10):
    roses([(x+.12*sin(j*.48),-2.96+.13*cos(j*.48),2.73+j*.079) for j in range(36)])
for j in range(4):
    roses([(-8.16+i*.104,-2.96+j*.59+.11*sin(i*.34+j),5.62+.105*cos(i*.39+j)) for i in range(42)])
# Mixed communities follow the edges of the path; leave the sandstone threshold bare.
def tuft(x,y,z,s):
    for k in range(rng.randrange(8,16)):
        a=U(0,6.28);dh=U(.18,.55)*s;w=U(.012,.027)*s;dist=U(.07,.29)*s
        b=V((x+U(-.065,.065)*s,y+U(-.065,.065)*s,z))
        v=V((cos(a),sin(a),0));n=V((-sin(a)*w,cos(a)*w,0))
        middle=b+v*dist*.32+V((0,0,dh*.75))
        mesh('Blades',[b-n*.5,b+n*.5,middle+n,middle-n,b+v*dist+V((0,0,dh))],[(0,1,2,3),(3,2,4)],color=pick(['9d9c51','a4aa56','6c833b','829646','c5b679']),shade=True)
def stems(x,y,z,kind,s=1):
    palette={'daisy':['fff2d5','fff7df','f4e7d7'],'cosmos':['eaa4b9','d784aa','f5c8d1'],'gold':['eeb94c','f4ce5e'],'salvia':['a28ac6','8875ad','b593c0']}[kind]
    for j in range(rng.randint(3,6)):
        a=U(0,2*pi);L=U(.17,.43)*s
        base=V((x,y,z));cap=base+V((cos(a)*L*.40,sin(a)*L*.40,L))
        rod('Meadow',base,cap,.006*s,.0035*s,4,pick(greens))
        for k in range(3):leaf('Meadow',base.lerp(cap,.19+k*.17),a+k*1.9,.108*s,.022*s,.45,pick(greens))
        if kind=='salvia':
            for k in range(5):blossom(cap+V((0,0,k*.029*s)),(.034-.004*k)*s,palette,4)
        else:blossom(cap,U(.030,.066)*s,palette,9 if kind=='daisy' else 6)
def clear(x,y):
    if west-.43<x<east+.43 and -.43<y<north+.45:return False
    if -8.34<x<-3.78 and -3.29<y<-.2:return False
    return trail(x,y)>.71 and x<shore(y)-2.5
for k in range(370):
    x=U(-17,10);y=U(-23,31)
    if clear(x,y):
        group('Meadow | grasses '+str(int(y//7)));tuft(x,y,h(x,y)-.017,U(.61,1.25))
for i in range(115):
    x=U(-12,5.5);y=U(-17,18);kind=rng.choice(['daisy','daisy','cosmos','gold','salvia'])
    group('Meadow | flowers '+str(int(y//5)))
    for j in range(rng.randint(3,10)):
        xx=x+rng.gauss(0,.42);yy=y+rng.gauss(0,.39)
        if clear(xx,yy):stems(xx,yy,h(xx,yy)-.02,kind,U(.75,1.26))
coffee_bouquet=(-2.89,3.93) if choices['coffeeTable']=='oak-shelf-tevy' else (-2.69,3.66)
# Sea thrift, campanula and marguerites at the porch and on both tables.
for x,y,z,s in [(-5,-1.53,floor+1.01,.62),(*coffee_bouquet,floor+.69,.7)]:
    group('Furniture | cut flowers');stems(x,y,z,'daisy',s);stems(x,y,z,'salvia',s)
for x,y in [(-3.82,-2.8),(-2.30,-.48),(-7.93,-3.12),(.50,.50)]:
    group('Garden pots');z=h(x,y);vessel(x,y,z,.235,.36,'Earthenware')
    for j in range(5):stems(x+U(-.12,.12),y+U(-.12,.12),z+.31,'cosmos',.84)
# Distant north light and cutter, both three-dimensional horizon landmarks.
# A long hooked headland is visible through the east windows; its western root joins the mainland.
group('Headland | tidal ledges')
def cape(x):
    u=(x-4)/53
    return 54-9*u+3.4*sin(u*5), (6.9-2.4*u)*(1-.88*max(0,(u-.83)/.17)**1.3)
for j in range(54):
    x=U(16,57);cy,w=cape(x);y=cy-w-U(.1,1.2);r=U(.28,.92);boulder(x,y,h(x,y)-.06,r,r*.68,r*.71)
group('Landmark | Pelican Light')
lx=49.6;ly=cape(lx)[0];lz=h(lx,ly)-.10
for x in [44.8,46.6]:
    yy=cape(x)[0]+.5;zz=h(x,yy)-.09
    box('Ivory',(x,yy,zz+.58),(1.80,1.45,1.16))
    for sgn in (-1,1):box('Book rose',(x,yy+sgn*.42,zz+1.32),(2.02,.93,.12),Quaternion((1,0,0),sgn*-.36))
    for off in [-.57,.54]:box('Blue paint',(x+off,yy-.74,zz+.63),(.33,.04,.44))
spun('Ivory',(lx,ly,lz),[(0,.87),(.28,.95),(.46,.70),(4.7,.48),(4.84,.67)])
spun('Book rose',(lx,ly,lz+4.81),[(0,.64),(.13,.64),(.18,.48)])
spun('Window light',(lx,ly,lz+4.98),[(0,.43),(.77,.43)])
for k in range(8):
    a=k*pi/4;rod('Iron',(lx+.45*cos(a),ly+.45*sin(a),lz+4.94),(lx+.45*cos(a),ly+.45*sin(a),lz+5.78),.028)
spun('Book rose',(lx,ly,lz+5.74),[(0,.63),(.16,.63),(.57,.045),(.66,.022)])
group('Landmark | gaff cutter')
sx,sy=49,18.4
spun('Warm wood',(sx,sy,.10),[(0,.45),(.34,.72)])
for off in [-1,1]:
    vs=[(sx-2.6,sy,.42),(sx-1.2,sy+off*.71,.62),(sx+1.1,sy+off*.65,.60),(sx+2.7,sy,.51),(sx+1.1,sy+off*.42,.12),(sx-1.1,sy+off*.43,.12)]
    mesh('Blue paint',vs,[(0,1,5),(1,2,4,5),(2,3,4)])
rod('Oak',(sx,sy,.4),(sx,sy,6.1),.067,.028)
for vs in [[(sx-.11,sy,5.88),(sx-2.32,sy+.2,.91),(sx-.11,sy,.95)],[(sx+.11,sy,5.35),(sx+.14,sy,1.22),(sx+1.95,sy+.21,1.04)]]:mesh('Ivory',vs,[(0,1,2)])
# Yarrow, sea oats and hydrangea beds occupy distinct moisture bands.
def hydrangea(x,y,z,s):
    for j in range(7):
        a=j*2.4;L=s*U(.28,.47);top=V((x+cos(a)*L*.52,y+sin(a)*L*.52,z+L))
        rod('Meadow',(x,y,z),top,.013*s,.005*s,6,pick(greens))
        for i in range(6):
            at=V((x,y,z)).lerp(top,.27+i*.07);leaf('Vine',at,a+i*2.4,.14*s,.063*s,U(.08,.46),pick(['5c8047','718d4c','517749']))
        for i in range(23):
            b=i*2.4;f=(i+.45)/23;rad=math.sqrt(f)*.111*s
            pt=top+V((cos(b)*rad,sin(b)*rad,(1-f)*.077*s))
            blossom(pt,.030*s,['9b9aca','ada7cd','868db7','dad6e9','baaaca'],4)
for x,y,z,s in [(-3.95,-.55,h(-3.95,-.55),1.3),(-4.4,-3.5,h(-4.4,-3.5),1.42),(-7.6,-3.4,h(-7.6,-3.4),1.3),(-1.4,-.56,h(-1.4,-.56),1.32),(-5.03,-1.52,floor+1.00,.72),(*coffee_bouquet,floor+.70,.62)]:
    group('Hydrangeas | '+str(round(y)));hydrangea(x,y,z,s)
# Crossed photographic foliage, anchored to the beach terrace and the path verges.
m=bpy.data.materials.new('Coastal groundcover');materials[m.name]=m;uvscale[m.name]=1;m.use_nodes=True
bs=m.node_tree.nodes.get('Principled BSDF');im=m.node_tree.nodes.new('ShaderNodeTexImage');im.image=bpy.data.images.load(str(tex/'meadow-atlas.png'))
m.node_tree.links.new(im.outputs['Color'],bs.inputs['Base Color']);m.node_tree.links.new(im.outputs['Alpha'],bs.inputs['Alpha']);bs.inputs['Roughness'].default_value=.98
def plantcard(x,y,z,s,kind):
    a=U(0,pi);w=s*U(.88,1.22);height=s*U(.74,1.05)
    for an in [a,a+pi*.48]:
        dx,dy=cos(an)*w*.5,sin(an)*w*.5;zz=z-.02
        vs=[(x-dx,y-dy,zz),(x+dx,y+dy,zz),(x+dx*.80,y+dy*.80,zz+height),(x-dx*.80,y-dy*.80,zz+height)]
        u=(kind%3)/3;v=.5 if kind<3 else 0
        mesh(m.name,vs,[(0,1,2,3)],[[(u+.002,v+.002),(u+1/3-.002,v+.002),(u+1/3-.002,v+.498),(u+.002,v+.498)]])
for k in range(4450):
    x=U(-18,12);y=U(-25,37)
    if not clear(x,y):continue
    cover=.46+.28*sin(x*1.3+y*.83)+.22*sin(y*1.4-x*.61)
    if rng.random()>cover:continue
    group('Meadow | shore communities '+str(int(y//7)))
    for j in range(rng.randint(3,8)):
        px=x+U(-.24,.24);py=y+U(-.27,.27);kind=rng.choices([0,1,2,3,4,5],weights=[2,1,18,2,3,2])[0]
        if not clear(px,py):continue
        plantcard(px,py,h(px,py),U(.19,.54) if kind!=1 else U(.17,.30),kind)
# A few large arching tussocks and flax at the sand margin; long leaves taper in six segments.
for i in range(110):
    y=U(-19,22);x=float(shore(y))-U(2.8,6.8)
    if not clear(x,y):continue
    group('Meadow | marram tussocks');z=h(x,y)
    for blade in range(32):
        a=U(0,2*pi);w=U(.008,.024);L=U(.24,.79);run=U(.17,.48)
        def curve(u,v):
            t=v;radius=run*t*t;sw=(u-.5)*w*2*(1-v*.97)
            return (x+cos(a)*radius-sin(a)*sw,y+sin(a)*radius+cos(a)*sw,z+L*(1.75*t-.98*t*t))
        sheet('Blades',5,1,curve,col=pick(['929b4b','a4a85d','728546','afb166']))

# Coastal wildflowers grow in repeated, staggered clumps along the slope, not in the intertidal zone.
for cx,cy,kind in [(-.9,-7.4,'daisy'),(.36,-6.3,'cosmos'),(-2,-8,'salvia'),(-1.1,-4.6,'daisy'),(-3.2,-4.2,'salvia'),(-5,-5.2,'gold'),(-7.7,-6.1,'cosmos'),(1.1,.5,'daisy'),(2.5,4.5,'gold')]:
    group('Garden | ribbon of sea flowers')
    for j in range(18):
        x=cx+rng.gauss(0,.41);y=cy+rng.gauss(0,.39)
        if clear(x,y):stems(x,y,h(x,y)-.023,kind,U(.75,1.33))
