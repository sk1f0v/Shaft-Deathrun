from pathlib import Path
import sqlite3,datetime,shutil,sys
def backup():
 g=Path('server/garrysmod')
 if '--daily' in sys.argv and any(Path('snapshots').glob(datetime.date.today().strftime('%Y%m%d')+'-*/verified.txt')):return
 d=Path('snapshots')/datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
 d.mkdir(parents=True)
 with sqlite3.connect((g/'sv.db').resolve().as_uri()+'?mode=ro',uri=True,timeout=8) as src,sqlite3.connect(d/'sv.db') as dst:
  src.backup(dst,pages=512)
  assert dst.execute('pragma integrity_check').fetchone()==('ok',)
  print(d,dst.execute('select count(*) from deathrun_records').fetchone())
 for name in ['addons/shaft_local/lua','gamemodes/deathrun/gamemode','lua/autorun/server','cfg','data']:
  shutil.copytree(g/name,d/name,ignore=shutil.ignore_patterns('*.gma','incoming.tmp.dat','shaft_web'))
 shutil.copy2(g/'shaftcycle.txt',d)
 (d/'verified.txt').write_text('SQLite integrity_check OK')
if __name__=='__main__':backup()
