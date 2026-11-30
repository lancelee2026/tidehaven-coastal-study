"""Interior joinery and furnishings for the living room and open kitchen."""
mat('Warm oak','c6a479','oak',1.18,'timber-normal',.53)
mat('Worn oak','bd9263','floor',.94,'timber-normal',.63)
mat('Painted dresser','819899',rough=.63)
mat('Cabinet recess','566f72',rough=.80)
mat('Porcelain','e8dcc1',rough=.33)
mat('Celadon','a0bbb2',rough=.34)
mat('Woven rug','cbb391','tidal-rug',1,'linen-normal',.94)
mat('Honey flax knit','ccb391','flax-knit',.52,'weave-normal',.91)
next(n for n in materials['Honey flax knit'].node_tree.nodes if n.type=='NORMAL_MAP').inputs['Strength'].default_value=.75
mat('Flax knit','c4a881','flax-knit',.55,'linen-normal',.91)
mat('Deck stripe','bbbaa6','deck-stripe',.68,'linen-normal',.91)
mat('Seafan needlepoint','d8c5a2','sea-fan',.69,'linen-normal',.93)
mat('Linen lining','e3dcc5','linen',.76,'linen-normal',.93)
mat('Soft indigo','6e8c9f',rough=.96)
mat('Canvas cord','c1a781',rough=.89)
mat('Cushion piping','e0cfaf',rough=.94)
mat('Brushed glass','a1b4ab',rough=.25)
materials['Brushed glass'].node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.46
mat('Bottle green','688c78',rough=.38)

def hang_linen(label,p,axis,out,left,right,sill,top):
    group('Curtains | '+label)
    rod_height=top+.193
    near_sea=label=='Sea elevation'
    push=.355 if near_sea else .323
    for side,sign in [(left,1),(right,-1)]:
        def cloth(u,v):
            t=1-v
            gathering=.36-.13*sin(pi*t)**1.6+.22*t
            if label=='Kitchen elevation':
                gathering*=.75
                across=side+sign*(u*gathering-.205+.065*t*t)
            else:
                across=side+sign*(u*gathering-.235+.24*t*t)
            pleat=.033*sin(u*pi*11+.57*t)+.014*sin(u*pi*19+2.4*t)
            depth=push+.035*t+.045*sin(pi*t)+pleat*(.91+.38*t)
            hem=sill+.065 if near_sea else sill+.04
            height=(hem+(rod_height-.044-hem)*v)+.014*sin(u*pi*12+.4)*(1-v)**5
            return tuple(p+axis*across-out*depth+V((0,0,height)))
        sheet('Linen lining',29,45,cloth,lambda u,v:(u*1.30,v*2.50))
        for edge in (0,1):
            for j in range(21):rod('Cushion piping',cloth(edge,j/21),cloth(edge,(j+1)/21),.0030,n=5)
        for j in range(38):rod('Cushion piping',cloth(j/38,0),cloth((j+1)/38,0),.0032,n=5)
        for j in range(7):
            pin=V(cloth((j+.3)/7,1));c=pin.copy()
            c-=out*(push-(p-pin).dot(out))
            c.z=p.z+rod_height
            eyelet=[c-out*(.028*cos(k*pi/7))+V((0,0,.028*sin(k*pi/7))) for k in range(15)]
            for a,b in zip(eyelet,eyelet[1:]):rod('Weathered brass',a,b,.0028,n=5)
            rod('Cushion piping',pin,c-V((0,0,.023)),.006,n=5)
    a=p+axis*(left-.20)-out*push+V((0,0,rod_height));b=p+axis*(right+.20)-out*push+V((0,0,rod_height))
    rod('Weathered brass',a,b,.014,n=14)
    for end,sign in ((a,-1),(b,1)):
        rod('Warm oak',end,end+sign*axis*.050,.025,.017,n=14)
        rod('Weathered brass',end-sign*axis*.074,(end-sign*axis*.074)+out*(push-.132),.011,n=10)

def living_library_books(x,y,z,count,seed):
    rnd=random.Random(seed);colors=('Book blue','Book rose','Book sage','Ivory','Bottle green','Warm wood','Painted dresser')
    for i in range(count):
        thick=rnd.uniform(.024,.051);height=rnd.uniform(.156,.315);deep=rnd.uniform(.132,.210)
        tilt=rnd.uniform(-.035,.035) if i<count-1 else .121
        q=Quaternion((1,0,0),tilt);center=V((x,y+thick/2,z+height/2))
        box('Ivory',center,(deep-.009,thick-.009,height-.012),q)
        c=rnd.choice(colors)
        for k in [-1,1]:box(c,center+q@V((0,k*(thick*.5-.002),0)),(deep,.004,height),q)
        box(c,center+q@V((-deep*.5,0,0)),(.009,thick,height),q)
        for dz in (-.32,.20,.26):
            box('Honey',center+q@V((-deep*.5-.004,0,dz*height)),(.003,thick*.75,.0028),q)
        y+=thick+.008

def library_wall():
    group('Cabinet | window library and linen drawers')
    x,y=-.35,.725
    walk_blocks.append([x-.33,-.118,y-.50,y+.50])
    box('Warm oak',(x+.17,y,floor+1.47),(.06,.98,2.94))
    for s in [-1,1]:
        box('Warm oak',(x-.055,y+s*.493,floor+1.44),(.49,.055,2.84))
        box('Worn oak',(x-.306,y+s*.490,floor+1.52),(.036,.066,2.77))
    for h in (.085,.66,1.04,1.46,1.87,2.32,2.79):
        box('Warm oak',(x-.035,y,floor+h),(.52,1.065 if h in (.66,2.79) else 1.00,.057))
    for z in (.26,.47):
        box('Cabinet recess',(x-.279,y,floor+z),(.039,.914,.189))
        box('Painted dresser',(x-.307,y,floor+z),(.023,.853,.158))
        for dy in [-.26,.26]:rod('Weathered brass',(x-.322,y+dy,floor+z),(x-.356,y+dy,floor+z),.014,n=13)
    for z,dy,num,seed in [(1.074,-.43,9,55),(1.494,-.06,9,91),(1.904,-.43,7,74),(2.353,.035,6,97)]:
        living_library_books(x-.15,y+dy,floor+z,num,seed)
    box('Porcelain',(x-.14,y+.26,floor+1.09),(.21,.20,.026),Quaternion((1,0,0),.07))
    box('Book blue',(x-.15,y-.27,floor+1.518),(.22,.27,.022))
    box('Ivory',(x-.15,y-.25,floor+1.539),(.195,.22,.021))

def living_table():
    group('Furniture | pegged plank coffee table')
    x,y=-3.14,3.63
    w,d=1.08,1.44
    walk_blocks.append([x-w/2,x+w/2,y-d/2,y+d/2])
    # Four separate planks, pegged aprons, raised lower boards and tapered feet.
    for i in range(4):
        box('Worn oak',(x-w/2+(i+.5)*w/4,y,floor+.432),(w/4-.004,d,.069))
        box('Warm oak',(x-w/2+(i+.5)*w/4,y,floor+.115),(w/4-.013,d-.192,.040))
    for sx in [-1,1]:
        for sy in [-1,1]:
            xx=x+sx*.47;yy=y+sy*.63
            bar('Warm oak',(xx+sx*.009,yy+sy*.008,floor),(xx,yy,floor+.42),.077,.082)
            rod('Wood pegs',(xx,yy,floor+.452),(xx,yy,floor+.465),.010,n=12)
            rod('Wood pegs',(xx,yy+sy*.046,floor+.334),(xx,yy+sy*.051,floor+.334),.010,n=12)
        box('Warm oak',(x+sx*.447,y,floor+.353),(.043,d-.14,.108))
        box('Warm oak',(x,y+sx*.628,floor+.346),(w-.12,.052,.100))
    for j,c in enumerate(('Book blue','Book rose','Bottle green','Ivory')):
        y0=3.12+j*.073
        box(c,(-3.10,y0,floor+.253),(.29,.060,.223),Quaternion((1,0,0),j*.044))
        for h in [.20,.30]:box('Honey',(-3.251,y0,floor+h),(.006,.053,.005))

def living_rug():
    group('Furniture | blue flatwoven rug')
    cx,cy=-2.73,3.53;w,d=3.52,3.65
    def carpet(u,v):
        x=(u-.5)*w;y=(v-.5)*d;edge=abs(v-.5)*2
        rise=.0026*sin(u*34+v*12)*sin(v*18)+.011*edge**25*max(0,cos(u*19+.43))
        return cx+x,cy+y,floor+.012+rise
    sheet('Woven rug',54,58,carpet)
    for side in (0,1):
        for j in range(95):
            a=V(carpet((j+.5)/95,side));b=a+V((.010*sin(j*14),(.027+.011*sin(j*7))*(side*2-1),-.004))
            rod('Canvas cord',a,b,.0024,.0011,5)

dining_seats=[(-6.39,5.39,-.11),(-6.28,3.94,pi+.09),(-7.43,4.65,pi/2+.06),(-5.18,4.60,-pi/2-.12)]

def dining_suite():
    if choices['diningTable']=='legacy-turned-dining-table':
        group('Furniture | turned oak dining suite')
        x,y=-6.30,4.64;w,d=1.66,.90
        walk_blocks.append([x-w/2,x+w/2,y-d/2,y+d/2])
        for j in range(5):
            box('Worn oak',(x,y-d*.5+(j+.5)*d/5,floor+.75),(w,d/5-.003,.072))
        for sx in [-1,1]:
            for sy in [-1,1]:
                spun('Warm oak',(x+sx*.724,y+sy*.328,floor),[(0,.023),(.12,.028),(.25,.033),(.36,.029),(.48,.046),(.53,.051),(.59,.039),(.65,.044),(.718,.043)],18)
            box('Warm oak',(x,y+sx*.337,floor+.672),(w-.19,.048,.103))
            box('Warm oak',(x+sx*.72,y,floor+.672),(.047,d-.14,.105))
    if choices['diningChair']!='legacy-spindlebacks':return
    for xx,yy,a in dining_seats:
        group('Furniture | spindleback chairs')
        walk_blocks.append([xx-.252,xx+.252,yy-.252,yy+.252])
        def chairpos(dx,dy,z):return xx+dx*cos(a)-dy*sin(a),yy+dx*sin(a)+dy*cos(a),floor+z
        for sx in [-1,1]:
            for sy in [-1,1]:
                rod('Warm oak',chairpos(sx*.197,sy*.193,0),chairpos(sx*.161,sy*.146,.429),.021,.032,13)
            rod('Warm oak',chairpos(sx*.195,-.175,.171),chairpos(sx*.18,.175,.195),.013,n=10)
        rod('Warm oak',chairpos(-.183,.014,.181),chairpos(.183,.014,.181),.015,n=10)
        def seat(u,v,z):
            angle=u*2*pi
            return chairpos(cos(angle)*.241*v,sin(angle)*(.213+.015*cos(angle))*v,z-.022*v**4)
        sheet('Worn oak',4,48,lambda u,v:seat(u,v,.469),lambda u,v:(u,v*.55))
        sheet('Warm oak',3,48,lambda u,v:seat(1-u,v,.417),lambda u,v:(u,v*.55))
        for j in range(48):
            rod('Warm oak',seat(j/48,1,.447),seat((j+1)/48,1,.447),.025,n=8)
        def back(dx,t):
            return chairpos(dx,.148+t*.095+.028*abs(dx)/.218,.448+t*(.49-.07*abs(dx)/.225))
        for j in range(5):
            dx=(j-2)*.073
            for k in range(5):rod('Warm oak',back(dx,k/5),back(dx,(k+1)/5),.011+.004*sin(k*.62),.012,10)
        for j in range(12):
            a0=-.213+j*.426/12;a1=a0+.426/12
            rod('Warm oak',back(a0,1),back(a1,1),.024,n=12)
        for side in [-1,1]:
            for k in range(5):rod('Warm oak',back(.210*side,k/5),back(.210*side,(k+1)/5),.024,.019,10)

def kitchen_joinery(range_bay=None, sink_bays=()):
    group('Cabinet | blue inset fronts')
    for i in range(5):
        x=-5.95+i*.99
        if i == range_bay:
            continue
        # Lower only the cabinets beneath a deep basin.
        body_height=.68 if i in sink_bays else .80
        box('Painted dresser',(x,6.91,floor+.075+body_height/2),(.976,.70,body_height))
        box('Cabinet recess',(x,6.61,floor+.057),(.982,.106,.114))
        if i==3:continue
        pulls=[(.239,.245),(.560,.295)] if i in (0,4) else [(.458,.632)]
        for z,h in pulls:
            box('Cabinet recess',(x,6.549,floor+z),(.871,.026,h))
            box('Painted dresser',(x,6.523,floor+z),(.846,.033,h-.030))
            box('Blue paint',(x,6.501,floor+z),(.725,.018,h-.13))
            for dx in (-.055,.055):rod('Weathered brass',(x+dx,6.488,floor+z+h*.32),(x+dx,6.447,floor+z+h*.32),.009,n=12)
            rod('Weathered brass',(x-.065,6.447,floor+z+h*.32),(x+.065,6.447,floor+z+h*.32),.010,n=12)
        for side in [-1,1]:
            box('Painted dresser',(x+side*.456,6.518,floor+.46),(.038,.044,.774))

def kitchen_shelves(styled=True):
    group('Cabinet | open racks and brackets')
    for i,h in enumerate((1.46,1.97,2.43)):
        x=-1.49+i*.080;span=2.10-i*.15
        box('Warm oak',(x,7.050,floor+h),(span,.38,.056))
        for side in [-1,1]:
            xx=x+side*(span/2-.15)
            bar('Worn oak',(xx,7.18,floor+h-.215),(xx,6.91,floor+h-.029),.046,.054)
    if not styled:
        return
    for x,z,r,h,m in [(-2.24,1.49,.115,.168,'Porcelain'),(-1.91,1.49,.092,.229,'Celadon'),(-.85,1.49,.102,.180,'Earthenware'),(-1.96,2.0,.115,.235,'Porcelain'),(-1.51,2.0,.083,.164,'Porcelain'),(-.74,2.0,.118,.166,'Celadon'),(-2.01,2.46,.090,.21,'Celadon')]:
        vessel(x,7.06,floor+z,r,h,m)
        if m in ('Porcelain','Celadon'):
            spun('Warm oak',(x,7.06,floor+z+h),[(0,r*.73),(.02,r*.73),(.031,r*.60),(.041,r*.25),(.061,r*.24)])
