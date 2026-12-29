import socket,struct,time,sys
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
s.settimeout(2)
s.connect(('127.0.0.4',27016))
request=b'\xff'*4+b'TSource Engine Query\0'
for _ in range(15):
    try:
        s.send(request)
        data=s.recv(8192)
        if data[4:5]==b'A':
            s.send(request+data[5:9])
            data=s.recv(8192)
        if data[:5]!=b'\xff'*4+b'I': raise ValueError(data[:6])
        name,level,folder,mode,tail=data[6:].split(b'\0',4)
        app,players,slots=struct.unpack_from('<HBB',tail)
        print(name.decode(),level.decode(),folder.decode(),mode.decode(),app,players,slots)
        if b'Shaft.CC' in name and folder==b'garrysmod' and b'deathrun' in mode.lower() and level.startswith((b'deathrun',b'dr_')): sys.exit(0)
    except OSError: pass
    time.sleep(1)
sys.exit('No matching local Deathrun server')


