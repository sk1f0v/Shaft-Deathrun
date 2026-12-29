"""Install only the enumerated non-executable assets from the pinned Workshop packs."""
from pathlib import Path, PureWindowsPath
import hashlib, json, os, struct, tempfile, zlib
from bootstrap import root, workshop

def digest(data):
    return hashlib.sha256(data).hexdigest()

def directory(f):
    def string():
        data=bytearray()
        while len(data)<1048576:
            c=f.read(1)
            if c==b'\0':return data.decode('utf8','replace').replace('\\','/').lower()
            if not c:break
            data+=c
        raise ValueError('Invalid GMA string')
    if f.read(5)!=b'GMAD\3': raise ValueError('Expected GMA version 3')
    f.read(16)
    while string():pass
    for _ in range(3):string()
    f.read(4)
    entries=[]
    while struct.unpack('<I',f.read(4))[0]:
        name=string()
        size,crc=struct.unpack('<QI',f.read(12))
        entries.append((name,size,crc))
    start=f.tell()
    for name,size,crc in entries:
        yield name,start,size,crc
        start+=size

def adapt(data,name,spec):
    fix=spec.get('fix')
    if fix=='texture':
        buf=bytearray(data)
        struct.pack_into('<I',buf,20,struct.unpack_from('<I',buf,20)[0]|0x410)
        return buf
    if fix=='animation':
        buf=bytearray(data)
        n,index=struct.unpack_from('<ii',buf,336)
        keep=[]
        for i in range(n):
            pos=index+i*8
            start=pos+struct.unpack_from('<i',buf,pos+4)[0]
            ref=bytes(buf[start:buf.index(0,start)]).lower()
            if ref!=b'models/player/dewobedil/mmd/custom_animation_female.mdl':keep.append(pos)
        struct.pack_into('<ii',buf,336,len(keep),keep[0])
        buf[12:76]=name[7:].encode('ascii').ljust(64,b'\0')
        return buf
    if fix=='material':
        lines=[]; seen=set();depth=0
        for line in data.decode('latin1').splitlines(True):
            k=line.strip().split(' ',1)[0].split('\t',1)[0].strip('"').lower()
            if depth==1 and k in spec['keys']:
                if k in seen:continue
                seen.add(k)
                if k=='$ambientocclcolor':line=line.replace('[0.5, 0.5, 0.5]','[0.5 0.5 0.5]')
            if line.strip().startswith('{'):depth+=1
            if line.strip().startswith('}'):depth-=1
            lines.append(line)
        return ''.join(lines).encode('latin1')
    return data

def packages(key):
    for base in ('content','workshopcmd','steamcmd','server'):
        folder=root/base/'steamapps/workshop/content/4000'/key
        if folder.is_dir():
            yield from (p for p in folder.iterdir() if p.is_file() and p.stat().st_size>1024)

def extract(key,items,target):
    wanted={}
    for name,spec in items.items():
        wanted.setdefault(spec.get('source',name),[]).append((name,spec))
    for path in packages(key):
        with path.open('rb') as f:
            if f.read(4)!=b'GMAD':continue
            f.seek(0)
            for source,offset,size,crc in directory(f):
                if source not in wanted:continue
                if size>512<<20:raise ValueError(source)
                f.seek(offset)
                data=f.read(size)
                if len(data)!=size or (crc and zlib.crc32(data)!=crc):continue
                for name,spec in wanted[source]:
                    if name not in items:continue
                    out=adapt(data,name,spec)
                    if digest(out)!=spec['sha256']:continue
                    dest=target/name
                    dest.parent.mkdir(parents=True,exist_ok=True)
                    with tempfile.NamedTemporaryFile(dir=dest.parent,delete=False) as tmp:
                        tmp.write(out)
                    try:os.replace(tmp.name,dest)
                    finally:Path(tmp.name).unlink(missing_ok=True)
                    del items[name]
        if not items:break
    print('Workshop',key,'remaining',len(items),flush=True)

def plan():
    return json.loads((root/'asset_manifest.json').read_text('utf8'))

def missing(target,inventory):
    result={}
    for key,files in inventory.items():
        for name,spec in files.items():
            dest=target/name
            if (not key.isdecimal() or name.split('/')[0] not in ('materials','models','sound','resource','particles')
                or any(c in name for c in ':\\*?<>|"') or any(part in ('','.','..') or PureWindowsPath(part).is_reserved() for part in name.split('/'))
                or dest.suffix not in ('.vtf','.vmt','.mdl','.vtx','.vvd','.phy','.ani','.ttf','.pcf','.wav','.jpg','.png')):
                raise ValueError(name)
            if not dest.is_file() or digest(dest.read_bytes())!=spec['sha256']:
                result.setdefault(key,{})[name]=spec
    return result

def try_extract(key,items,target):
    try:
        extract(key,items,target)
    except (ValueError,struct.error,IndexError,OverflowError) as error:
        print('Invalid Workshop archive',key,error,flush=True)

def restore(target,offline=False):
    inventory=plan()
    need=missing(target,inventory)
    for k,items in need.items():
        if next(packages(k),None):try_extract(k,items,target)
    for attempt in range(3):
        keys=[k for k,v in need.items() if v]
        if not keys or offline:break
        workshop(keys)
        for k in keys:try_extract(k,need[k],target)
    bad={k:list(v)[:3] for k,v in need.items() if v}
    if bad:raise SystemExit('Missing or changed assets: '+str(bad))
    print('Verified assets:',sum(map(len,inventory.values())),flush=True)
