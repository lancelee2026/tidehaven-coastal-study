"""Ventilated shutters, seated chimney masonry and the pocket door."""
import math
import random
from mathutils import Vector
from plan import elevations, floor, depth, ridge, wall


def shutters(d):
    paint=d.material('coastal shutter enamel',(.077,.133,.113),.69)
    slats=d.material('shutter slats',(.092,.157,.129),.67)
    metal=d.material('blackened shutter hardware',(.046,.060,.052),.49,.62)
    for label,(x,y),axis,_,openings,out in elevations:
        origin=Vector((x,y,floor))
        span=Vector((*axis,0))
        normal=Vector((*out,0))
        for finish in ('Blue paint','Sea green'):
            name='Sash | '+label+' · '+finish
            if name in d.original:
                d.preserve(name,lambda p:(p-origin).dot(normal)<.107)

        across='Y' if axis[0] else 'X'
        def item(mat,s,z,width,thickness,height,offset=.174,lean=0.):
            dims=(width,thickness,height) if axis[0] else (thickness,width,height)
            at=origin+span*s+Vector((0,0,z))+normal*offset
            spin='X' if across=='Y' else 'Y'
            d.box('shutters',mat,at,dims,spin,lean*(out[1] if across=='Y' else -out[0]))
        for left,right,bottom,top,door in openings:
            if door:
                continue
            for center,hinge in ((left-.31,1),(right+.31,-1)):
                for side in (-1,1):
                    item(paint,center+.228*side,(top+bottom)/2,.055,.073,top-bottom+.13)
                for height in (bottom-.036,top+.036):
                    item(paint,center,height,.455,.073,.057)
                interval=top-bottom
                count=round(interval/.067)
                for i in range(count):
                    z=bottom+interval*(i+.50)/count
                    item(slats,center,z,.409,.070,.023,.170,-.43)
                for z in (bottom+.205,top-.205):
                    item(metal,center+hinge*.175,z,.163,.017,.031,.224)
                    at=origin+span*(center+hinge*.254)+normal*.225+Vector((0,0,z))
                    d.rod('shutter hinge',metal,at-Vector((0,0,.036)),at+Vector((0,0,.037)),.012,10)
                item(metal,center-hinge*.195,bottom+.17,.048,.028,.042,.224)


def chimney(d):
    for finish in ('Footing','Ivory','Earthenware'):
        d.retired.add('Chimney and eaves · '+finish)
    stone=d.reuse('Footing')
    mortar=d.material('masonry lime joints',(.143,.137,.116),.93)
    cement=d.material('flue cap cement',(.271,.244,.199),.86)
    slate=d.material('lead roof flashing',(.080,.087,.089),.66,.25)
    clay=d.material('fired flue clay',(.357,.139,.077),.76)
    soot=d.material('flue soot',(.015,.013,.011),.99)
    x,y=-8.87,5.82
    d.box('chimney backing',mortar,(x,y,7.03),(.642,.604,1.55))
    rs=random.Random(6141)
    for row in range(11):
        z=6.34+row*.143
        for side in (-1,1):
            # Alternate the longer corner stone on each course.
            for i in range(3):
                offset=(i-1)*.217
                d.box('chimney courses',stone,(x+offset,y+side*.297,z),(.215,.063,.129),'Z',rs.uniform(-.013,.013))
                d.box('chimney courses',stone,(x+side*.308,y+offset*.91,z),(.069,.197,.129),'Z',rs.uniform(-.013,.013))
    d.box('chimney drip course',cement,(x,y,7.854),(.77,.73,.095))
    d.box('chimney cap',cement,(x,y,7.917),(.818,.774,.051))
    for side in (-1,1):
        p=(x+side*.165,y,7.943)
        d.radial('open clay flues',clay,p,[(0,.118),(.046,.112),(.227,.101),(.275,.120),
                   (.316,.120),(.316,.086),(.274,.086),(.066,.083)],48)
        d.radial('open clay flues',soot,p,[(.055,.080),(.055,0.)],40)
    def tile_z(q):
        return floor+ridge-(ridge-wall)*abs(2*q/depth-1)+.182
    outer=[(x-.48,y-.47),(x+.48,y-.47),(x+.48,y+.47),(x-.48,y+.47)]
    inner=[(x-.345,y-.328),(x+.345,y-.328),(x+.345,y+.328),(x-.345,y+.328)]
    d.surface('lead upstand',slate,[(a,b,tile_z(b)+dz) for ring,dz in [(outer,.030),(inner,.083)] for a,b in ring],
              [(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)])


def pocket_door(d):
    for finish in ('Blue paint','Sea green','Brass'):
        d.retired.add('Structure | sleeping room · '+finish)
    frame=d.material('blue grey painted pocket door',(.137,.216,.217),.64)
    panel=d.material('recessed door panels',(.103,.165,.171),.72)
    dark=d.material('door shadowline',(.034,.061,.064),.81)
    brass=d.material('satin pull bronze',(.278,.167,.065),.32,.73)
    x,y=-9.252,4.92
    d.box('pocket door backing',dark,(x+.015,y,3.729),(.032,1.08,2.068))
    for s in (-1,1):
        d.box('pocket door stiles',frame,(x,y+s*.493,3.728),(.058,.106,2.073))
    for z,h in [(2.751,.116),(3.642,.124),(4.692,.143)]:
        d.box('pocket door rails',frame,(x,y,z),(.060,.897,h))
    for z,h in [(3.185,.748),(4.174,.927)]:
        d.box('recessed door panels',panel,(x+.012,y,z),(.037,.875,h))
        for s in (-1,1):
            d.box('pocket bead',frame,(x-.017,y+.437*s,z),(.020,.025,h+.02))
            d.box('pocket bead',frame,(x-.017,y,z+s*h*.50),(.020,.875,.024))
    d.box('recessed bronze flush pull',brass,(x-.034,4.48,3.708),(.012,.063,.145))
    d.box('pull finger recess',dark,(x-.041,4.48,3.707),(.004,.041,.106))
    d.box('recessed bronze flush pull',brass,(x-.044,4.499,3.708),(.010,.013,.093))
