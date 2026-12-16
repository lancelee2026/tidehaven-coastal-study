"""One bounded, serial pass. No retries. A blocked guard ends the queue."""
import json,os,sys,subprocess,tempfile,time
from pathlib import Path
root=Path(__file__).resolve().parents[3]
os.chdir(root)
sys.path.insert(0,str(root/'tools/godot/ocean_energy_s1'))
from host_telemetry import read_thermal,read_power
os.environ['TIDEHAVEN_THERM_HELPER']='/tmp/tidehaven-thermal-01/check_thermal'
for pair in sys.argv[1:]:
    case,side=pair.split('-')
    assert case in ['surface','reef','v09'] and side in ['on','off']
    started=time.time()
    stable=0
    for i in range(65):
        t=read_thermal();p=read_power()['powerMode']
        if t['thermalState'] not in ('nominal','fair') or t['pmsetThermWarn']!=False: sys.exit('STOP thermal')
        stable=stable+1 if t['thermalState']=='nominal' and p in ['AC_FULL','AC_CHARGING'] else 0
        if stable>=5:break
        time.sleep(5)
    if stable<5:sys.exit('no cool start')
    with tempfile.NamedTemporaryFile(prefix='oa01-log-',dir='/tmp',delete=False) as f:
        print(pair,round(time.time()-started,2),p,f.name,flush=True)
        result=subprocess.run(['bash','tools/godot/ocean_art_01_qa/run.sh',case,side],stdout=f,stderr=subprocess.STDOUT)
    log=Path(f.name).read_text()
    path=Path(log.splitlines()[0])
    print(path,result.returncode,flush=True)
    if 'SCRIPT ERROR' in log or result.returncode!=0:sys.exit('inspect run')
    d=json.loads((path/'run.json').read_bytes())
    s=json.loads((path/'supervisor.json').read_bytes())
    if d['stop'] or d['manifestErrors'] or s['stop'] or s['loggerExit']!=0 or len(d['windows'])!=1:sys.exit('review supervision')
    print(d['checks'],d['windows'][0]['fps'],flush=True)
