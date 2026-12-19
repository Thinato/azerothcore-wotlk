from common import *
from collections import defaultdict, Counter
maps=','.join(str(m) for m in MAPS)
spawn=q(f"select id, map, count(*) n from creature group by id, map")
inmap=defaultdict(dict)
for r in spawn: inmap[int(r['id'])][int(r['map'])]=int(r['n'])
ct={int(r['entry']):r for r in q("select entry,difficulty_entry_1,name,subname,minlevel,maxlevel,`rank`,type,family,lootid,unit_flags,flags_extra,npcflag,VehicleId,type_flags from creature_template")}
cand=[]
for e,mp in inmap.items():
    dm=[m for m in mp if m in MAPS]
    if not dm or e not in ct: continue
    c=ct[e]
    cand.append((dm, e, c['name'], c['type'], c['rank'], c['minlevel'], c['maxlevel'], int(c['unit_flags']), int(c['flags_extra']), c['npcflag'], len(mp)>len(dm), sum(mp[m] for m in dm)))
import pickle
pickle.dump((dict(inmap),ct),open('data.pkl','wb'))
for x in sorted(cand, key=lambda x:(int(x[3]),x[2])):
    if int(x[3]) in (4,5,9,10) or any(k in x[2].lower() for k in ('trogg','kobold','lasher','treant','bog','thorn','vine','plant','spore','fung','shroom','bloom','petal','root','creeping','ancient','thistle','sapling','briar','flower','reaver','golem','construct','rock','stone','earth','elemental')):
        print(x)
