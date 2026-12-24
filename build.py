import os
src='src'
def r(n): return open(os.path.join(src,n),encoding='utf-8').read()
VERSION=open('version.txt',encoding='utf-8').read().strip()
out=['-- GIBBER HUB 2 v'+VERSION+' for universe 10517010270 (place 105979395375371). Potassium.',
'local HUB_VERSION="'+VERSION+'"',
'if game.GameId~=10517010270 then warn("GIBBER HUB: wrong game") return end',
'if not game:IsLoaded() then game.Loaded:Wait() end',
'local hubGlobal=getgenv()',
'if hubGlobal.__GibberHub2Starting then return end',
'hubGlobal.__GibberHub2Starting=true',
'local modules={}']
for n in ['settings.lua','combat.lua','visuals.lua','spells.lua']:
    body=r(n); assert ']===]' not in body
    out.append('modules[ [=[%s]=] ] = [===[%s]===]'%(n,body))
out.append(r('specter_loader.chunk').rstrip('\n'))
out.append(r('main.lua'))
open('gibber_hub_2.lua','w',encoding='utf-8',newline='\n').write('\n'.join(out))
print('ok',sum(1 for _ in open('gibber_hub_2.lua',encoding='utf-8')),'lines')
