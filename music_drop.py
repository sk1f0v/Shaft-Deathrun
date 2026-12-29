"""Local Explorer drop target for the Shaft TT-Shop panel on Windows."""
from pathlib import Path
import ctypes as c
from ctypes import wintypes as w
import os
import sys
import time
import tempfile
import loading_server

MAX_BYTES = 10 * 1024 * 1024


def receive(folder, token, paths):
    """Accept only an explicit single file drop. Never expose local paths to Lua."""
    receipt = folder / 'ready.txt'
    if receipt.exists():
        return
    name = '!'
    if len(paths) == 1:
        path = Path(paths[0])
        if path.suffix.lower() in {'.mp3', '.ogg', '.wav'} and path.is_file() and 12 <= path.stat().st_size <= MAX_BYTES:
            with path.open('rb') as src:
                data = src.read(MAX_BYTES + 1)
            if 12 <= len(data) <= MAX_BYTES:
                with tempfile.NamedTemporaryFile(dir=folder, delete=False) as tmp:
                    tmp.write(data)
                os.replace(tmp.name, folder / 'audio.dat')
                name = path.name
    with tempfile.NamedTemporaryFile(dir=folder, delete=False) as tmp:
        tmp.write((token + ':' + name).encode('utf8'))
    os.replace(tmp.name, receipt)


def bounds(area, width, height):
    if time.time() - area.stat().st_mtime > 1.5:
        return
    token, x, y, dx, dy, sw, sh = area.read_text('ascii').split(',')
    if not token.isdecimal() or len(token)>10:
        return
    x, y, dx, dy, sw, sh = map(int, (x, y, dx, dy, sw, sh))
    if not (0 <= x <= sw-dx and 0 <= y <= sh-dy and 100 <= dx <= min(640,sw//2) and dy==90):
        return
    return token, round(x*width/sw), round(y*height/sh), round(dx*width/sw), round(dy*height/sh)


def run(game, parent):
    # An owned window receives Explorer drops even if the game's offscreen
    # browser does not forward them. No global hooks or game modifications.
    u, k, shell = c.windll.user32, c.windll.kernel32, c.windll.shell32
    def bind(fn, ret, *args):
        fn.restype, fn.argtypes = ret, args
        return fn
    H,U,S,I,P = w.HANDLE,w.UINT,w.LPCWSTR,c.c_int,c.c_void_p
    proc = c.WINFUNCTYPE(c.c_ssize_t,H,U,w.WPARAM,w.LPARAM)
    class WindowClass(c.Structure):
        _fields_=[('style',U),('proc',proc),('extra',I),('winextra',I),('instance',H),
                  ('icon',H),('cursor',H),('background',H),('menu',S),('name',S)]
    def game_window():
        for title in ("Garry's Mod (64-bit)","Garry's Mod"):
            hwnd=find(None,title)
            if not hwnd: continue
            pid=w.DWORD()
            u.GetWindowThreadProcessId(H(hwnd),c.byref(pid))
            handle=bind(k.OpenProcess,H,U,I,U)(0x1000,False,pid.value)
            if not handle: continue
            try:
                size=w.DWORD(32768)
                name=c.create_unicode_buffer(size.value)
                if k.QueryFullProcessImageNameW(H(handle),0,name,c.byref(size)):
                    path=Path(name.value)
                    if path.name.lower() in ('gmod.exe','hl2.exe') and game.parent in path.parents:
                        return hwnd
            finally:
                k.CloseHandle(H(handle))
    default=bind(u.DefWindowProcW,c.c_ssize_t,H,U,w.WPARAM,w.LPARAM)
    find=bind(u.FindWindowW,H,S,S)
    create=bind(u.CreateWindowExW,H,U,S,S,U,I,I,I,I,H,H,H,P)
    move=bind(u.SetWindowPos,I,H,H,I,I,I,I,U)
    show=bind(u.ShowWindow,I,H,I)
    client=bind(u.GetClientRect,I,H,P)
    origin=bind(u.ClientToScreen,I,H,P)
    query=bind(shell.DragQueryFileW,U,H,U,w.LPWSTR,U)
    finish=bind(shell.DragFinish,None,H)
    folder=game/'data/shaft_drop'
    area=folder/'area.txt'
    active=None
    @proc
    def handler(hwnd,msg,wp,lp):
        if msg==0x233: # WM_DROPFILES
            try:
                if active and area.exists() and time.time()-area.stat().st_mtime<1.5 and area.read_text('ascii').split(',')[0]==active:
                    paths=[]
                    if query(wp,0xffffffff,None,0)==1:
                        buf=c.create_unicode_buffer(32768)
                        if query(wp,0,buf,len(buf)): paths.append(buf.value)
                    receive(folder,active,paths)
            except (OSError,ValueError):
                pass
            finally:
                finish(wp)
            return 0
        return default(hwnd,msg,wp,lp)
    u.SetProcessDPIAware()
    instance=bind(k.GetModuleHandleW,H,S)(None)
    cls=WindowClass()
    cls.proc,cls.instance,cls.name=handler,instance,'ShaftAudioDrop'
    cls.background=bind(c.windll.gdi32.CreateSolidBrush,H,U)(0x9e825e)
    if not u.RegisterClassW(c.byref(cls)):
        return
    hwnd=owner=None
    while parent():
        msg=w.MSG()
        while u.PeekMessageW(c.byref(msg),None,0,0,1):
            u.TranslateMessage(c.byref(msg))
            u.DispatchMessageW(c.byref(msg))
        rect,pt=w.RECT(),w.POINT()
        target=None
        try:
            if area.exists() and not (folder/'ready.txt').exists():
                window=owner if owner and u.IsWindow(H(owner)) else game_window()
                if window and not u.IsIconic(H(window)) and client(window,c.byref(rect)) and origin(window,c.byref(pt)):
                    target=bounds(area,rect.right,rect.bottom)
        except (OSError,ValueError):
            pass
        if target:
            active,x,y,width,height=target
            if owner!=window or not hwnd or not u.IsWindow(H(hwnd)):
                if hwnd and u.IsWindow(H(hwnd)): u.DestroyWindow(H(hwnd))
                owner=window
                # WS_EX_ACCEPTFILES | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW | WS_EX_LAYERED
                hwnd=create(0x08080090,cls.name,'Shaft TT-Shop',0x80000000,0,0,1,1,owner,None,instance,None)
                if hwnd:
                    # Keep the game's own typography and background visible.
                    u.SetLayeredWindowAttributes(H(hwnd),0,32,2)
            if hwnd:
                move(hwnd,None,pt.x+x,pt.y+y,width,height,0x0054)
        elif active:
            active=None
            if hwnd: show(hwnd,0)
        time.sleep(.05 if active else .25)
    if hwnd: u.DestroyWindow(H(hwnd))


def start(parent):
    if os.name!='nt': return
    from threading import Thread
    game=loading_server.client()
    if game:
        Thread(target=run,args=(game,parent),daemon=True).start()


if __name__=='__main__':
    kernel=c.windll.kernel32
    kernel.OpenProcess.restype=w.HANDLE
    process=kernel.OpenProcess(0x100000,False,int(sys.argv[1]))
    if process:
        run(loading_server.client(),lambda: kernel.WaitForSingleObject(w.HANDLE(process),0)==258)
