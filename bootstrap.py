"""Portable SteamCMD bootstrap. Only anonymous downloads in this installation."""
import hashlib, os, subprocess, time, urllib.request, zipfile, io, tarfile, sys, shutil
from pathlib import Path
root=Path(__file__).resolve().parent
url='https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip'
digest='7669b170dee42db8ee2273775ed7dfb2d173bdba1b849f70d2c7b379290bce13'

linux=sys.platform.startswith('linux')
launcher='srcds_run' if linux else 'srcds.exe'
if linux:
    url='https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz'
    digest='cebf0046bfd08cf45da6bc094ae47aa39ebf4155e5ede41373b579b8f1071e7c'

def unpack_linux(data,folder):
    with tarfile.open(fileobj=io.BytesIO(data),mode='r:gz') as archive:
        for name in ('linux32/steamcmd','linux32/steamerrorreporter','linux32/libstdc++.so.6','linux32/crashhandler.so','steamcmd.sh'):
            obj=archive.getmember(name)
            if not obj.isfile(): raise ValueError(name)
            dest=folder/name
            dest.parent.mkdir(parents=True,exist_ok=True)
            tmp=dest.with_suffix(dest.suffix+'.tmp')
            with archive.extractfile(obj) as src, tmp.open('wb') as out:
                shutil.copyfileobj(src,out)
            tmp.chmod(0o755)
            tmp.replace(dest)

def steam(args,client='steamcmd'):
    folder=root/client
    exe=folder/('steamcmd.sh' if linux else 'steamcmd.exe')
    if not exe.exists():
        archive=root/('steamcmd_linux.tar.gz' if linux else 'steamcmd.zip')
        if archive.exists(): data=archive.read_bytes()
        else:
            print('Downloading SteamCMD',flush=True)
            with urllib.request.urlopen(url,timeout=60) as response:
                data=response.read(8388608)
        if hashlib.sha256(data).hexdigest()!=digest:
            raise SystemExit(f'SteamCMD archive changed. Check the Valve download and install manually in {folder}.')
        if linux:
            unpack_linux(data,folder)
        else:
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
    if name=='server' and not (root/name/launcher).is_file():
        raise SystemExit('Missing SRCDS in '+name)
    if linux and name=='server':
        # Steam looks in the user's SDK directory even for anonymous servers.
        sdk=Path.home()/'.steam/sdk32/steamclient.so'
        src=root/'steamcmd/linux32/steamclient.so'
        if src.is_file() and not sdk.exists() and not sdk.is_symlink():
            sdk.parent.mkdir(parents=True,exist_ok=True)
            sdk.symlink_to(src)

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
