walk_blocks=[];window_panes=[]
mid_x=(east+west)/2;mid_y=(north+south)/2
group('Structure | plinth and floor')
box('Footing',(mid_x,mid_y,floor-.28),(width+.23,depth+.23,.48))
box('Floor',(mid_x,mid_y,floor-.045),(width+.19,depth+.19,.09))
def facade(label,p,axis,length,openings,outer):
    global front_door_leaf
    group('Structure | '+label);p=V((*p,floor));axis=V((*axis,0));out=V((*outer,0))
    def panel(m,s,h,w,d,t,offset=0):
        dims=(w,d,t) if abs(axis.x) else (d,w,t)
        box(m,p+axis*s+V((0,0,h))+out*offset,dims)
    def wall_section(s,h,w,t):
        if w<.001 or t<.001:return
        # The longitudinal walls finish at the inner face of their adjoining gables.
        if abs(axis.x):
            lo=max(s-w*.5,wall_t*.5);hi=min(s+w*.5,length-wall_t*.5)
            w=hi-lo;s=(lo+hi)*.5
        elif s-w*.5<.001 or s+w*.5>length-.001:
            lo=s-w*.5-(wall_t*.5 if s-w*.5<.001 else 0)
            hi=s+w*.5+(wall_t*.5 if s+w*.5>length-.001 else 0);w=hi-lo;s=(lo+hi)*.5
        panel('Limewash',s,h,w,wall_t,t)
        panel('Interior lime',s,h,w-.003,.014,t-.003,-wall_t*.5-.006)
    def wall_block(l,r):
        a=p+axis*l;b=p+axis*r;pad=wall_t*.5
        walk_blocks.append([min(a.x,b.x)-abs(out.x)*pad,max(a.x,b.x)+abs(out.x)*pad,min(a.y,b.y)-abs(out.y)*pad,max(a.y,b.y)+abs(out.y)*pad])
    last=0
    for l,r,b,t,door in openings+[(length,length,0,0,True)]:
        if l>last:
            wall_section((l+last)/2,wall/2,l-last,wall);wall_block(last,l)
        if r==l:break
        if b:
            wall_section((l+r)/2,b/2,r-l,b);wall_block(l,r)
        wall_section((l+r)/2,(wall+t)/2,r-l,wall-t)
        last=r
    for l,r,b,t,door in openings:
        group('Sash | '+label)
        w=r-l;mid=(l+r)/2
        for s in (l,r):panel('Sash oak',s,(b+t)/2,.105,.29,t-b+.12)
        for h in ((t,) if door else (b,t)):
            panel('Sash oak',mid,h,w+.24,.34,.105)
        if door:
            walk_blocks.append([door_x-w/2,door_x-w/2+.12,.005,1.02])
            # Inward-open plank door along the west jamb.
            center=p+axis*(l+.05)-out*.50+V((0,0,door_height*.5))
            box('Sea green',center,(.073,.98,door_height-.035))
            for i in range(3):
                shortened=i==1 and choices['frontDoorHandle']=='grab3d-door-handle'
                # Keep the latch stile clear of the rebated middle brace.
                span=.73 if shortened else .87
                box('Warm wood',center+V((.066,-.050 if shortened else 0,(i-1)*.78)),(.024,span,.061))
            front_door_leaf=center.copy()
            if choices['frontDoorHandle']=='legacy-porch-pull':
                rod('Brass',center+V((.09,-.31,-.07)),center+V((.16,-.31,-.07)),.036)
            continue
        window_panes.append([*(p+axis*mid+V((0,0,(b+t)/2))),w-.10,t-b-.10,0 if abs(axis.x) else pi/2])
        for end in (l-.145,r+.145):
            bar('Brass',p+axis*end-out*.13+V((0,0,t+.19)),p+axis*end-out*.315+V((0,0,t+.19)),.022)
        for s in (l+.065,r-.065,mid):panel('Blue paint',s,(b+t)/2,.056,.13,t-b)
        panel('Blue paint',mid,t-.52,w,.12,.05)
        for s in (l-.31,r+.31):
            panel('Sea green',s,(b+t)/2,.51,.105,t-b+.14,.17)
            for k in range(int((t-b)/.12)):
                panel('Blue paint',s,b+.075+k*.12,.41,.046,.035,.237)
        panel('Sash oak',mid,b-.065,w+.32,.51,.115,.10)
        # Full cloth curtains gathered to the jambs. Surfaces drape back toward the sill.
        for j in range(2):
            split=(l+.073,mid-.032) if j==0 else (mid+.032,r-.073)
            for low,high in ((b+.055,t-.552),(t-.49,t-.055)):
                panel('Casement glass',sum(split)*.5,(low+high)/2,split[1]-split[0],.006,high-low,.008)
        if label=='Sea elevation' and choices['seaCurtains']=='sea-open-linen':continue
        if label in ('Sea elevation','Kitchen elevation') or (label=='Porch elevation' and p.x+mid>-6):
            hang_linen(label,p,axis,out,l,r,b,t)
        else:
            for side,sgn in [(l,1),(r,-1)]:
                group('Curtains | '+label)
                def curtain(u,v):
                    span=.47+.13*cos(2*pi*v)+.16*v
                    q=p+axis*(side+sgn*(u*span-.13))-out*(.31+.048*cos(u*9*pi+.6*v)+.045*(1-v))+V((0,0,b+.105+v*(t-b+.074)+.03*cos(u*8*pi)*(1-v)))
                    return tuple(q)
                sheet('Linen',9,30,curtain,lambda u,v:(u*.8,v*1.8))
            bar('Brass',p+axis*(l-.18)-out*.31+V((0,0,t+.20)),p+axis*(r+.18)-out*.31+V((0,0,t+.20)),.036)
for face in elevations:facade(*face)
group('Structure | roof and gables')
rise=(ridge-wall)/mid_y
for x in (west,east):
    vs=[(x+d,y,floor+h) for d in (-wall_t/2,wall_t/2) for y,h in [(south-wall_t/2,wall),(north+wall_t/2,wall),(mid_y,ridge)]]
    mesh('Limewash',vs,[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)])
for side in (-1,1):
    a=V((0,mid_y,floor+ridge+.068));b=V((0,mid_y+side*(mid_y+.43),floor+wall+.068-.43*rise))
    q=Quaternion((1,0,0),-side*math.atan(rise));center=(a+b)*.5+V((mid_x,0,0))
    box('Roof lining',center,(width+.85,(b-a).length,.125),q)
    box('Slate',center+V((0,0,.125)),(width+.92,(b-a).length+.05,.11),q)
    box('Sea green',(mid_x,b.y,b.z),(width+.94,.115,.19))
    for k in range(11):
        x=west-.29+k*(width+.58)/10
        bar('Oak',(x,a.y,a.z-.13),(x,b.y,b.z-.13),.13,.17)
    for j in range(1,19):
        u=j/19
        box('Warm wood',(mid_x,mid_y+side*mid_y*u,floor+ridge-(ridge-wall)*u-.001),(width-.22,.014,.015))
group('Joinery | roof beams')
for x in (west+.17,mid_x,east-.16):
    box('Oak',(x,mid_y,floor+wall-.115),(.18,depth,.21))
    bar('Oak',(x,mid_y,floor+wall-.05),(x,mid_y,floor+ridge-.09),.125)
box('Oak',(mid_x,mid_y,floor+ridge-.115),(width+.37,.18,.215))
for y in (south,north):box('Oak',(mid_x,y,floor+wall-.04),(width+.16,.21,.16))
group('Joinery | folded ridge flashing')
for side in [-1,1]:
    box('Slate',(mid_x,mid_y+.082*side,floor+ridge+.222),(width+.95,.20,.037),Quaternion((1,0,0),-side*math.atan(rise)))
# Flue penetrates the roof directly above the west-wall hearth.
group('Chimney and eaves')
flue_x=-8.87;flue_y=5.82
box('Footing',(flue_x,flue_y,floor+4.38),(.68,.65,1.58))
box('Ivory',(flue_x,flue_y,floor+5.18),(.81,.77,.12))
for dx in (-.16,.16):spun('Earthenware',(flue_x+dx,flue_y,floor+5.24),[(0,.124),(.23,.10),(.29,.14),(.35,.13)])
group('Pergola | garden porch')
box('Footing',(-6.05,-1.51,2.48),(4.17,3.1,.27));box('Floor',(-6.05,-1.5765,2.645),(4.17,2.957,.07))
for x in (-8,-4.1):
    for y in (-2.94,-.34):
        box('Footing',(x,y,2.77),(.31,.31,.26))
        box('Oak',(x,y,4.10),(.16,.17,2.61))
        for z in (4.88,5.28):rod('Wood pegs',(x,y-.095,z),(x,y+.095,z),.017,n=12)
        for dx in ((1 if x<-6 else -1)*.59,):
            bar('Oak',(x,y,4.79),(x+dx,y,5.35),.095,.115)
        bar('Oak',(x,y,4.82),(x,y+(.54 if y<-1 else -.54),5.36),.10)
for y in (-2.94,-.35):box('Oak',(-6.05,y,5.40),(4.38,.17,.22))
box('Oak',(-5,-1.55,5.46),(.14,2.66,.115))
for k in range(10):box('Oak',(-8.13+k*.456,-1.58,5.53),(.087,3.41,.145))
for i in range(3):box('Footing',(-6.61,-3.13-i*.21,2.58-i*.052),(1.56,.29,.13))
# Tables, trestles, chairs and ceramics.
def table(x,y,z,w,d,h,label):
    group('Furniture | '+label)
    walk_blocks.append([x-w*.5,x+w*.5,y-d*.5,y+d*.5])
    for j in range(4):box('Cabinet oak',(x,y-d*.5+(j+.5)*d/4,z+h),(w,d/4-.008,.073))
    for a in (-1,1):
        for b in (-1,1):box('Warm wood',(x+a*(w/2-.13),y+b*(d/2-.12),z+h/2),(.073,.073,h))
    for a in (-1,1):box('Oak',(x,y+a*(d/2-.12),z+h-.10),(w-.18,.055,.14))
def chair(x,y,z,angle):
    walk_blocks.append([x-.24,x+.24,y-.24,y+.24])
    def pt(dx,dy,dz):return (x+dx*cos(angle)-dy*sin(angle),y+dx*sin(angle)+dy*cos(angle),z+dz)
    q=Quaternion((0,0,1),angle)
    box('Warm wood',pt(0,0,.45),(.44,.44,.07),q)
    for dx in (-.18,.18):
        for dy in (-.16,.16):
            bar('Oak',pt(dx*1.24,dy*1.28,0),pt(dx,dy,.44 if dy<0 else .94),.045)
    for dx in (-.10,0,.10):bar('Oak',pt(dx,.16,.52),pt(dx,.18,.92),.032)
    box('Warm wood',pt(0,.17,.91),(.46,.058,.088),q)
def vessel(x,y,z,r,h,m='Ivory'):
    spun(m,(x,y,z),[(0,r*.6),(.05*h,r*.71),(.37*h,r),(.65*h,r*.96),(.92*h,r*.61),(h,r*.69),(h,r*.52),(.91*h,r*.49)])
table(-5.0,-1.51,floor,1.13,.73,.75,'breakfast under roses')
for y,an in [(-2.17,pi),(-.82,0)]:chair(-5.02,y,floor,an)
vessel(-5.03,-1.53,floor+.80,.127,.23,'Blue paint')
if choices['coffeeTable']=='legacy-pegged-coffee-table':living_table()
dining_suite()
# Sideboard with recessed fronts, plates, shelves, sink and towel.
group('Cabinet | sea glass kitchen')
kitchen_joinery()
for x,w in [(-5.668,1.634),(-2.7825,2.695)]:
    box('Cabinet oak',(x,6.89,floor+.92),(w,.86,.10))
for y,d in [(6.54,.16),(7.22,.20)]:box('Cabinet oak',(-4.49,y,floor+.92),(.72,d,.10))
box('Ivory',(-4.49,6.87,floor+.897),(.75,.55,.047))
for x in [-4.85,-4.13]:box('Ivory',(x,6.87,floor+.932),(.043,.55,.073))
for y in [6.615,7.125]:box('Ivory',(-4.49,y,floor+.932),(.72,.043,.073))
box('Porcelain',(-4.49,6.544,floor+.861),(.79,.145,.235))
kitchen_shelves()
# Preserve the established exterior random seed stream after replacing the old book layout.
for _ in range(4):
    for _ in range(rng.randrange(5,12)):
        rng.choice(['Book blue','Book sage','Book rose','Honey','Warm wood']);U(.19,.37)
if choices['bookcase']=='legacy-window-bookcase':library_wall()
# Rounded upholstered seating with sewn, softly bulging cushions.
def cushion(m,c,dim,e=.39,angle=0):
    q=Quaternion((0,0,1),angle)
    def sp(n):return math.copysign(abs(n)**e,n)
    def at(u,v):
        lon=u*2*pi;lat=(v-.5)*pi
        return tuple(V(c)+q@V((dim[0]*.5*sp(cos(lat))*sp(cos(lon)),dim[1]*.5*sp(cos(lat))*sp(sin(lon)),dim[2]*.5*sp(sin(lat)))))
    sheet(m,12,32,at,lambda u,v:(u*3,v*1.1))
if choices['livingRug']=='rug-tidal-stripe':living_rug()
# Framed seascape and hearth against the west wall, stove pipe and warm opening.
group('Furniture | hearth and framed seascape')
box('Footing',(-8.88,5.82,floor+.63),(.58,1.63,1.24))
box('Iron',(-8.565,5.82,floor+.50),(.09,.92,.83));box('Glass lamp',(-8.512,5.82,floor+.50),(.012,.66,.50))
box('Oak',(-8.83,5.82,floor+1.30),(.79,1.81,.14))
rod('Iron',(-8.87,5.82,floor+1.37),(-8.87,5.82,floor+4.18),.115)
box('Oak',(west+.16,1.11,floor+1.97),(.11,1.15,.79));box('Marine print',(west+.225,1.11,floor+1.97),(.018,1.01,.65))
# Pendant basket: woven meridians and hoops, closed bulb visible from below.
def pendant(x,y,top,base,r):
    group('Joinery | woven pendants')
    rod('Iron',(x,y,top),(x,y,base+.38),.012)
    prof=[(0,r),(.08,r*.98),(.19,r*.83),(.31,r*.49),(.36,r*.20)]
    for k in range(26):
        angle=k*2*pi/26
        for (h,a),(hh,b) in zip(prof,prof[1:]):
            rod('Honey',(x+cos(angle)*a,y+sin(angle)*a,base+h),(x+cos(angle+.065)*b,y+sin(angle+.065)*b,base+hh),.009,n=5)
    for j in range(6):
        h=.054*j;rj=r*(1-.63*(h/.33)**1.6)
        for i in range(24):
            a=i*2*pi/24;b=(i+1)*2*pi/24
            rod('Honey',(x+cos(a)*rj,y+sin(a)*rj,base+h),(x+cos(b)*rj,y+sin(b)*rj,base+h),.008,n=4)
    spun('Glass lamp',(x,y,base+.075),[(0,.025),(.04,.073),(.11,.073),(.17,.037)])
pendant(-5,-1.55,5.45,4.76,.225);pendant(-6.30,4.64,floor+ridge-(4.64-mid_y)*rise-.04,floor+2.10,.31)
group('Joinery | window seat and ledge')
box('Oak',(-2.93,-.27,floor+.68),(3.32,.64,.12))
for x in (-4.25,-1.67):
    bar('Oak',(x,-.12,floor+.28),(x,-.44,floor+.67),.086)
# Striped runner draped over the front sill beneath the casement.
for k in range(26):
    def runner(u,v):
        return (-2.82+(k+v)*.031,-.03-.58*min(1,u/.66)-.025*cos(v+k*.53),floor+.76-max(0,u-.66)*.91+.009*sin(k*.7))
    sheet('Stripes' if k%8 in (2,3,4) else 'Linen',1,12,runner)
group('Joinery | seaward skirting')
for x in (west+.14,east-.14):box('Ivory',(x,mid_y,floor+.08),(.041,depth-.29,.16))
box('Ivory',(mid_x,north-.14,floor+.08),(width-.28,.04,.16))
for left,right in [(west+.14,door_x-door_width/2-.08),(door_x+door_width/2+.08,east-.14)]:
    box('Ivory',((left+right)/2,.14,floor+.08),(right-left,.04,.16))
# Quoin stones and eave brackets break the sunlit corners.
group('Joinery | limewashed corner stones')
for x in [west+.007,east-.007]:
    for y in [south+.012,north-.012]:
        for j in range(8):
            if j in (2,5):continue
            sx=-1 if x<mid_x else 1;sy=-1 if y<mid_y else 1
            broad=.37 if j%2 else .26;short=.23 if j%2 else .34
            # Two returns on the exterior faces. Keep the interior plaster arris continuous.
            z=floor+.18+j*.39
            box('Footing',(x-sx*(broad/2-.13),y+sy*.134,z),(broad,.059,.233))
            box('Footing',(x+sx*.134,y-sy*(short/2-.10),z),(.056,short,.232))
