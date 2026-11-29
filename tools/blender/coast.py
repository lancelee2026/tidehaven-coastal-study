"""Shared coastal profile in metres. x points to sea and y follows the headland."""
import numpy as np
from plan import west,north
def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)
def shore(y):
    return 8.7+3.3*np.sin(y*.104-.30)+1.7*np.sin(y*.245+.4)+13*np.exp(-((y-37)/10)**2)+27*np.exp(-((y+78)/19)**2)
def height(x,y):
    d=shore(y)-x
    land=2.48*smooth(-.7,10.8,d)+.06*d
    land=np.minimum(land,2.48)+(.31*np.sin(y*.19)+.19*np.sin(x*.62+y*.33))*smooth(2,8,d)
    land+=smooth(13,30,d)*(2.5+.9*np.sin(y*.13)) + smooth(14,29,d)*.7*np.sin(x*.16+y*.08)
    land+=2.6*np.exp(-((y-40)/10)**2)*smooth(2,14,d)
    foundation=smooth(west-3.6,west-.22,x)*(1-smooth(.1,2.9,x))*smooth(-5,-2.7,y)*(1-smooth(north+.22,north+3.6,y))
    mainland=land*(1-foundation)+2.46*foundation
    # The headland rises from the continuous seabed. Its toe blends below the tide.
    u=np.clip((x-4)/53,0,1)
    cy=54-9*u+3.4*np.sin(u*5)
    half=7.25-2.25*u+.52*np.sin(x*.31)+.31*np.sin(x*.71)
    radius=np.sqrt(((y-cy)/half)**2+(np.maximum(0,x-50)/9.3)**2)
    crown=4.05-.95*u+.53*np.sin(x*.13)+.32*np.cos(x*.36)
    shoulder=1-smooth(.40,1.52,radius)
    promontory=-2.6+(crown+2.6)*shoulder+.23*np.sin(x*.92+y*.49)*shoulder*(1-shoulder)
    weight=smooth(-10,2,x)*smooth(1.72,.93,radius)
    return mainland+weight*np.maximum(0,promontory-mainland)
def trail(x,y):
    # Garden steps curve from the pergola to the sandy cove.
    u=np.clip((-y-1.6)/10.4,0,1)
    return np.abs(x-(-6.45+9.1*u*u*(3-2*u)))*(1 if np.isscalar(u) else np.ones_like(u))+np.maximum(0,y+1.8)+np.maximum(0,-12.5-y)

# The authoring field and browser walking surface use this identical triangulation.
xmin,xmax,ymin,ymax=-34.,70.,-38.,71.
nx,ny=239,211
gx=np.linspace(xmin,xmax,nx)
gy=np.linspace(ymin,ymax,ny)
grid_z=height(*np.meshgrid(gx,gy))
def surface_z(x,y):
    u=np.clip((x-xmin)*(nx-1)/(xmax-xmin),0,nx-1.000001)
    v=np.clip((y-ymin)*(ny-1)/(ymax-ymin),0,ny-1.000001)
    i=u.astype(int);j=v.astype(int);s=u-i;t=v-j
    a=grid_z[j,i];b=grid_z[j,i+1];c=grid_z[j+1,i+1];d=grid_z[j+1,i]
    return a+np.where(s>=t,s*(b-a)+t*(c-b),s*(c-d)+t*(d-a))
