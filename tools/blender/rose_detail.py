"""Curved rose leaflets, petioles, midribs and layered old-garden-rose blooms."""
mat('Rose foliage','74804b',rough=.73)
mat('Young leaf','82904e',rough=.76)
mat('Leaf rib','889454',rough=.84)
for shade,tone in [('Pearl','f5d9c4'),('Blush','dfaaac'),('Coral','d29396')]:mat('Rose '+shade,tone,rough=.82)
rr=random.Random(1590)
def rose_leaf(p,ang,l,w,pitch):
    p=V(p);along=V((cos(ang),sin(ang),pitch));side=V((-sin(ang),cos(ang),0))
    def point(u,v):
        q=sin(pi*v)**.75*(1+.075*cos(v*14*pi))
        return tuple(p+along*(v*l)+side*((u-.5)*2*w*q)+V((0,0,l*(.14*sin(v*pi)-.19*v*v)-abs(u-.5)*w*q*.58)))
    sheet(rr.choice(['Rose foliage','Rose foliage','Young leaf']),12,4,point)
    for i in range(3):rod('Leaf rib',point(.5,i/3),point(.5,(i+1)/3),.0016,.0008,5)
def garden_rose(p,r):
    p=V(p);phase=rr.uniform(0,6.28)
    # Petals fold upwards near the heart and open outward at the rim.
    for ring,count in enumerate((6,5,4)):
        for j in range(count):
            a=phase+2*pi*j/count+.52*ring;along=V((cos(a),sin(a),rr.uniform(-.16,.18)));side=V((-sin(a),cos(a),0))
            length=r*(1-ring*.23);w=r*(.61-ring*.10)
            def petal(u,v):
                q=2*u-1;spread=sin(pi*(.035+.93*v))**.59
                return tuple(p+along*(v*length)+side*(q*w*spread)+V((0,0,r*(ring*.12+.47*v-.26*v*v+.23*q*q*spread))))
            sheet(('Rose Blush','Rose Pearl','Rose Coral')[(ring+j//3)%3],5,7,petal)
def roses(path):
    prev=None
    for j,pt in enumerate(path):
        p=V(pt)
        if prev is not None:rod('Bark',prev,p,.017,.014,8,pick(barks))
        prev=p
        for i in range(2):
            a=j*2.39996+i*2.8+rr.uniform(-.27,.27);s=rr.uniform(.11,.20)
            twig=p+V((cos(a)*s,sin(a)*s,rr.uniform(.045,.12)))
            rod('Rose foliage',p,twig,.004,.002,6)
            for k,sign in enumerate((-1,1)):
                rose_leaf(p.lerp(twig,.53+k*.13),a+sign*.89,rr.uniform(.068,.11),rr.uniform(.019,.033),rr.uniform(-.34,.43))
            rose_leaf(twig,a,.09,.031,.12)
            if rr.random()<.145:garden_rose(twig,rr.uniform(.036,.059))
