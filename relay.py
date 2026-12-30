"""Local UDP proxy. One upstream socket per game client."""
import select,socket,time,subprocess,sys,os,ipaddress
from pathlib import Path
root=Path(__file__).resolve().parent
status=root/'server/garrysmod/data/shaft_status.json'
target='127.0.0.2'
if len(sys.argv)>1 and os.environ.get('SHAFT_VPN')=='1':
    # Select the VPN for players without pinning outbound Steam authentication to it.
    query="""Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -match 'Radmin VPN|Hamachi|Famatech Radmin' } | ForEach-Object { Get-NetIPAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -AddressState Preferred | Select-Object -ExpandProperty IPAddress }"""
    addresses=subprocess.check_output(['powershell.exe','-NoProfile','-NonInteractive','-Command',query],text=True).split()
    choices=[str(ipaddress.IPv4Address(ip)) for ip in addresses if ip.startswith(('25.','26.'))]
    if not choices: raise SystemExit('No active Radmin VPN or Hamachi IPv4 adapter.')
    if len(choices)==1: target=choices[0]
    else:
        target=input('Choose VPN IPv4 ('+', '.join(choices)+'): ').strip()
        if target not in choices: raise SystemExit('Invalid VPN address')
    sys.argv[sys.argv.index('-ip')+1]='0.0.0.0'
    # Source LAN mode rejects VPN peers on different subnets. Keep the VPN
    # address check in the server addon and apply it before accepting players.
    sys.argv[sys.argv.index('+sv_lan')+1]='0'
    sys.argv[sys.argv.index('+servercfgfile')+1]='shaft_vpn.cfg'
    print('Friends: connect '+target+':27016',flush=True)
listener=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
listener.bind(('127.0.0.4',27016))
from loading_server import install
try:
    install()
except OSError as exc:
    print("Shaft loading page:",exc)
proc=None
def verified_local_maps(root,client):
    import json, hashlib
    manifest=root/'maps_verified.json'
    if not manifest.exists(): manifest=root/'diagnostics/maps_verified.json'
    game=root/'server/garrysmod'
    cache=game/'data/shaft_map_hashes.json'
    try:
        old=json.loads(cache.read_text()) if cache.is_file() else {}
        if not isinstance(old,dict): old={}
    except (ValueError,OSError):
        old={}
    current={}
    verified=[]
    for row in json.loads(manifest.read_text()):
        name=row['map']
        # Pool packages contain only the BSP and an optional menu thumbnail.
        if row['files']>2: continue
        for side,base in [('client',client),('server',game)]:
            path=base/'maps'/(name+'.bsp')
            if not path.is_file(): break
            info=path.stat()
            key=side+'/'+name
            stamp=[str(path),info.st_size,info.st_mtime_ns,info.st_ctime_ns,row['sha256']]
            if old.get(key)!=stamp:
                with path.open('rb') as stream:
                    digest=hashlib.sha256()
                    for chunk in iter(lambda: stream.read(1024*1024),b''):
                        digest.update(chunk)
                if digest.hexdigest()!=row['sha256']: break
            current[key]=stamp
        else:
            verified.append(name)
    cache.write_text(json.dumps(current))
    return verified

if len(sys.argv)>1:
    # Never opt a remote client out of Workshop. Only this loopback launcher
    # can supply a list of BSPs checked against the matching local installation.
    import os,json
    data=root/'server/garrysmod/data'
    data.mkdir(parents=True,exist_ok=True)
    if target != '127.0.0.2':
        guard=root/'server/garrysmod/lua/autorun/server/shaft_status.lua'
        if 'ShaftVpnOnly' not in guard.read_text('utf8'):
            raise SystemExit('Install the matching server files before VPN launch.')
        cfg=data.parent/'cfg'
        settings=(cfg/'shaft.cfg').read_bytes().splitlines(keepends=True)
        (cfg/'shaft_vpn.cfg').write_bytes(b''.join(line for line in settings if line.strip().split()[:1]!=[b'sv_lan'])+b'\nsv_lan 0\nsv_region 255\n')
    (data/'shaft_vpn_prefix.txt').write_text(target.split('.')[0] if target != '127.0.0.2' else '', 'ascii')
    marker=data/'shaft_loopback_maps.json'
    marker.write_text('[]')
    if '-ip' in sys.argv and sys.argv[sys.argv.index('-ip')+1]=='127.0.0.2':
        try:
            client=Path(os.environ.get('ProgramFiles(x86)',r'C:\Program Files (x86)'))/'Steam/steamapps/common/GarrysMod/garrysmod/addons/shaft_local_content'
            if client.is_dir():
                verified=verified_local_maps(root,client)
                marker.write_text(json.dumps(verified))
                print('Shaft: verified local maps:',len(verified),flush=True)
        except (OSError,ValueError,KeyError,TypeError) as exc:
            print('Shaft: using Workshop maps:',exc)
    proc=subprocess.Popen(sys.argv[1:],cwd=root/'server')
if proc is not None:
    import music_drop
    music_drop.start(lambda: proc.poll() is None)
started=time.time()
clients={}
peers={}
while proc is None or proc.poll() is None:
    if proc is None and time.time()-started>90 and (not status.exists() or time.time()-status.stat().st_mtime>60): break
    for sock in select.select([listener,*peers],[],[],1)[0]:
        try:
            if sock is listener:
                data,addr=sock.recvfrom(65535)
                if not addr[0].startswith('127.'): continue
                if addr not in clients:
                    if len(clients)>=128: continue
                    upstream=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
                    upstream.bind(('127.0.0.3' if target=='127.0.0.2' else target,0))
                    upstream.connect((target,27016))
                    clients[addr]=upstream
                upstream=clients[addr]
                peers[upstream]=(addr,time.monotonic())
                upstream.send(data)
            else:
                listener.sendto(sock.recv(65535),peers[sock][0])
        except OSError: continue
    for sock,(addr,last) in list(peers.items()):
        if time.monotonic()-last>90:
            del peers[sock],clients[addr]
            sock.close()

