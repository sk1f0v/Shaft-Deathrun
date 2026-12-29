from pathlib import Path
import csv, shutil, lzma, struct, re, zlib, sys
from io import BytesIO

root = Path(__file__).resolve().parent
game = root / 'server/garrysmod'
def parse(data):
    if not data.startswith(b'GMAD'):
        data = lzma.LZMADecompressor(memlimit=256<<20).decompress(data, max_length=512<<20)
    f = BytesIO(data)
    def read(fmt):
        return struct.unpack(fmt, f.read(struct.calcsize(fmt)))
    def string():
        offset = f.tell()
        end = data.index(b'\0', offset)
        f.seek(end+1)
        return data[offset:end].decode('utf8', 'replace')
    if f.read(4) != b'GMAD': raise ValueError('not GMA')
    version, = read('<B')
    f.read(16)
    if version > 1:
        while string(): pass
    for i in range(3): string()
    f.read(4)
    files=[]
    while read('<I')[0]:
        name=string().replace('\\','/').lower()
        size,crc=read('<QI')
        files.append((name,size,crc))
    for name,size,crc in files:
        b=f.read(size)
        if len(b)!=size or (crc and zlib.crc32(b)!=crc): raise ValueError(name)
        yield name,b

def install(item):
    id=item['id']
    for folder in ['content','steamcmd','workshopcmd','server']:
        base=root/folder/'steamapps/workshop/content/4000'/id
        if not base.is_dir(): continue
        for file in base.iterdir():
            if not file.is_file() or file.stat().st_size<1024: continue
            for name,b in parse(file.read_bytes()):
                if re.fullmatch(r'maps/(deathrun|dr)[a-z0-9_\-]+\.bsp',name) and b.startswith(b'VBSP'):
                    if 'sha256' in item:
                        import hashlib
                        if name!='maps/'+item['map']+'.bsp' or hashlib.sha256(b).hexdigest()!=item['sha256']: continue
                    target=game/name
                    target.parent.mkdir(parents=True,exist_ok=True)
                    if not target.exists() or target.read_bytes()!=b: target.write_bytes(b)
                    yield target.stem,id
                elif re.fullmatch(r'(materials|models|sound|maps)/[a-z0-9_ /.-]+\.(vmt|vtf|mdl|vvd|phy|vtx|wav|mp3|nav|ain|bsp\.bz2)',name) and '..' not in name:
                    target=game/'addons'/('shaft_'+id)/name
                    target.parent.mkdir(parents=True,exist_ok=True)
                    target.write_bytes(b)
        if (game/'maps'/(item.get('map','')+'.bsp')).exists(): return
