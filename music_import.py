from pathlib import Path
import shutil
import sys
import argparse
import os
import tempfile
import re

data = Path(__file__).resolve().parent / "server/garrysmod/data"
library = data / "shaft_music"

def publish(paths, owner=None):
    if owner is not None and not re.fullmatch(r'76561[0-9]{12}',owner):
        raise ValueError("Некорректный SteamID64")
    folder = library / owner if owner else library
    folder.mkdir(parents=True, exist_ok=True)
    added, skipped = [], []
    for path in map(Path, paths):
        try:
            if path.suffix.lower() not in {".ogg",".mp3",".wav"} or not 0 < path.stat().st_size <= 10*1024**2:
                skipped.append(path.name)
                continue
            dest = folder/path.name
            with path.open("rb") as src:
                head=src.read(12)
                kind=path.suffix.lower()
                if not ((kind=='.ogg' and head.startswith(b'OggS')) or
                        (kind=='.wav' and head.startswith(b'RIFF') and head[8:12]==b'WAVE') or
                        (kind=='.mp3' and (head.startswith(b'ID3') or (len(head)>1 and head[0]==255 and head[1]&224==224)))):
                    skipped.append(path.name+' (неверный формат)')
                    continue
                src.seek(0)
                with tempfile.TemporaryDirectory(dir=folder) as staging:
                    part=Path(staging)/'upload.tmp'
                    with part.open('xb') as out:
                        shutil.copyfileobj(src,out)
                    if part.stat().st_size!=path.stat().st_size or part.stat().st_size>10*1024**2:
                        raise OSError("Файл изменился при копировании")
                    # Create without overwriting a track with the same name.
                    if os.name=='nt':
                        os.rename(part,dest)
                    else:
                        os.link(part,dest)
            added.append(path.name)
        except OSError as err:
            skipped.append(f"{path.name} ({err.strerror})")
    if added:
        (data/"shaft_import.txt").write_text("refresh")
    return added, skipped

if __name__ == "__main__":
    import tkinter as tk
    from tkinter import filedialog, messagebox
    app=tk.Tk()
    app.withdraw()
    parser=argparse.ArgumentParser()
    parser.add_argument('--personal',action='store_true')
    parser.add_argument('files',nargs='*')
    args=parser.parse_args()
    owner=None
    if args.personal:
        owner=(data/'shaft_owner.txt').read_text('utf8').strip()
        if not re.fullmatch(r'76561[0-9]{12}',owner):parser.error("Не задан SteamID64 владельца")
    paths=args.files or filedialog.askopenfilenames(title="Личные слоты владельца" if owner else "Опубликовать свои треки для игроков Shaft.CC",filetypes=[("MP3, WAV, OGG","*.mp3 *.wav *.ogg")])
    if paths:
        added, skipped=publish(paths,owner)
        title="В личную папку. Треки появятся при наличии свободных слотов" if owner else "В общую библиотеку"
        messagebox.showinfo("Shaft.CC",f"{title} — {len(added)}. Пропущено — {len(skipped)}.\n"+"\n".join(skipped))
