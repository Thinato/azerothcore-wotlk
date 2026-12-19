import subprocess, csv, io
from dbc import read_dbc
MYSQL='/nix/store/7y8h52d3y351fpf3vxvaqqxdl5wvfq4d-mysql-8.4.8/bin/mysql'
def q(sql, db='acore_world'):
    out=subprocess.run([MYSQL,'-uacore','-pacore','-h127.0.0.1',db,'-B','--raw','-e',sql],capture_output=True,text=True)
    if out.returncode: raise SystemExit(out.stderr)
    lines=out.stdout.rstrip('\n').split('\n')
    if not lines or lines==['']: return []
    hdr=lines[0].split('\t')
    return [dict(zip(hdr,l.split('\t'))) for l in lines[1:]]
r,s=read_dbc('/home/lisecki/acore-extract/dbc/Map.dbc')
MAPS={x[0]:(s(x[5]),x[63]) for x in r if x[2]==1 and x[0] not in (44,598)}
r2,s2=read_dbc('/home/lisecki/acore-extract/dbc/DungeonEncounter.dbc')
ENC={x[0]:dict(map=x[1],diff=x[2],order=x[3],name=s2(x[5])) for x in r2}
