"""The bedroom and reading bay are actual parts of the same floor and roof envelope."""
group('Structure | sleeping room')
def partition(x,y,w,d,bottom,top):
    box('Interior lime',(x,y,floor+(bottom+top)/2),(w,d,top-bottom))
    if bottom<1:walk_blocks.append([x-w/2,x+w/2,y-d/2,y+d/2])
top=2.76
partition((west+partition_x)/2,bedroom_front,partition_x-west-.22,.14,0,top)
for lo,hi in [(bedroom_front,bed_door[0]),(bed_door[1],north-.12)]:
    partition(partition_x,(lo+hi)/2,.15,hi-lo,0,top)
partition(partition_x,sum(bed_door)/2,.15,bed_door[1]-bed_door[0],2.13,top)
box('Roof lining',((west+partition_x)/2,(bedroom_front+north)/2,floor+top+.054),(partition_x-west-.12,north-bedroom_front-.10,.11))
for y in bed_door:
    box('Sash oak',(partition_x,y,floor+1.07),(.20,.075,2.14))
box('Sash oak',(partition_x,sum(bed_door)/2,floor+2.15),(.20,1.27,.10))
# Pocket door slides on the bedroom side of the partition, leaving the opening clear.
box('Blue paint',(partition_x-.103,4.92,floor+1.048),(.054,1.10,2.08))
for y in (4.56,4.92,5.28):box('Sea green',(partition_x-.135,y,floor+1.05),(.023,.29,1.77))
box('Brass',(partition_x-.151,4.45,floor+1.01),(.025,.042,.13))
for z in (.18,.76):
    box('Ivory',((west+partition_x)/2,bedroom_front+.083,floor+z),(partition_x-west-.28,.054,.06))
# A full 1.60 x 2.00 m mattress, layered linen, and a quilt falling over three sides.
bx,by=-11.05,5.72
group('Furniture | turned double bed')
box('Cabinet oak',(bx,by,floor+.32),(1.72,2.14,.20))
for xx in (-.77,.77):
    for yy in (-.97,.97):
        spun('Cabinet oak',(bx+xx,by+yy,floor),[(0,.049),(.035,.063),(.12,.042),(.23,.071),(.31,.063)])
cushion('Linen',(bx,by,floor+.49),(1.60,2.0,.245),.21)
for xx in (-.82,.82):rod('Cabinet oak',(bx+xx,by+1.04,floor+.20),(bx+xx,by+1.04,floor+1.09),.045)
for j in range(12):box('Sash oak',(bx-.73+j*.133,by+1.04,floor+.76),(.10,.053,.53))
box('Cabinet oak',(bx,by+1.04,floor+1.042),(1.74,.098,.09))
for dx,an in [(-.39,-.065),(.38,.045)]:
    cushion('Sprig cotton',(bx+dx,by+.62,floor+.70),(.73,.48,.21),.39,an)
def counterpane(u,v):
    x=(u-.5)*1.90;y=-1.21+v*1.60
    sag=max(abs(x)-.74,0)*1.15+max(-1.00-y,0)*.79
    ripple=.012*sin(19*x+3*y)+.007*cos(24*y+5*x)
    return bx+x,by+y,floor+.635-sag+ripple
sheet('Linen',25,34,counterpane,lambda u,v:(u*2.8,v*2.3))
# A quilt has a continuous curved hem and parallel channels sewn into its face.
def quilt(u,v):
    xx,yy,zz=counterpane(u,.018+v*.74)
    side=abs(u-.5)*2
    return xx,yy,zz+.021+.007*cos(u*2*pi*12)+.005*sin(v*9+u*19)*side
sheet('Channel quilt',24,74,quilt,lambda u,v:(u*2.3,v*1.64))
for v in [0,1]:
    for j in range(40):rod('Linen',quilt(j/40,v),quilt((j+1)/40,v),.004,n=6)
# Folded throw has real thickness, selvages, and tassels on the overhanging edge.
for j in range(3):
    cushion('Knitted wool',(bx+.32,by-.61,floor+.689+j*.026),(.72,.44,.043),.27,j*.012)
for j in range(22):
    x=bx-.014+j*.031
    for k in (-1,1):
        y=by-.61+k*.21
        rod('Linen',(x,y,floor+.743),(x+.011*sin(j*2),y+k*(.045+.019*cos(j)),floor+.719),.004,.002,5)
walk_blocks.append([bx-.86,bx+.86,by-1.07,by+1.11])
# Bedside table with a book, a linen shade and independent turned base.
table(-12.23,6.25,floor,.69,.53,.56,'bedside table')
def reading_light(x,y,z,s=1):
    spun('Blue paint',(x,y,z),[(0,.085*s),(.03*s,.10*s),(.12*s,.12*s),(.23*s,.075*s),(.28*s,.036*s)])
    rod('Brass',(x,y,z+.27*s),(x,y,z+.53*s),.015*s)
    # A hollow shade with a rolled rim, visible from under the lamp.
    spun('Linen',(x,y,z+.36*s),[(0,.196*s),(.012*s,.201*s),(.235*s,.122*s),(.232*s,.116*s),(.012*s,.189*s)],40)
reading_light(-12.28,6.27,floor+.601)
group('Cabinet | linen armoire')
wx,wy=-10.30,2.60
box('Blue paint',(wx,wy,floor+.94),(1.42,.64,1.88))
for dx in (-.342,.342):
    box('Sea green',(wx+dx,wy+.331,floor+.94),(.66,.045,1.73))
    for z in (.53,1.34):box('Blue paint',(wx+dx,wy+.360,floor+z),(.56,.027,.69))
    rod('Brass',(wx+dx*.23,wy+.38,floor+.96),(wx+dx*.23,wy+.422,floor+.96),.026)
box('Cabinet oak',(wx,wy,floor+1.91),(1.49,.70,.067))
walk_blocks.append([wx-.75,wx+.75,wy-.33,wy+.40])
# Small writing desk under the guest-room window, with drawings, pencils and a stool.
table(-12.27,3.66,floor,.64,1.29,.747,'bedroom writing desk')
chair(-11.65,3.62,floor,-pi/2)
group('Furniture | correspondence')
for j in range(3):
    box('Ivory',(-12.26,3.65,floor+.79+j*.006),(.32,.24,.005),Quaternion((0,0,1),j*.067))
for j in range(2):bar('Honey',(-12.18+j*.054,3.42,floor+.80),(-12.24+j*.054,3.56,floor+.80),.011)
# Reading alcove at the front. Place an armchair, reading light, and occasional table here.
table(-10.31,.50,floor,.71,.53,.61,'front reading table')
reading_light(-10.22,.51,floor+.653,1.16)
box('Tapestry',(-11.24,1.10,floor+.014),(2.45,1.45,.018))
# Kitchen work stations. A recessed sink rests in a cut-out assembled from four worktop rails.
group('Cabinet | cooktop and brass tap')
spun('Iron',(-2.90,6.87,floor+.983),[(0,.165),(.019,.165),(.028,.128)])
spun('Iron',(-3.34,6.87,floor+.983),[(0,.138),(.021,.138)])
box('Iron',(-3.15,6.477,floor+.55),(.74,.045,.43))
box('Blue paint',(-3.15,6.448,floor+.54),(.62,.015,.31))
bar('Brass',(-3.44,6.412,floor+.72),(-2.86,6.412,floor+.72),.024)
for dx in (-.21,0,.21):rod('Brass',(-3.15+dx,6.45,floor+.839),(-3.15+dx,6.409,floor+.839),.029)
fx,fy=-4.46,7.09
# A bent pipe with a continuous tubular surface and small ceramic valve handles.
def spout(u,v):
    angle=u*2*pi
    a=v*pi*.78
    y=fy-.126*(1-cos(a));z=floor+1.129+.219*sin(a)
    dy=-.126*sin(a);dz=.219*cos(a);length=math.hypot(dy,dz)
    r=.018+.003*sin(2*pi*v)**2
    return fx+r*cos(angle),y+r*sin(angle)*dz/length,z-r*sin(angle)*dy/length
sheet('Weathered brass',28,36,spout)
rod('Weathered brass',(fx,fy,floor+.984),(fx,fy,floor+1.133),.019,n=20)
spun('Weathered brass',(fx,fy,floor+.980),[(0,.044),(.017,.043),(.026,.031),(.041,.028)],28)
for x in (-4.62,-4.30):
    spun('Porcelain',(x,fy,floor+.978),[(0,.030),(.025,.031),(.052,.023),(.070,.027)],24)
    knob=V((x,fy,floor+1.049))
    for i in range(4):
        a=i*pi/2
        rod('Porcelain',knob,knob+V((.047*cos(a),.047*sin(a),.012)),.011,n=9)
# Tea plates, table runner, turned fruit bowl and settings on the full-size dining table.
group('Furniture | south window settle')
cx,cy=-2.88,.43
box('Blue paint',(cx,cy,floor+.229),(2.43,.56,.432))
box('Cabinet oak',(cx,cy,floor+.458),(2.51,.62,.055))
for dx in (-.77,0,.77):
    box('Sea green',(cx+dx,cy+.29,floor+.25),(.70,.024,.29))
    rod('Weathered brass',(cx+dx,cy+.31,floor+.32),(cx+dx,cy+.34,floor+.32),.022)
cushion('Linen',(cx,cy,floor+.532),(2.36,.56,.11),.29)
for dx,a in [(-.78,.13),(.80,-.19)]:
    cushion('Patterned linen',(cx+dx,cy-.13,floor+.74),(.45,.17,.40),.51,a)
walk_blocks.append([cx-1.26,cx+1.26,cy-.31,cy+.31])
# Individually shelved volumes and a narrow print make the wall by the bedroom door a reading corner.
group('Cabinet | hall library')
x,y=partition_x+.20,2.62
for z in (.66,1.13,1.62):
    box('Cabinet oak',(x,y,floor+z),(.33,.76,.040))
    for sign in (-1,1):bar('Brass',(x-.13,y+sign*.28,floor+z-.17),(x+.11,y+sign*.28,floor+z-.023),.021)
for j in range(6):
    hbook=.16+.026*(j%3)
    box(['Book blue','Book sage','Book rose'][j%3],(x,y-.25+.075*j,floor+.69+hbook*.5),(.20,.054,hbook))
    box('Honey',(x+.102,y-.25+.075*j,floor+.74),(.008,.047,.012))
group('Furniture | night reading standard')
x,y=-.71,5.80
spun('Cabinet oak',(x,y,floor),[(0,.167),(.027,.18),(.045,.15),(.09,.088),(.15,.047)])
rod('Brass',(x,y,floor+.13),(x,y,floor+1.48),.017)
rings=[(1.24,.255),(1.265,.255),(1.59,.151),(1.60,.15)]
for j in range(len(rings)-1):
    (za,ra),(zb,rb)=rings[j:j+2]
    sheet('Linen',2,48,lambda u,v:(x+(ra+(rb-ra)*v)*cos(u*2*pi),y+(ra+(rb-ra)*v)*sin(u*2*pi),floor+za+(zb-za)*v))
for i in range(3):
    a=i*2*pi/3;bar('Brass',(x,y,floor+1.43),(x+.23*cos(a),y+.23*sin(a),floor+1.27),.012)
spun('Glass lamp',(x,y,floor+1.42),[(0,.03),(.045,.069),(.092,.057),(.12,.023)])
walk_blocks.append([x-.18,x+.18,y-.18,y+.18])
group('Joinery | bedroom painted panelling')
for j in range(16):
    x=west+.22+j*.223
    box('Milk paint',(x,north-.147,floor+.43),(.217,.036,.80))
box('Ivory',((west+partition_x)/2,north-.167,floor+.855),(partition_x-west-.25,.070,.065))
for j in range(21):
    y=bedroom_front+.21+j*.238
    box('Milk paint',(west+.147,y,floor+.43),(.035,.233,.80))
box('Ivory',(west+.167,(bedroom_front+north)/2,floor+.855),(.068,north-bedroom_front-.23,.064))
# Two framed Delft studies are hung clear of the bedroom casements.
for x,z,w,h in [(-9.67,1.74,.61,.73),(-12.38,1.82,.45,.54)]:
    box('Cabinet oak',(x,north-.18,floor+z),(w,.051,h))
    box('Ivory',(x,north-.212,floor+z),(w-.046,.014,h-.047))
    box('Cabinet tile',(x,north-.224,floor+z),(w-.12,.012,h-.13))
group('Furniture | bedside keepsakes')
for j,m in enumerate(('Book blue','Book rose')):
    box(m,(-12.03,6.13,floor+.615+j*.030),(.22,.15,.024),Quaternion((0,0,1),.11*j))
    box('Ivory',(-12.03,6.13,floor+.621+j*.030),(.215,.145,.012))
group('Cabinet | kitchen work wall')
# White ceramic backsplash with occasional cobalt accent tile and open utensil rail.
for j in range(3):
    for i in range(12):
        x=-3.65+i*.234
        box('Cabinet tile' if (i,j) in [(1,1),(6,1),(10,1)] else 'Ivory',(x,north-.143,floor+1.11+j*.18),(.229,.027,.174))
bar('Brass',(-3.86,north-.235,floor+1.82),(-2.76,north-.235,floor+1.82),.020)
for i in range(3):
    x=-3.68+i*.235
    rod('Weathered brass',(x,north-.231,floor+1.84),(x,north-.245,floor+1.66),.011)
    rod('Cabinet oak',(x,north-.246,floor+1.69),(x,north-.265,floor+1.45),.014)
    cushion('Cabinet oak',(x,north-.273,floor+1.43),(.061,.031,.084),.75)
for i in range(2):
    x=-5.57+i*.33
    box('Cabinet oak',(x,7.134,floor+1.18+i*.059),(.26,.042,.40))
    rod('Cabinet oak',(x,7.134,floor+1.36+i*.059),(x,7.134,floor+1.48+i*.059),.037,.028)
sheet('Channel quilt',17,12,lambda u,v:(-4.36+u*.32,6.465-.035*cos(u*6*pi),floor+.891-v*.39+.010*sin(9*u)),lambda u,v:(u*.55,v*.62))
group('Cabinet | trailing indoor vine')
vessel(-.85,7.03,floor+2.46,.13,.19,'Earthenware')
for i in range(4):
    last=V((-.85,7.01,floor+2.65))
    for k in range(1,11):
        t=k/10;x=-.85+(i-1.5)*.105*t+.08*sin(t*4+i)*t;y=7.01-.31*sin(min(t*2,1)*pi/2);z=floor+2.65-.50*t*t-.07*i*t
        point=V((x,y,z));rod('Meadow green',last,point,.003,n=6);last=point
        angle=k*2.40+i;side=V((-sin(angle),cos(angle),.04));vdir=V((cos(angle)*.092,sin(angle)*.092,-.081))
        def heart(u,v):
            return tuple(point+vdir*v+side*((u-.5)*.086*sin(pi*v)**.64)+V((0,0,.017*sin(pi*v))))
        sheet('Meadow green',6,4,heart)
