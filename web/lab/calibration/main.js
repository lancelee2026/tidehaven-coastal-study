import * as T from 'three';
import {captureLinear, encodeDisplay} from '../../engine/linear-capture.js';
import {loadPhysicalSkies} from '../../engine/physical-sky.js';
import {mountFixture} from './fixtures.js';

const response = await fetch('/lab/calibration/scenes.json');
if (!response.ok) throw new Error('标准件定义不可用');
const source = await response.arrayBuffer();
const config = JSON.parse(new TextDecoder().decode(source));
async function sha256(data) {
  return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',data)),
    x=>x.toString(16).padStart(2,'0')).join('');
}
const sampleSignature = await sha256(source);
const skySource = await (await fetch('/lab/calibration/sky-index.json')).arrayBuffer();
const skySignature = await sha256(skySource);
const layouts = Object.entries(config.scenes)
  .filter(([,scene])=>scene.transport)
  .flatMap(([key,scene]) => scene.transport.bakeCases?.map(condition=>key+'-'+condition) ?? [key]);
const fields = Object.fromEntries(await Promise.all(layouts.map(async key=>{
  const [index,binary] = await Promise.all([fetch('/lab/calibration/'+key+'-field.json'),
    fetch('/lab/calibration/'+key+'-field.rgba16f')]);
  if (!index.ok || !binary.ok) throw new Error('缺少标准件光场 · '+key);
  const [meta,buffer] = await Promise.all([index.json(),binary.arrayBuffer()]);
  if (meta.fixtureSHA256 !== sampleSignature || meta.sha256 !== await sha256(buffer) ||
      (meta.skySHA256 && meta.skySHA256 !== skySignature)) {
    throw new Error('标准件光场失效 · '+key);
  }
  return [key,buffer];
})));
const skies = await loadPhysicalSkies('/lab/calibration/');
const [width, height] = config.resolution;
const flags = new URLSearchParams(location.search);
const renderer = new T.WebGLRenderer({antialias: false, powerPreference: 'high-performance'});
renderer.setSize(width, height, false);
renderer.outputColorSpace = T.SRGBColorSpace;
const gl = renderer.getContext();
const gpu = gl.getExtension('WEBGL_debug_renderer_info');
const report = {
  revision: T.REVISION,
  renderer: gpu ? gl.getParameter(gpu.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
  format: 'RGBA32F / Linear-sRGB / little-endian / top-down',
  width, height,
};

const sceneSelect = document.querySelector('#scene');
const caseSelect = document.querySelector('#condition');
const channel = document.querySelector('#channel');
const status = document.querySelector('#status');
const display = document.querySelector('#display').getContext('2d');
for (const [key, value] of Object.entries(config.scenes)) sceneSelect.add(new Option(value.label, key));
sceneSelect.value = config.scenes[flags.get('scene')] ? flags.get('scene') : 'color';

let latest;
function measure(scene, condition, component = 'default') {
  const definition = config.scenes[scene];
  if (!definition?.cases[condition]) throw new Error('Unknown fixture: ' + scene + '/' + condition);
  const fieldCase = definition.transport?.fieldForCase?.[condition] ?? condition;
  const laboratoryField = fields[scene+'-'+fieldCase] ?? fields[scene];
  const fixture = mountFixture(definition, condition, renderer, width, height, component, skies, laboratoryField);
  try {
    const pixels = captureLinear(renderer, fixture.scene, fixture.camera, width, height);
    return {pixels, points: {centre: [.5, .5], ...fixture.samples}};
  } finally {
    fixture.dispose();
  }
}
function update() {
  try {
    latest = measure(sceneSelect.value, caseSelect.value, channel.value);
    display.putImageData(new ImageData(encodeDisplay(latest.pixels), width, height), 0, 0);
    status.textContent = width + ' × ' + height + ' · 线性浮点读回 · 固定 0 EV、Reinhard / sRGB';
    document.body.dataset.ready = '';
    delete document.body.dataset.failed;
  } catch (error) {
    delete document.body.dataset.ready;
    document.body.dataset.failed = '';
    status.textContent = '测量失败 · ' + error.message;
    console.error(error);
  }
}
function selectScene(condition) {
  const keys = Object.keys(config.scenes[sceneSelect.value].cases);
  caseSelect.replaceChildren(...keys.map(key => new Option(key, key)));
  caseSelect.value = keys.includes(condition) ? condition : keys[0];
  update();
}
sceneSelect.onchange = () => selectScene();
caseSelect.onchange = channel.onchange = update;
selectScene(flags.get('case'));
if (flags.has('inspect')) window.te03 = {report, config, measure, get latest() { return latest; }};
