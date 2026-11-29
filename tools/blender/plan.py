"""Cottage survey in Blender metres. Wall axes, sill openings and walking volumes."""
west,east,south,north=-12.85,0.,0.,7.35
width,depth=east-west,north-south
wall_t=.23
floor=2.68
wall,ridge=3.04,4.63
door_x=-6.48
door_width=1.08
door_height=2.17
eye=1.64
# Wall-local coordinates increase along +X or +Y.
elevations=[
 ('Porch elevation',(west,south),(1,0),width,
  [(-11.91-west,-10.23-west,.86,2.45,False),(door_x-west-door_width/2,door_x-west+door_width/2,0,door_height,True),(-4.59-west,-1.34-west,.79,2.59,False)],(0,-1)),
 ('Sea elevation',(east,south),(0,1),depth,[(1.34,5.98,.76,2.64,False)],(1,0)),
 ('Kitchen elevation',(west,north),(1,0),width,[(-11.9-west,-10.43-west,1.26,2.49,False),(-6.30-west,-3.92-west,1.19,2.47,False)],(0,1)),
 ('Garden elevation',(west,south),(0,1),depth,[(3.44,5.50,.90,2.48,False)],(-1,0))]

partition_x=-9.12
bedroom_front=2.16
bed_door=(3.16,4.30)
