"""Portable SteamCMD bootstrap. Only anonymous downloads in this installation."""
import hashlib, os, subprocess, time, urllib.request, zipfile, io
from pathlib import Path
root=Path(__file__).resolve().parent
url='https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip'
digest='7669b170dee42db8ee2273775ed7dfb2d173bdba1b849f70d2c7b379290bce13'

def steam(args,client='steamcmd'):
    folder=root/client
    exe=folder/'steamcmd.exe'
    if not exe.exists():
        archive=root/'steamcmd.zip'
        if archive.exists(): data=archive.read_bytes()
        else:
            print('Downloading SteamCMD',flush=True)
            with urllib.request.urlopen(url,timeout=60) as response:
                data=response.read(8388608)
        if hashlib.sha256(data).hexdigest()!=digest:
            raise SystemExit('SteamCMD archive changed. Install SteamCMD manually from Valve into steamcmd/.')
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            folder.mkdir(exist_ok=True)
            temp=folder/'bootstrap.tmp'
            temp.write_bytes(z.read('steamcmd.exe'))
            temp.replace(exe)
    for attempt in range(3):
        ret=subprocess.run([str(exe),'-tcp',*args],cwd=folder).returncode
        if not ret: return
        if attempt<2: time.sleep(4)
    raise SystemExit(f'SteamCMD failed: {ret} (see {client}/logs)')

def app(name,appid,validate=False):
    flags=['validate'] if validate else []
    steam(['+force_install_dir',str(root/name),'+login','anonymous','+app_info_update','1','+app_update',str(appid),*flags,'+quit'])
    if not (root/name/'srcds.exe').exists(): raise SystemExit('Missing SRCDS in '+name)

def workshop(ids):
    if not ids: return
    script=root/'workshopcmd/shaft_assets.txt'
    script.parent.mkdir(exist_ok=True)
    if not all(i.isascii() and i.isdigit() for i in ids): raise ValueError('Invalid Workshop id')
    script.write_text('@ShutdownOnFailedCommand 0\n@NoPromptForPassword 1\nforce_install_dir "'+str(root/'content')+'"\nlogin anonymous\napp_info_update 1\n'+
                      ''.join('workshop_download_item 4000 '+i+' validate\n' for i in ids)+'quit\n','utf8')
    steam(['+runscript',str(script)],'workshopcmd')

if __name__=='__main__':
    app('server',4020)
    app('css',232330)
