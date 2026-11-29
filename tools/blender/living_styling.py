"""Ceramics, linens and everyday objects arranged around specific uses."""
def ceramic(m,x,y,z,r,h):
    spun(m,(x,y,z),[(0,r*.68),(.02*h,r*.73),(.12*h,r*.90),(.70*h,r),(.94*h,r*.99),(h,r*.95),(h,r*.86),(.88*h,r*.85),(.16*h,r*.69)],32)

def bowl(x,y,z,r,h,m='Porcelain'):
    spun(m,(x,y,z),[(0,r*.38),(.10*h,r*.53),(.34*h,r*.75),(.82*h,r*.96),(h,r),(.97*h,r*.94),(.76*h,r*.88),(.32*h,r*.63),(.22*h,r*.33)],42)

def handled_cup(x,y,z,m='Porcelain',angle=0):
    ceramic(m,x,y,z,.052,.078)
    n=V((cos(angle),sin(angle),0));c=V((x,y,z+.042))+n*.049
    def at(a):return c+n*(.030*sin(a))+V((0,0,.030*cos(a)))
    for j in range(13):rod(m,at(j*pi/13),at((j+1)*pi/13),.005,n=8)
    spun('Sash oak',(x,y,z+.056),[(0,.041),(.003,.042)],28)

def tray(x,y,z,r):
    for j in range(11):
        radius=r*(j+1)/11
        for k in range(36):
            a=k*pi/18;b=(k+1)*pi/18
            rod('Canvas cord',(x+radius*cos(a),y+radius*sin(a),z+.002*sin(j+k)),(x+radius*cos(b),y+radius*sin(b),z+.002*sin(j+k+1)),.0029,n=5)

if choices['diningTable']=='legacy-turned-dining-table':
    group('Furniture | dining table settings')
    def dining_runner(u,v):
        y=(v-.5)*1.23;fold=.008*cos(u*pi*6+v*.7);over=abs(y)-.435
        return -6.30+(u-.5)*.365,4.64+y,floor+.797+fold-min(.15,max(0,over)*.91)
    sheet('Deck stripe',38,25,dining_runner,lambda u,v:(u*.94,v*.66))
    for side in (0,1):
        for j in range(26):
            x,y,z=dining_runner((j+.5)/26,side)
            rod('Canvas cord',(x,y,z),(x+.006*sin(j*4),y+(side*2-1)*.013,z-.034-.011*sin(j)),.0022,.0011,5)
    for i,(x,y) in enumerate([(-6.88,4.57),(-5.76,4.79)]):
        tray(x,y,floor+.790,.149)
        bowl(x,y,floor+.797,.123,.020)
        bowl(x,y,floor+.816,.085,.019,'Celadon')
        bar('Weathered brass',(x+.167,y-.072,floor+.792),(x+.167,y+.091,floor+.792),.010)
        if i==0:handled_cup(x+.144,y+.191,floor+.792,'Celadon',1.5)
    bowl(-6.29,4.57,floor+.812,.150,.074,'Worn oak')
    for i,(xx,yy,m) in enumerate([(-6.36,4.584,'Honey'),(-6.27,4.63,'Book rose'),(-6.21,4.56,'Honey'),(-6.33,4.51,'Earthenware'),(-6.26,4.56,'Honey')]):
        z=floor+.900+(.037 if i==4 else 0)
        cushion(m,(xx,yy,z),(.089,.077,.071),.83,i*.67)
        rod('Warm wood',(xx,yy,z+.028),(xx+.008,yy-.006,z+.053),.004,n=7)
    vessel(-6.36,4.93,floor+.810,.076,.221,'Porcelain')
    # Bright dried stems in the dining pitcher; each stem joins the bouquet.
    for j in range(9):
        angle=j*2.40;radius=.025+.01*(j%4);xx=-6.36+cos(angle)*radius;yy=4.93+sin(angle)*radius
        z=floor+1.09+.024*(j%4)
        rod('Meadow green',(-6.36,4.93,floor+.970),(xx,yy,z),.0025,n=5)
        for k in range(6):
            a=k*pi/3
            cushion('Ivory',(xx+.011*cos(a),yy+.011*sin(a),z),(.019,.010,.005),.70,a)
        cushion('Honey',(xx,yy,z+.003),(.012,.012,.009),.79)
if choices['coffeeTable']=='legacy-pegged-coffee-table':
    group('Furniture | coffee table keepsakes')
    # Narrow cloth fold and stitched edges leave the open book and vase on distinct surfaces.
    def table_linen(u,v):
        x=-3.52+u*.62;y=3.16+(v-.5)*.43
        return x,y,floor+.470+.006*sin(v*12*pi+u*4)-max(0,1-u/.20)*.12
    sheet('Sprig cotton',26,20,table_linen,lambda u,v:(u*.82,v*.61))
    for side in (0,1):
        for j in range(18):rod('Cushion piping',table_linen(j/18,side),table_linen((j+1)/18,side),.0028,n=5)
    for i,m in enumerate(('Book blue','Book sage')):
        a=Quaternion((0,0,1),.14-i*.21);c=(-2.86,3.96,floor+.485+i*.033)
        box(m,c,(.244,.177,.027),a)
        box('Ivory',c,(.229,.164,.015),a)
    bowl(-2.78,3.43,floor+.468,.106,.039,'Celadon')
    for x,y,z,a in [(-2.80,3.41,.497,.42),(-2.77,3.455,.496,.30),(-2.755,3.40,.501,-.51)]:
        cushion('Brushed glass',(x,y,floor+z),(.043,.03,.018),.62,a)
    tray(-2.69,3.66,floor+.469,.110)
# Sea window sill. Keep the middle of the view open.
group('Furniture | sea sill objects')
box('Warm oak',(-.199,3.66,floor+.714),(.187,4.64,.046))
vessel(-.197,5.26,floor+.738,.084,.140,'Celadon')
bowl(-.193,2.17,floor+.739,.084,.033,'Porcelain')
for i in range(4):
    x=-.196+.025*sin(i*4);y=2.14+.037*cos(i*3)
    cushion('Ivory',(x,y,floor+.788),(.044,.037,.024),.63,i*.9)
# The leaned framed sketches and shelf top frame the blank plaster above the sofa wall.
group('Furniture | reading wall marine prints')
def sea_frame(y,z,w,h):
    x=-.164
    box('Warm oak',(x,y,floor+z),(.047,w,h))
    box('Porcelain',(x-.029,y,floor+z),(.013,w-.050,h-.047))
    box('Marine print',(x-.038,y,floor+z),(.009,w-.100,h-.109))
sea_frame(.63,3.045,.63,.45)
sea_frame(6.71,2.31,.51,.61)
# A painted cream tray, prep jars and mugs at hand height.
group('Cabinet | kitchen prep and crockery')
for j,(x,y,h,m) in enumerate([(-5.77,6.91,.235,'Celadon'),(-5.36,7.07,.194,'Porcelain'),(-1.20,7.06,.145,'Earthenware')]):
    ceramic(m,x,y,floor+.973,.064+j*.005,h)
    spun('Worn oak',(x,y,floor+.973+h),[(0,.067),(.017,.067),(.027,.049),(.042,.022)],30)
for i,(x,y) in enumerate([(-1.84,6.94),(-1.65,6.98),(-1.47,6.91)]):
    handled_cup(x,y,floor+.975,'Porcelain' if i!=1 else 'Celadon',i*1.16)
# Serving board on the counter with an uncut lemon.
box('Worn oak',(-5.63,6.62,floor+.980),(.372,.203,.022),Quaternion((0,0,1),.13))
cushion('Honey',(-5.54,6.64,floor+1.038),(.102,.073,.082),.88,-.42)
