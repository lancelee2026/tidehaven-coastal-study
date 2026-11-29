"""Tailor upholstery details against the actual imported sofa mesh."""
import numpy as np
sofa=[o for o in scene.objects if o.type=='MESH' and o.name.startswith('Collected | coastal-sofa')]
bpy.context.view_layer.update()
verts=[];faces=[]
for obj in sofa:
    offset=len(verts)
    verts.extend(obj.matrix_world@v.co for v in obj.data.vertices)
    faces.extend(tuple(i+offset for i in face.vertices) for face in obj.data.polygons)
upholstery=BVHTree.FromPolygons(verts,faces)
def seat_top(x,y):
    hit=upholstery.ray_cast(V((x,y,floor+1.25)),V((0,0,-1)))[0]
    return hit.z if hit else None

group('Furniture | knitted throw on the chaise')
# Drape across the seat and rolled chaise arm. Anchor to two points on the
# imported cushion, then let the knitted fabric bridge the change in height.
cuts=44;rows=48
cloth_y0,cloth_y1=4.17,4.43
supports=[]
for i in range(cuts+1):
    yy=cloth_y0+(cloth_y1-cloth_y0)*i/cuts
    seat,arm=seat_top(-1.71,yy),seat_top(-2.25,yy)
    if seat is None or arm is None:raise ValueError(('Throw needs two upholstery contacts',yy))
    supports.append((seat,arm))
def foldstep(a,b,t):
    t=max(0,min(1,(t-a)/(b-a)))
    return t*t*(3-2*t)
def drape(u,v):
    i=min(cuts-1,int(u*cuts));s=u*cuts-i;a,b=supports[i],supports[i+1]
    seat=a[0]+s*(b[0]-a[0]);arm=a[1]+s*(b[1]-a[1])
    yy=cloth_y0+(cloth_y1-cloth_y0)*u+.010*sin(v*6.9+u*3.8)*sin(u*pi)
    wave=.009*cos(9*pi*u+v*3.5)+.004*sin(21*pi*u+v*10)
    if v<.66:
        t=v/.66;x=-1.68+(-.649)*t
        z=seat+(arm-seat)*foldstep(.35,.67,t)+.020+wave*(.42+t*.48)
        return x,yy,z
    t=(v-.66)/.34
    x=-2.329-.061*sin(t*pi*.64)-t*(.013+.011*sin(u*19)) + wave*t
    z=arm+.020+wave*(.90-.28*t)-(.267+.040*sin(u*pi)+.027*cos(u*7))*t
    return x,yy,z
sheet('Honey flax knit',rows,cuts,drape,lambda u,v:(u*1.20,v*2.25))
for side in (0,1):
    for j in range(42):
        rod('Cushion piping',drape(side,j/42),drape(side,(j+1)/42),.006,n=7)
for j in range(45):
    u=(j+.5)/45;p=V(drape(u,1))
    v=p+V((-.008,.014*sin(u*41),-.046-.014*cos(j*1.71)))
    rod('Canvas cord',p,p.lerp(v,.56)+V((-.009,.003,0)),.004,.003,n=6)
    rod('Cushion piping',p.lerp(v,.56)+V((-.009,.003,0)),v,.003,.0015,n=6)
objs.extend(model_objects())

group('Furniture | sewn sea-blue pillows')
def pillow(center,yaw,tilt,span,height,depth,m):
    c=V(center);q=Quaternion((0,0,1),yaw)@Quaternion((0,1,0),tilt)
    def pp(u,v,face):
        sy=u*2-1;sz=v*2-1
        yy=sy*span*.5*(1-.092*sz**6)
        zz=sz*height*.5*(1-.091*sy**6)
        bulge=max(0,(1-sy**2)*(1-sz**2))**.67
        xx=face*(depth*.5*(bulge*.83+.10))+.010*sin(sy*3+sz*5)*bulge
        return tuple(c+q@V((xx,yy,zz)))
    for face in (-1,1):
        sheet(m if face<0 else 'Linen lining',27,34,lambda u,v:pp(u,v,face),lambda u,v:(1-u,v))
    for axis in (0,1):
        for fixed in (0,1):
            def edge(p,t):
                args=(fixed,p) if axis==0 else (p,fixed)
                a=V(pp(*args,-1));b=V(pp(*args,1))
                return tuple(a.lerp(b,t))
            sheet('Cushion piping',3,26,edge)
            for q0 in range(23):rod('Cushion piping',edge(q0/23,.5),edge((q0+1)/23,.5),.0036,n=6)
pillow((-1.073,3.34,floor+.630),.12,.27,.399,.382,.153,'Seafan needlepoint')
pillow((-1.140,3.81,floor+.602),-.17,.30,.402,.350,.143,'Deck stripe')
pillow((-1.152,2.98,floor+.586),.22,.31,.309,.299,.117,'Soft indigo')
objs.extend(model_objects())
