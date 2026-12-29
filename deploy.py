"""Install the portable Deathrun overlay without importing another server's data."""
import argparse, csv, hashlib, json, os, shutil, subprocess, sys, tempfile
from pathlib import Path
from setup import install
import lzma, struct
from bootstrap import app, workshop, launcher, linux
from assets import restore, plan, packages, missing

root = Path(__file__).resolve().parent
game = root/'server/garrysmod'
bundle = root/'bundle'
addon = Path('addons/shaft_local')
folders = ('models','materials','resource','particles','sound')

def copy(src, dest, initial=False):
    if initial and dest.exists(): return
    dest.parent.mkdir(parents=True,exist_ok=True)
    if dest.exists() and dest.read_bytes()==src.read_bytes(): return
    with tempfile.NamedTemporaryFile(dir=dest.parent,delete=False) as f:
        tmp=Path(f.name)
        with src.open('rb') as s: shutil.copyfileobj(s,f)
    try: os.replace(tmp,dest)
    finally: tmp.unlink(missing_ok=True)

def manifest():
    path=root/'maps_verified.json'
    if not path.exists(): path=root/'diagnostics/maps_verified.json'
    rows=json.loads(path.read_text('utf8'))
    expected={r['name'].replace('deathrun_snowstone_v2_5','deathrun_snowstone'):r['id']
              for r in csv.DictReader((root/'maps.csv').open(encoding='utf-8-sig'))}
    if len(rows)!=30 or len(expected)!=30 or {r['map']:r['id'] for r in rows}!=expected:
        raise ValueError('Invalid map manifest')
    return rows

def check_maps(rows):
    missing=[]
    for r in rows:
        p=game/'maps'/(r['map']+'.bsp')
        if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=r['sha256']: missing.append(r)
    return missing

def mount_css():
    import re
    folder=root/'css/cstrike'
    if not (folder/'cstrike_pak_dir.vpk').is_file(): raise SystemExit('Missing CSS data')
    cfg=game/'cfg/mount.cfg'
    cfg.parent.mkdir(exist_ok=True,parents=True)
    data=cfg.read_bytes() if cfg.exists() else b'"mountcfg"\n{\n}\n'
    entry=b'\t"cstrike"\t"'+folder.as_posix().encode('utf8')+b'"'
    previous=re.search(rb'(?mi)^[ \t]*"cstrike"\s*"([^"]+)"',data)
    if previous:
        existing=Path(previous[1].decode('utf8'))
        if existing==folder or (existing/'cstrike_pak_dir.vpk').exists():return
        data=data[:previous.start()]+entry+data[previous.end():]
    else:
        pos=data.index(b'{',data.lower().index(b'"mountcfg"'))+1
        data=data[:pos]+b'\n'+entry+data[pos:]
    cfg.write_bytes(data)

def provision(offline=False,local_assets=False,validate=False):
    rows=manifest()
    if not offline:
        print('[1/4] Garrys Mod Dedicated Server',flush=True)
        app('server',4020,validate)
        print('[2/4] Counter-Strike Source',flush=True)
        app('css',232330,validate)
    if not (root/'server'/launcher).is_file(): raise SystemExit('Missing installed SRCDS')
    mount_css()
    need=check_maps(rows)
    if not offline:
        ids=[r['id'] for r in need if not next(packages(r['id']),None)]
        if not local_assets:
            inventory=plan()
            ids.extend(k for k,files in inventory.items() if not next(packages(k),None) and missing(game/addon,{k:files}))
        print(f'[3/4] Workshop: {len(ids)} packages to download, {len(need)} maps to install',flush=True)
        workshop(ids)
    for attempt in range(3):
        for r in need:
            try:
                list(install(r))
            except (lzma.LZMAError, struct.error, ValueError, OverflowError) as error:
                print('Invalid Workshop archive',r['id'],error,flush=True)
        need=check_maps(need)
        if not need or offline or attempt==2:break
        workshop([r['id'] for r in need])
    if need: raise SystemExit('Missing or changed BSP: '+', '.join(r['map'] for r in need))
    return rows

def deploy(rows,assets=None,offline=False):
    if not (bundle/addon/'lua/shaft_local/catalog.lua').is_file(): raise SystemExit('Missing bundle')
    camera=game/'gamemodes/sandbox/entities/weapons/gmod_camera.lua'
    if camera.is_file(): copy(camera,game/'lua/weapons/gmod_camera.lua',initial=True)
    for src in bundle.rglob('*'):
        if not src.is_file(): continue
        rel=src.relative_to(bundle)
        if linux and rel==Path('cfg/shaft.cfg') and not (game/rel).exists():
            cfg=src.read_text('utf8').replace('asset://garrysmod/html/shaft_deathrun/loading.html','')
            (game/rel).write_text(cfg,'utf8')
        else:
            copy(src,game/rel,rel.parts[0] in ('cfg','data'))
    if assets:
        for d in folders:
            src=assets/d
            if not src.is_dir(): raise SystemExit('Missing asset directory '+str(src))
            if src.resolve()!=(game/addon/d).resolve():
                shutil.copytree(src,game/addon/d,dirs_exist_ok=True)
    print('[4/4] Checking game content',flush=True)
    restore(game/addon,offline)
    for d in folders:
        if not (game/addon/d).is_dir(): raise SystemExit('Missing local assets: '+d+' (see README.md)')
    (game/'shaftcycle.txt').write_text(''.join(r['map']+'\n' for r in rows),'utf8')
    (root/'installed.csv').write_text('name,id\n'+''.join(r['map']+','+r['id']+'\n' for r in rows),'utf8')
    start=root/'start-map.txt'
    if not start.exists() or start.read_text().strip() not in {r['map'] for r in rows}:
        start.write_text('deathrun_aztecan_v5_evening\n','ascii')
    print(f'Installed {len(rows)} maps, Deathrun, Shaft, ULib and ULX.')

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--offline',action='store_true')
    parser.add_argument('--validate',action='store_true')
    parser.add_argument('--assets',type=Path)
    args=parser.parse_args()
    os.chdir(root)
    if (root/'build_release.py').exists():
        from build_release import export_code
        export_code(bundle)
    assets=args.assets
    if not assets and (root/'assets').is_dir(): assets=root/'assets'
    if (game/'sv.db').exists(): subprocess.run([sys.executable,'-B','backup_shaft.py'],check=True)
    deploy(provision(args.offline,assets is not None,args.validate),assets,args.offline)
