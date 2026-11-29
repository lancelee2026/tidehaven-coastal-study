import * as T from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {GLTFExporter} from 'three/addons/exporters/GLTFExporter.js';
import {KTX2Loader} from 'three/addons/loaders/KTX2Loader.js';
import {MeshoptDecoder} from 'three/addons/libs/meshopt_decoder.module.js';
import * as utils from 'three/addons/utils/WebGLTextureUtils.js';
const r=new T.WebGLRenderer();const k=new KTX2Loader().setTranscoderPath('/conversion/basis/').detectSupport(r);
const loader=new GLTFLoader().setKTX2Loader(k).setMeshoptDecoder(MeshoptDecoder);
window.decode=async (name,materialSize=1024)=>{
 const g=await loader.loadAsync('/conversion/'+name+'.glb');
 const exporter=new GLTFExporter().setTextureUtils(utils);
 const data=await exporter.parseAsync(g.scene,{binary:true,maxTextureSize:materialSize});
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([data]));a.download=name+'.glb';a.click();
};
