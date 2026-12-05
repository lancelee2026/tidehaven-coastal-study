extends RefCounted

const MASK := 0xffffffff
const SIZE := 32
var coast_grid := PackedFloat32Array()

static func hash32(x: int,z: int) -> int:
	var n := ((x*374761393) ^ (z*668265263)) & MASK
	n = ((n ^ (n >> 13))*1274126177) & MASK
	return n ^ (n >> 16)

static func noise(x:int,z:int)->float:
	return hash32(x,z)/4294967296.0

static func field(x:float,z:float)->float:
	var i:=floori(x)
	var j:=floori(z)
	var u:=smoothstep(0,1,x-i)
	var v:=smoothstep(0,1,z-j)
	return lerpf(lerpf(noise(i,j),noise(i+1,j),u),lerpf(noise(i,j+1),noise(i+1,j+1),u),v)

static func bed_vertex(x:float,z:float)->float:
	var shelves:=field(x*.029+8.6,z*.031-3.4)
	var dunes:=field(x*.102,z*.094)
	var gravel:=field(x*.28-6.2,z*.31+4.3)
	var ridge:=sin(x*.22+z*.15+2.2*dunes)
	var deep:=-15.1+(shelves-.5)*6.5+(dunes-.5)*2.7+(gravel-.5)*.46+ridge*.44
	var d:=sqrt((x-.8)**2+(z-38)**2)
	if d>=20: return deep
	var t:=maxf(0,(d-8.8)/11.2)
	return lerpf(5.94+(dunes-.5)*.4+(gravel-.5)*.21+ridge*.1,deep,t*t*t*(t*(t*6-15)+10))

func vertex(x:int,z:int)->float:
	var bed:=bed_vertex(x,z)
	if coast_grid.is_empty() or absi(x)>90 or z < -20 or z>160:return bed
	return coast_grid[(z+20)*181+x+90]

func height(x:float,z:float)->float:
	var i:=floori(x)
	var j:=ceili(z)
	var u:=x-i
	var v:=j-z
	var b:=vertex(i+1,j)
	var c:=vertex(i,j-1)
	if u+v<=1: return vertex(i,j)*(1-u-v)+b*u+c*v
	return vertex(i+1,j-1)*(u+v-1)+c*(1-u)+b*(1-v)

static func authored(x:float,z:float)->bool:
	return absf(x)<47 and z>-126 and z<63

static func oasis(tx:int,tz:int)->Dictionary:
	var gx:=floori(tx*.5)
	var gz:=floori(tz*.5)
	var primary:=floori(noise(gx-713,gz+391)*4)
	if tx-2*gx+2*(tz-2*gz)!=primary and noise(tx+337,tz-49)>.12+.35*field(tx*.29,tz*.29):return {}
	var x:=tx*32+12+8*noise(tx+801,tz-495)
	var z:=tz*32+12+8*noise(tx-907,tz+331)
	if authored(x,z):return {}
	var shape:=noise(tx-231,tz+808)
	var layout: String = "spur" if shape<.17 else ("split" if shape<.39 else ("ridge" if shape<.73 else "outcrop"))
	return {"tx":tx,"tz":tz,"x":x,"z":z,"turn":noise(tx+507,tz+683)*TAU,"layout":layout,"den":layout in ["spur","split"] and noise(tx+192,tz+731)<.21,"dolphins":noise(tx+316,tz-937)<.58}

static func plants(tx:int,tz:int)->Array:
	var result: Array=[]
	var slot:=0
	var bank:=floori(noise(tx+185,tz-288)*4)
	for row in 2:
		for col in 2:
			var gx:=tx*2+col
			var gz:=tz*2+row
			var sample:=func(s:int)->float:return noise(gx*37+s*17+84,gz*41-s*23)
			var cx:float=gx*16+4.9+6.2*sample.call(1)
			var cz:float=gz*16+4.8+6.4*sample.call(2)
			var heading:float=sample.call(3)*TAU
			var current:=field(gx*.34+6.3,gz*.34-8.5)
			var ridge:=current<.44
			var large:=current>.58
			var group: Array=[["kelp",0,.5,(.59 if ridge else .76)+sample.call(4)*.34,11],["grooved" if ridge else "branching",2.3,2.6,.57+sample.call(5)*.32,13],["seagrass",-1.2,3,1.28+sample.call(6)*.65,15]]
			if ridge:group.append(["branching",-.05,3.8,.59+sample.call(7)*.30,17])
			if large:group.append(["kelp",2.9,4.25,.50+sample.call(7)*.29,17])
			group.append(["seagrass",-.35,4.25,(.98 if large else 1.20)+sample.call(8)*.47,19])
			for p in group:
				var id:=slot
				slot+=1
				var gravel:=field(cx*.038+8.2,cz*.035-7.5)
				if not authored(cx,cz) and row*2+col!=bank and (gravel>.68 if p[0]=="seagrass" else gravel<.60):continue
				var yaw:float=heading+p[1]+(sample.call(p[4]+4)-.5)*.69
				result.append({"slot":id,"kind":p[0],"x":cx+cos(yaw)*p[2],"z":cz+sin(yaw)*p[2],"scale":p[3],"turn":sample.call(p[4])*TAU,"variety":floori(sample.call(p[4]+1)*3)})
	const FRINGE = [[-1.33,1.25,'seagrass',1.19], [1.58,1.72,'seagrass',1.23], [-1.84,-.1,'seagrass',1.41],    [-2.8,1.1,'seagrass',1.32], [-1.9,-1.3,'seagrass',1.1], [-3.3,-3.8,'kelp',.83],    [-2.7,-4.6,'grooved',.57], [-1.6,-6.3,'seagrass',1.45], [2.8,1.4,'seagrass',1.19],    [3.15,-.75,'seagrass',1.4], [2.4,-3.7,'seagrass',1.18], [3.3,-4.2,'kelp',.93],    [3,-6.0,'branching',.59], [-4.4,-2.5,'seagrass',1.25], [5.2,-3.9,'seagrass',1.5],    [.8,-7.8,'seagrass',1.6], [4.1,.35,'seagrass',1.05], [-2.4,-6.9,'kelp',.84],]
	for i in FRINGE.size():
		var p:Array=FRINGE[i]
		var x:float=.8+p[0]
		var z:float=38+p[1]
		if floori(x/32)==tx and floori(z/32)==tz:
			result.append({"slot":slot,"x":x,"z":z,"kind":p[2],"scale":p[3],"turn":i*1.74,"variety":i%3})
			slot+=1
	var site:=oasis(tx,tz)
	if not site.is_empty():
		for i in 5:
			var yaw:float=site.turn+(-.85 if i<3 else 1.63)+.66*noise(tx*11+i,tz+453)
			var radius:=6.7+3.2*noise(tx+i*13,tz-765)
			result.append({"slot":slot,"x":site.x+radius*cos(yaw),"z":site.z+radius*sin(yaw),"kind":"kelp" if i%2==0 else "branching","scale":1.2 if i%2==0 else .88,"turn":yaw,"variety":i%3})
			slot+=1
	return result

func arrays_at(id:Vector2i,step_m:=1)->Array:
	var cells:=32/step_m
	var halo:=cells+3
	var heights:=PackedFloat32Array()
	heights.resize(halo*halo)
	for j in halo:
		for i in halo:
			heights[j*halo+i]=vertex(id.x*32+(i-1)*step_m,(id.y+1)*32-(j-1)*step_m)
	var pos:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var ix:=PackedInt32Array()
	for j in cells+1:
		for i in cells+1:
			var k:=(j+1)*halo+i+1
			var x:=id.x*32+i*step_m
			var z:=(id.y+1)*32-j*step_m
			pos.append(Vector3(x,heights[k],z))
			normals.append(Vector3(heights[k-1]-heights[k+1],2*step_m,heights[k+halo]-heights[k-halo]).normalized())
			uv.append(Vector2(x*.16,z*.16))
			if i<cells and j<cells:
				var a:=j*(cells+1)+i
				var c:=a+cells+1
				ix.append_array(PackedInt32Array([a,c,a+1,a+1,c,c+1]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=ix
	return arrays
