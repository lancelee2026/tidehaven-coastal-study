from pathlib import Path
from PIL import Image
import numpy as np,subprocess
root=Path(__file__).resolve().parents[2];src=root/'art/source/kloofendal.jpg'
if not src.exists():
    subprocess.run(['curl','-fsSL','--max-time','120','https://dl.polyhaven.org/file/ph-assets/HDRIs/extra/Tonemapped%20JPG/kloofendal_48d_partly_cloudy_puresky.jpg','-o',str(src)],check=True)
a=Image.open(src).convert('RGB');a.thumbnail((4096,2048));a=np.array(a,dtype=np.float32)/255
sky=np.clip((a[:,:,2]-a[:,:,0]-.008)*5.8,0,1)
# Shift the photographic panorama's blue response toward coastal daylight while preserving cloud relief.
day=np.clip(a*np.array([.94,1.06,1.13])+np.array([.024,.044,.052])+sky[:,:,None]*np.array([.006,.122,.118]),0,1)
Image.fromarray(np.uint8(day*255)).save(root/'web/assets/clouds.jpg',quality=91)
y=a@np.array([.23,.57,.20]);night=(np.array([.037,.075,.137])+np.sqrt(y[:,:,None])*np.array([.24,.30,.35]))
Image.fromarray(np.uint8(night*255)).save(root/'web/assets/squall.jpg',quality=90)
