"""Install the local Shaft loading screen in its own GMod HTML directory."""
from pathlib import Path
import os
import re
import shutil

root = Path(__file__).resolve().parent
url = "asset://garrysmod/html/shaft_deathrun/loading.html"


def steam_libraries():
    if os.name == "nt":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
                yield Path(winreg.QueryValueEx(key, "SteamPath")[0])
        except OSError:
            pass
    yield Path(os.environ.get("ProgramFiles(x86)", "C:/Program Files (x86)")) / "Steam"


def client():
    for steam in steam_libraries():
        manifest = steam / "steamapps/libraryfolders.vdf"
        paths = [steam]
        if manifest.is_file():
            for path in re.findall(r'"path"\s+"([^"]+)"', manifest.read_text("utf8", errors="replace")):
                paths.append(Path(path))
        for library in paths:
            game = library / "steamapps/common/GarrysMod/garrysmod"
            if (game / "html/menu.html").is_file():
                return game


def install():
    cfg = root / "server/garrysmod/cfg/shaft.cfg"
    settings = cfg.read_text("utf8")
    for port in (27087, 3000):
        settings = settings.replace(f'sv_loadingurl "http://127.0.0.1:{port}/loading.html"', f'sv_loadingurl "{url}"')
    if url not in settings:
        return
    game = client()
    if not game:
        print("Shaft loading screen: local GMod client not found")
        return
    directory = game / "html/shaft_deathrun"
    directory.mkdir(exist_ok=True)
    for name in ("loading.html", "shaft-winter.png"):
        src = root / "frontend/static" / name
        dest = directory / name
        if not dest.exists() or dest.read_bytes() != src.read_bytes():
            shutil.copyfile(src, dest)
    if settings != cfg.read_text("utf8"):
        cfg.write_text(settings, "utf8")
    print("Shaft loading screen:", directory)


if __name__ == "__main__":
    install()
