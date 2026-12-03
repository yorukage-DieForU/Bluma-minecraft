-- GEO MINER universal installer 0.3.4
local miner=[====[
-- GEO MINER 0.3.4 - CC:Tweaked / Advanced Peripherals
local VERSION='0.3.4'
local FILE='/geominer.state'
local cfg={radius=8,range=48,protect=5,reserve=160,free=3,scanBudget=80,coal=16}
local args={...}
if not turtle then error('Execute em uma turtle') end
local geo=peripheral.find('geo_scanner') or peripheral.find('geoScanner')
local dirs={{0,0,-1},{1,0,0},{0,0,1},{-1,0,0},{0,1,0},{0,-1,0}}
local opposite={3,4,1,2,6,5}
local s
local remote={mode="idle", last=0, next=0, abort=false, paused=false, continuous=false, status="IDLE", counts={}}
local poll, checkpoint
local function readfile(path)
 local f=fs.open(path,'r'); if not f then return nil end
 local v=f.readAll(); f.close(); return v
end
local function writefile(path,v) local f=assert(fs.open(path,'w')); f.write(v); f.close() end
local configFile='/geominer.config'
local saved=textutils.unserialize(readfile(configFile) or '')
if type(saved)=='table' then for k,v in pairs(saved) do cfg[k]=v end end
cfg.priorities=cfg.priorities or {}; cfg.catalog=cfg.catalog or {}; cfg.minY=cfg.minY or -64; cfg.maxY=cfg.maxY or 319
cfg.mineMode=cfg.mineMode or 'auto'; cfg.layer=cfg.layer or -54; cfg.offline=cfg.offline or 'return'; cfg.layerIndex=cfg.layerIndex or 1; cfg.extraOres=cfg.extraOres or {}
cfg.mineSeconds=math.max(60,math.min(1800,tonumber(cfg.mineSeconds) or 600))
cfg.missionSeconds=math.max(120,math.min(7200,tonumber(cfg.missionSeconds) or 1800))
cfg.dockSeconds=math.max(15,math.min(300,tonumber(cfg.dockSeconds) or 15))
local function expired()
 local now=os.clock()
 return (remote.deadline and now>=remote.deadline) or (remote.mineDeadline and now>=remote.mineDeadline)
end
local function saveConfig() writefile(configFile,textutils.serialize(cfg)) end
local function modemItem(n) return n=='computercraft:wireless_modem_normal' or n=='computercraft:wireless_modem_advanced' end
local function scannerSide()
 for _,n in ipairs({'left','right'}) do if peripheral.hasType(n,'geo_scanner') or peripheral.hasType(n,'geoScanner') then return n end end
end
local function modemSlot()
 for i=1,16 do local d=turtle.getItemDetail(i); if d and modemItem(d.name) and d.count==1 then return i end end
end
local function scannerSlot()
 for i=1,16 do local d=turtle.getItemDetail(i); if d and d.name=='advancedperipherals:geo_scanner' and d.count==1 then return i end end
end
local function radioSide()
 for _,side in ipairs({'left','right'}) do
  if peripheral.hasType(side,'modem') and peripheral.call(side,'isWireless') then return side end
 end
end
local function swap(side,slot)
 local old=turtle.getSelectedSlot(); turtle.select(slot)
 local ok,err=(side=='left' and turtle.equipLeft or turtle.equipRight)()
 turtle.select(old); return ok,err
end
local function restoreScanner()
 local side=scannerSide()
 if not side then
  local radio,slot=radioSide(),scannerSlot()
  if not radio or not slot then return false,'Scanner nao equipado; modem lateral ou scanner individual ausente' end
  if rednet.isOpen(radio) then rednet.close(radio) end
  local ok,e=swap(radio,slot); if not ok then return false,tostring(e) end
  side=scannerSide()
 end
 geo=side and peripheral.wrap(side) or nil
 return geo~=nil, 'Scanner nao reconhecido'
end
local function gpsPosition()
 local ok,e=restoreScanner(); if not ok then return nil,e end
 local side,slot=scannerSide(),modemSlot()
 if not slot then return nil,'Modem ausente' end
 local swapped,err=swap(side,slot); if not swapped then return nil,err end
 local success,x,y,z=pcall(gps.locate,5,false)
 local restored,why=restoreScanner(); if not restored then error(why) end
 if success and x and y and z then return {x=math.floor(x+.5),y=math.floor(y+.5),z=math.floor(z+.5)} end
 return nil,'GPS indisponivel'
end
local function same(a,b) return a and b and a.x==b.x and a.y==b.y and a.z==b.z end
local function save()
 local f=assert(fs.open(FILE..'.tmp','w')); f.write(textutils.serialize(s)); f.close()
 if fs.exists(FILE) then if fs.exists(FILE..'.bak') then fs.delete(FILE..'.bak') end; fs.move(FILE,FILE..'.bak') end
 fs.move(FILE..'.tmp',FILE)
end
local function loadState()
 local path=fs.exists(FILE..'.tmp') and FILE..'.tmp' or fs.exists(FILE) and FILE or fs.exists(FILE..'.bak') and FILE..'.bak'
 if not path then return end
 s=textutils.unserialize(readfile(path) or '')
 assert(type(s)=='table' and type(s.path)=='table','Estado invalido; preserve os arquivos')
 if path~=FILE or s.pending then
  assert(s.absolute,'Recuperacao exige HOME GPS previamente registrado')
  local pos,err=gpsPosition(); assert(pos,err)
  local relative={x=pos.x-s.absolute.x,y=pos.y-s.absolute.y,z=pos.z-s.absolute.z}
  if s.pending=='move' and s.intent then
   if same(relative,s.intent) then
    s.x,s.y,s.z=relative.x,relative.y,relative.z
    if s.intent.returning then table.remove(s.path) else s.path[#s.path+1]=s.intent.d end
   else assert(same(relative,s),'GPS fora da rota; recupere manualmente') end
  else assert(same(relative,s),'GPS fora da rota; recupere manualmente') end
  if s.pending=='turn' then
   print('Giro interrompido. Confira F3 na frente da turtle: n/e/s/w')
   local d=({n=1,e=2,s=3,w=4})[read()]; assert(d,'Direcao invalida'); s.dir=d
  elseif s.pending=='move' and not s.intent then error('Estado antigo: movimento sem destino registrado') end
  s.pending=nil; s.intent=nil; save()
 end
 if s.absolute then
  local pos,err=gpsPosition(); assert(pos,err)
  assert(same(pos,{x=s.absolute.x+s.x,y=s.absolute.y+s.y,z=s.absolute.z+s.z}),'GPS diverge do estado; nao mover')
 end
end
local function say(t) print(t) end
local function chest(fn) local ok,b=fn(); return ok and (b.name=='minecraft:chest' or b.name=='minecraft:trapped_chest' or b.name=='minecraft:barrel') end
local function dockOK() return chest(turtle.inspectUp) and chest(turtle.inspectDown) end
local function coal(i) local d=turtle.getItemDetail(i); return d and (d.name=='minecraft:coal' or d.name=='minecraft:charcoal') end
local function fuel() local f=turtle.getFuelLevel(); return f=='unlimited' and math.huge or f end
local function ensure(n)
 for i=1,16 do
  if fuel()>=n then break end
  if coal(i) then turtle.select(i); while fuel()<n and turtle.getItemCount(i)>0 do if not turtle.refuel(1) then break end end end
 end
 turtle.select(1); return fuel()>=n
end
local function free() local n=0; for i=1,16 do if turtle.getItemCount(i)==0 then n=n+1 end end; return n end
local function ore(b)
 if not b or not b.name then return false end
 if cfg.extraOres[b.name] or b.name:match('^[%w_]+:.*_ore$') or b.name:match('^[%w_]+:ore_[%w_]+$') then return true end
 if b.name=='minecraft:ancient_debris' or b.name:match('^minecraft:.*_ore$') then return true end
 for k,v in pairs(b.tags or {}) do local t=type(k)=='string' and k or v; if type(t)=='string' and (t=='c:ores' or t=='forge:ores' or t:match('^c:ores/') or t:match('^forge:ores/')) then return true end end
 return false
end
local natural={}
for _,n in ipairs({'stone','deepslate','tuff','andesite','diorite','granite','dirt','gravel','netherrack','calcite'}) do natural['minecraft:'..n]=true end
local function safe(b) return b and (natural[b.name] or (ore(b) and (cfg.priorities[b.name] or 2)>0)) end
local function turn(d)
 while s.dir~=d do
  s.pending='turn'; save()
  local ok=turtle.turnRight(); if ok then s.dir=s.dir%4+1 end
  s.pending=nil; save(); if not ok then error('Falha ao girar') end
 end
end
local function nextpos(d) local v=dirs[d]; return s.x+v[1],s.y+v[2],s.z+v[3] end
local function protected(x,y,z) return math.max(math.abs(x),math.abs(y),math.abs(z))<=cfg.protect end
local function withinY(y) return not cfg.homeY or (cfg.homeY+y>=cfg.minY and cfg.homeY+y<=cfg.maxY) end
local function inRange(x,y,z) return math.max(math.abs(x),math.abs(z))<=cfg.range and withinY(y) end
local function move(d, mining, returning)
 if not returning and checkpoint and not checkpoint() then return false,'retorno solicitado' end
 local x,y,z=nextpos(d)
 if not returning and (not inRange(x,y,z) or not ensure(#s.path+2+cfg.reserve)) then return false,'limite/combustivel' end
 if returning and not ensure(#s.path) then return false,'combustivel de retorno' end
 local inspect,dig,go
 if d<=4 then turn(d); inspect,dig,go=turtle.inspect,turtle.dig,turtle.forward
 elseif d==5 then inspect,dig,go=turtle.inspectUp,turtle.digUp,turtle.up
 else inspect,dig,go=turtle.inspectDown,turtle.digDown,turtle.down end
 -- Never break a block on return. Never dig in protected cube.
 for attempt=1,4 do
  local exists,b=inspect()
  if exists then
   if not mining or protected(x,y,z) or not safe(b) or free()<cfg.free then return false,('Obstaculo %s em %d,%d,%d'):format(b.name,x,y,z) end
   if not dig() then return false,'falha ao escavar' end
   if ore(b) then remote.counts[b.name]=(remote.counts[b.name] or 0)+1 end
  end
  s.pending='move'; s.intent={x=x,y=y,z=z,d=d,returning=returning}; save(); local ok=go()
  if ok then
   s.x,s.y,s.z=x,y,z
   if returning then table.remove(s.path) else s.path[#s.path+1]=d end
  end
  s.pending=nil; s.intent=nil; save()
  if ok then return true end
  sleep(.3)
 end
 return false,'movimento bloqueado'
end
local function home()
 say('Voltando: '..#s.path..' passos')
 while #s.path>0 do if poll then poll(false) end; local ok,e=move(opposite[s.path[#s.path]],false,true); if not ok then return false,e end end
 turn(s.homeDir); return true
end
local function desiredY()
 if cfg.mineMode=='deep' then return -54 end
 if cfg.mineMode=='layer' or cfg.mineMode=='target' then return cfg.layer end
 local layers={-54,16,0,-32,48,96,128}
 if cfg.mineMode=='auto' or cfg.mineMode=='all' then
  for i=0,#layers-1 do local j=(cfg.layerIndex+i-1)%#layers+1; if layers[j]>=cfg.minY and layers[j]<=cfg.maxY then return layers[j],j end end
 end
 return math.max(cfg.minY,math.min(cfg.maxY,cfg.layer))
end
local function service()
 if #s.path~=0 or s.x~=0 or s.y~=0 or s.z~=0 or not dockOK() then return false,'HOME/bau invalido' end
 local depth=cfg.homeY and math.abs(cfg.homeY-desiredY()) or 0
 local required=cfg.reserve+cfg.scanBudget+2*(cfg.range+depth+cfg.protect+1)
 local keep=cfg.coal
 for i=1,16 do
  local n=turtle.getItemCount(i); local preserve=0
  if coal(i) then preserve=math.min(n,keep); keep=keep-preserve end
  local item=turtle.getItemDetail(i); if item and (modemItem(item.name) or item.name=='advancedperipherals:geo_scanner') then preserve=n end
  if n>preserve then
   if not chest(turtle.inspectDown) then return false,'bau inferior ausente' end
   turtle.select(i)
   while turtle.getItemCount(i)>preserve do
    local before=turtle.getItemCount(i)
    if not chest(turtle.inspectDown) then return false,'bau inferior ausente' end
    turtle.dropDown(math.min(64,before-preserve))
    if turtle.getItemCount(i)>=before then return false,'bau inferior cheio' end
   end
  end
 end
 if not ensure(required) then
  for i=1,16 do if turtle.getItemCount(i)==0 then
   if not chest(turtle.inspectUp) then return false,'bau superior ausente' end
   turtle.select(i); if not turtle.suckUp(64) then break end
   if not coal(i) then return false,'bau superior deve conter apenas carvao' end
   if ensure(required) then break end
  end end
 end
 turtle.select(1)
 return ensure(required),'carvao insuficiente'
end
local function scan()
 if checkpoint and not checkpoint() then return nil,"retorno solicitado" end
 if not geo then return nil,'scanner ausente' end
 local fn=geo.scanBlocks or geo.scan; if not fn then return nil,'API desconhecida' end
 -- Guard scan fuel: configured budget; use reported cost if available, conservatively.
 local budget=cfg.scanBudget
 if geo.cost then local ok,c=pcall(geo.cost,cfg.radius); if ok and type(c)=='number' then budget=math.max(budget,math.ceil(c)) end end
 if not ensure(#s.path+cfg.reserve+budget) then return nil,'combustivel para scan' end
 for i=1,8 do
  if checkpoint and not checkpoint() then return nil,"retorno solicitado" end
  if not ensure(#s.path+cfg.reserve+budget) then return nil,'combustivel para scan' end
  fn=geo and (geo.scanBlocks or geo.scan); if not fn then return nil,"scanner ausente" end
  local ok,b,e=pcall(fn,cfg.radius)
  if ok and type(b)=='table' then return b end
  say(tostring(ok and e or b)); sleep(2)
 end
 return nil,'scan falhou'
end
local function targets(blocks)
 local out={}
 for _,b in pairs(blocks) do if ore(b) and type(b.x)=='number' and type(b.y)=='number' and type(b.z)=='number' then
  local x,y,z=s.x+b.x,s.y+b.y,s.z+b.z
  local dist=math.abs(b.x)+math.abs(b.y)+math.abs(b.z)
  cfg.catalog[b.name]=true
  if dist>0 and (cfg.priorities[b.name] or 2)>0 and inRange(x,y,z) and not protected(x,y,z) then
   local priority=((cfg.priorities[b.name] or 2)-2)*12
    if cfg.mineMode=='target' and b.name==cfg.targetOre then priority=priority+100 end
   out[#out+1]={x=x,y=y,z=z,score=dist-priority,name=b.name}
  end
 end end
 saveConfig(); table.sort(out,function(a,b) return a.score<b.score end); return out
end
local map={}
local function key(x,y,z) return x..','..y..','..z end
local function remember(blocks)
 map={}
 for _,b in pairs(blocks) do if type(b.x)=='number' and type(b.y)=='number' and type(b.z)=='number' then map[key(s.x+b.x,s.y+b.y,s.z+b.z)]=b end end
end
local function plan(target)
 local function h(x,y,z) return math.abs(x-target.x)+math.abs(y-target.y)+math.abs(z-target.z) end
 local start={x=s.x,y=s.y,z=s.z,g=0}; start.f=h(start.x,start.y,start.z)
 local open={start}; local best={[key(start.x,start.y,start.z)]=0}; local count=0
 while #open>0 and count<3500 do
  count=count+1; local bi=1; for i=2,#open do if open[i].f<open[bi].f then bi=i end end
  local n=table.remove(open,bi); local nk=key(n.x,n.y,n.z)
  if n.g==best[nk] then
   if h(n.x,n.y,n.z)==0 then local route={}; while n.parent do table.insert(route,1,n.d); n=n.parent end; return route end
   for d,v in ipairs(dirs) do
    local x,y,z=n.x+v[1],n.y+v[2],n.z+v[3]; local k=key(x,y,z); local block=map[k]
    if inRange(x,y,z) and math.max(math.abs(x-s.x),math.abs(y-s.y),math.abs(z-s.z))<=cfg.radius and withinY(y) and not protected(x,y,z) and (not block or safe(block)) then
     local g=n.g+(block and 3 or 1)
     if not best[k] or g<best[k] then best[k]=g; open[#open+1]={x=x,y=y,z=z,g=g,f=g+h(x,y,z),parent=n,d=d} end
    end
   end
  end
  if count%100==0 then sleep(0) end
 end
end
local function approach(target)
 for attempt=1,5 do
  local route=plan(target); if not route then return false end
  if not ensure(#s.path+2*#route+cfg.reserve) then return false end
  local failed=false
  for _,d in ipairs(route) do
   if free()<cfg.free then return false end
   local x,y,z=nextpos(d); local ok=move(d,true,false)
   if not ok then map[key(x,y,z)]={name='blocked'}; failed=true; break end
   map[key(x,y,z)]=nil
  end
  if not failed then return true end
 end
 return false
end
local function travelLayer(goal)
 local dy=goal-cfg.homeY
 local failures=0
 local lastScanY=nil
 while s.y~=dy do
  if checkpoint and not checkpoint() then return false,'retorno solicitado' end
  if free()<cfg.free then return false,'inventario cheio no acesso' end
  local direction=dy<s.y and 6 or 5
  local before=s.y
  if not lastScanY or math.abs(s.y-lastScanY)>=4 then
   local blocks,err=scan(); if not blocks then return false,err end
   remember(blocks); lastScanY=s.y
  end
  local nx,ny,nz=nextpos(direction); local block=map[key(nx,ny,nz)]
  local ok,e=false,'bloco nao permitido no acesso'
  if not block or safe(block) then ok,e=move(direction,true,false) end
  if not ok then
   if remote.abort then return false,'retorno solicitado' end
   local blocks,err=scan(); if not blocks then return false,err end
   remember(blocks); lastScanY=s.y
   local delta=direction==6 and -1 or 1
   local candidates={}
   for _,step in ipairs({2,1}) do
    local y=s.y+delta*math.min(step,math.abs(dy-s.y))
    for _,v in ipairs({{1,0},{-1,0},{0,1},{0,-1},{2,0},{-2,0},{0,2},{0,-2}}) do
     local x,z=s.x+v[1],s.z+v[2]; local b=map[key(x,y,z)]
     if inRange(x,y,z) and not protected(x,y,z) and (not b or safe(b)) then candidates[#candidates+1]={x=x,y=y,z=z} end
    end
   end
   local progressed=false
   for _,target in ipairs(candidates) do
    if remote.abort or free()<cfg.free then break end
    local old=#s.path
    if approach(target) or #s.path>old then progressed=true; break end
   end
   if not progressed then return false,e or 'acesso bloqueado' end
  end
  if s.y==before then failures=failures+1 else failures=0 end
  if failures>=3 then return false,'sem progresso vertical' end
  if math.abs(s.y-dy)%16==0 then print('Acesso Y '..(cfg.homeY+s.y)..' / '..goal) end
 end
 return true
end
local function exploreLayer(goal,visited)
 local candidates={}
 for _,d in ipairs({1,2,3,4,5,6}) do
  local x,y,z=nextpos(d)
  if inRange(x,y,z) and not protected(x,y,z) and math.abs(cfg.homeY+y-goal)<=6 then
   local k=key(x,y,z); local b=map[k]
   if not b or safe(b) then
    candidates[#candidates+1]={d=d,k=k,score=(visited[k] or 0)*100+math.abs(cfg.homeY+y-goal)*3+(d>4 and 4 or 0)}
   end
  end
 end
 table.sort(candidates,function(a,b) return a.score<b.score end)
 for _,a in ipairs(candidates) do
  if remote.abort then return false end
  visited[a.k]=(visited[a.k] or 0)+1
  if move(a.d,true,false) then return true end
 end
 return false
end
local function mission()
 remote.deadline=os.clock()+cfg.missionSeconds; remote.mineDeadline=nil
 remote.status="MINING"
 if remote.abort then return false end
 if not restoreScanner() then return false end
 if not s then return say('Configure HOME primeiro') end
 if not geo then return say('Scanner ausente: restaure o equipamento antes de iniciar') end
 if not cfg.homeY then return say('Registre XYZ HOME na opcao 13') end
 local goal,layerIndex=desiredY()
 if goal<cfg.minY or goal>cfg.maxY then return say('Camada alvo fora dos limites') end
 local ms=modemSlot(); local md=ms and turtle.getItemDetail(ms)
 if remote.active and cfg.offline~='continue' and math.abs(cfg.homeY-goal)>48 and md and md.name=='computercraft:wireless_modem_normal' then return say('Camada profunda: use offline continue ou modem Ender') end
 if #s.path>0 then remote.status="RETURNING"; local ok,e=home(); if not ok then remote.status="BLOCKED"; return say(e) end; remote.status="MINING" end
 local ok,e=service(); if not ok then return say(e) end
 -- User prepares a straight six-block exit, outside protected cube.
 for i=1,cfg.protect+1 do if not move(s.homeDir,false,false) then home(); return say('Prepare corredor livre de 6 blocos') end end
 local reached,reason=travelLayer(goal)
 if reached then remote.mineDeadline=os.clock()+cfg.mineSeconds end
 if not reached then print('Acesso: '..tostring(reason)) end
 local visited={}
 local idle=0
 for i=1,100 do
  if not reached then break end
  visited[key(s.x,s.y,s.z)]=(visited[key(s.x,s.y,s.z)] or 0)+1
  if checkpoint and not checkpoint() then break end
  if free()<cfg.free or not ensure(#s.path+cfg.reserve+cfg.scanBudget+2) then break end
  local b,err=scan(); if not b then say(err); break end
  remember(b); local ts=targets(b); local progressed=false
  for j=#ts,1,-1 do if math.abs(cfg.homeY+ts[j].y-goal)>6 then table.remove(ts,j) end end
  for j=1,math.min(#ts,8) do
   local before=#s.path
   if approach(ts[j]) then say('Alvo: '..ts[j].name); progressed=true; break end
   if #s.path>before then progressed=true; break end
  end
  if not progressed then
   progressed=exploreLayer(goal,visited)
  end
  if progressed then idle=0 else idle=idle+1 end
  if idle>=2 then break end
 end
 remote.deadline=nil; remote.mineDeadline=nil
 remote.status="RETURNING"; ok,e=home(); if not ok then remote.status="BLOCKED"; return say('RETORNO BLOQUEADO: '..tostring(e)) end
 ok,e=service(); remote.status=ok and 'HOME' or 'BLOCKED'; say(ok and 'HOME: ciclo concluido' or tostring(e)); if ok and reached and layerIndex then cfg.layerIndex=layerIndex%7+1; saveConfig() end; return ok and reached and not remote.abort
end
local function update(quiet)
 if s and (#s.path>0 or s.pending or not dockOK()) then return say('Atualize apenas em HOME') end
 local url=readfile('/geominer.url'); if not url then if quiet then return end; print('URL Raw HTTPS de geominer.lua:'); url=read() end
 if not url:match('^https://raw%.githubusercontent%.com/[%w_.%-]+/[%w_.%-]+/[%w_./%-]+/geominer%.lua$') then return say('URL invalida') end
 if not http then return say('HTTP desativado') end
 local ok,r=pcall(http.get,url,nil,true); if not ok or not r then return say('Download falhou') end
 local code=r.readAll(); r.close(); local version=code:match("local VERSION='([%d.]+)'")
 local function number(v) local a,b,c=v:match('^(%d+)%.(%d+)%.(%d+)$'); return a and tonumber(a)*1000000+tonumber(b)*1000+tonumber(c) end
 writefile('/geominer.url',url)
 if not version or not number(version) or number(version)<=number(VERSION) then return say('Sem atualizacao nova valida') end
 if #code>180000 or not load(code,'@geominer-update','t',{}) then return say('Codigo invalido') end
 writefile('/geominer.new',code); if fs.exists('/geominer.previous') then fs.delete('/geominer.previous') end
 fs.copy('/geominer.lua','/geominer.previous'); fs.delete('/geominer.lua'); fs.move('/geominer.new','/geominer.lua'); writefile('/geominer.url',url)
 say('Atualizado para '..version..'. Reinicie geominer.'); return true
end
local function chunks()
 local origin=s and (s.absolute or cfg.manualHome)
 if not origin then return say('Use opcao 13 para registrar XYZ do HOME') end
 local r=cfg.range+cfg.radius; local x,z=origin.x,origin.z
 print('Execute na dimensao correta como OP:')
 print(('/forceload add %d %d %d %d'):format(x-r,z-r,x+r,z+r))
 print('Para remover (se area exclusiva):')
 print(('/forceload remove %d %d %d %d'):format(x-r,z-r,x+r,z+r))
end
local PROTO='geominer.v3'
local function applyCommand(msg)
 local cmd=msg.cmd
 if cmd=='return' then remote.abort=true; remote.paused=false; remote.continuous=false; remote.mode='return'
 elseif cmd=='start' and (remote.mode=='return' or remote.status=='RETURNING' or remote.status=='MINING') then return false
 elseif cmd=='start' then remote.abort=false; remote.paused=false; remote.continuous=true; if remote.status~='MINING' and remote.status~='RETURNING' then remote.mode='start' end
 elseif cmd=='pause' then remote.paused=true
 elseif cmd=='resume' then remote.paused=false
 elseif cmd=='mode' and s and #s.path==0 and remote.status~='MINING' and ({auto=true,all=true,deep=true,layer=true,target=true})[msg.value] then
  if (msg.value=='layer' or msg.value=='target') and (type(msg.y)~='number' or msg.y%1~=0 or msg.y<cfg.minY or msg.y>cfg.maxY) then return false end
  if msg.value=='target' and type(msg.ore)~='string' then return false end
  cfg.mineMode=msg.value; if msg.y then cfg.layer=msg.y end; cfg.targetOre=msg.ore; saveConfig()
 elseif cmd=='offline' and s and #s.path==0 and (msg.value=='continue' or msg.value=='return') then cfg.offline=msg.value; saveConfig()
 elseif cmd=='timers' and s and #s.path==0 and remote.status~='MINING' and remote.status~='RETURNING' then
  local a,b,c=msg.mine,msg.total,msg.dock
  if type(a)~='number' or type(b)~='number' or type(c)~='number' or a%1~=0 or b%1~=0 or c%1~=0 or a<60 or a>1800 or b<a or b<120 or b>7200 or c<15 or c>300 then return false end
  cfg.mineSeconds,cfg.missionSeconds,cfg.dockSeconds=a,b,c; saveConfig()
 elseif cmd=='addore' and type(msg.ore)=='string' and msg.ore:match('^[%w_]+:[%w_]+$') then cfg.extraOres[msg.ore]=true; saveConfig()
 elseif cmd=='priority' and type(msg.ore)=='string' and type(msg.value)=='number' and msg.value>=0 and msg.value<=3 then cfg.priorities[msg.ore]=msg.value; saveConfig()
 elseif cmd=='all' then cfg.priorities={}; saveConfig()
 elseif cmd=='limits' and s and #s.path==0 and type(msg.homeY)=='number' and type(msg.minY)=='number' and type(msg.maxY)=='number' and msg.minY<=msg.homeY and msg.homeY<=msg.maxY and msg.minY>=-64 and msg.maxY<=319 then cfg.homeY=msg.homeY; cfg.minY=msg.minY; cfg.maxY=msg.maxY; saveConfig()
 elseif cmd=='range' and s and #s.path==0 and type(msg.value)=='number' and msg.value>=6 and msg.value<=48 then cfg.range=math.floor(msg.value); saveConfig()
 elseif cmd~='status' and cmd~='catalog' then return false end
 return true
end
poll=function(force)
 if not cfg.controller or not remote.active then return true end
 local now=os.clock(); if not force and now<remote.next then return true end
 remote.next=now+3
 local restored,why=restoreScanner()
 local side,slot=scannerSide(),modemSlot()
 if not restored or not side or not slot then print('Radio: '..tostring(why)..' / modem ausente'); remote.abort=true; remote.continuous=false; return false end
 local swapped,err=swap(side,slot); if not swapped then print(tostring(err)); remote.abort=true; remote.continuous=false; return false end
 local ok,err=pcall(function()
  rednet.open(side)
  rednet.send(cfg.controller,{kind='poll',status=remote.paused and 'PAUSED' or remote.status,pos=s and {s.x,s.y,s.z},origin=s and (s.absolute or cfg.manualHome),route=s and #s.path,fuel=turtle.getFuelLevel(),free=free(),counts=remote.counts,catalog=cfg.catalog,priorities=cfg.priorities,mineMode=cfg.mineMode,layer=desiredY(),offline=cfg.offline,timers={cfg.mineSeconds,cfg.missionSeconds,cfg.dockSeconds},remaining=remote.deadline and math.max(0,math.floor(math.min(remote.deadline,remote.mineDeadline or math.huge)-os.clock()))},PROTO)
  local deadline=os.clock()+2
  repeat
   local id,msg=rednet.receive(PROTO,math.max(0,deadline-os.clock()))
   if id==cfg.controller and type(msg)=='table' and msg.kind=='command' then
    remote.last=os.clock(); remote.contactCount=(remote.contactCount or 0)+1
    local accepted=true
    if msg.seq and msg.seq~=remote.seq then accepted=applyCommand(msg); remote.seq=msg.seq; remote.accepted=accepted elseif msg.seq then accepted=remote.accepted~=false end
    rednet.send(id,{kind='ack',seq=msg.seq,accepted=accepted},PROTO); break
   end
  until not id or os.clock()>=deadline
  rednet.close(side)
 end)
 local restored,why=restoreScanner()
 if not restored then remote.abort=true; remote.continuous=false; print(why); return false end
 if not ok then print('Radio: '..tostring(err)) end
 if cfg.offline~='continue' and remote.status=='MINING' and os.clock()-remote.last>25 then remote.abort=true; remote.continuous=false; remote.mode='return'; print('Sem sinal: retorno seguro') end
 return ok
end
checkpoint=function()
 poll(false)
 while remote.paused and not remote.abort and not expired() do sleep(1); poll(false) end
 if expired() then print("Tempo da missao atingido; retorno"); return false end
 return not remote.abort
end
local function dockWait()
 remote.deadline=nil; remote.mineDeadline=nil; remote.status='DOCK_WAIT'
 local untilTime=os.clock()+cfg.dockSeconds
 local initial=remote.contactCount or 0
 print('HOME: janela de comandos '..cfg.dockSeconds..' s')
 while os.clock()<untilTime and not remote.abort do poll(true); sleep(1) end
 if remote.abort then return false end
 if (remote.contactCount or 0)==initial or os.clock()-remote.last>10 then
  print('HOME: sem contato recente; aguardando novo start'); remote.continuous=false; return false
 end
 return true
end
local function remoteLoop()
 if not cfg.controller or not s then print('Configure HOME e ID da central primeiro'); return end
 local ok,e=restoreScanner(); if not ok then print(e); return end
 if not modemSlot() then print('Modem individual nao encontrado nos 16 slots'); return end
 print('Scanner OK; modem slot '..modemSlot()..'; central ID '..cfg.controller)
 remote.active=true; remote.last=os.clock(); remote.status=#s.path==0 and 'HOME' or 'IDLE'
 if args[1]=='boot' and #s.path>0 then remote.mode='return'; remote.abort=true end
 while true do
  poll(true)
  if remote.mode=='return' then
   remote.mode='idle'; remote.status='RETURNING'; local ok,e=home(); if ok then ok,e=service() end; remote.status=ok and 'HOME' or 'BLOCKED'; if not ok then print(e) end
  elseif remote.mode=='start' and not remote.paused then
   remote.mode='idle'; remote.abort=false; remote.last=os.clock()
   repeat
    local ok=mission(); remote.deadline=nil; remote.mineDeadline=nil
    if not ok or not remote.continuous or remote.abort then break end
    if not dockWait() then break end
    if remote.paused then remote.continuous=false; break end
   until not remote.continuous or remote.abort
   remote.continuous=false; if #s.path==0 then remote.status='HOME' else remote.status='BLOCKED' end
  end
  sleep(1)
 end
end

local equipmentOK,equipmentError=restoreScanner()
if not equipmentOK then print(equipmentError) end
loadState()
if args[1]=='remote' or args[1]=='boot' then remoteLoop(); return end
if args[1]=='update' then update(); return end
if args[1]=='chunks' then chunks(); return end
if args[1]=='auto-update' then if update(true) then return end end
if not args[1] and s and #s.path==0 and dockOK() and fs.exists('/geominer.url') then if update(true) then return end end
if args[1]=='diagnostico' then print('Scanner: '..tostring(geo~=nil)); print('Modem slot: '..tostring(modemSlot())); print('Central ID: '..tostring(cfg.controller)); print('Turtle ID: '..os.getComputerID()); print('Fuel: '..tostring(fuel())); print('Baus: '..tostring(dockOK())); return end
while true do
 print('\nGEO MINER '..VERSION)
 print(s and ('Pos: '..s.x..','..s.y..','..s.z..' | rota '..#s.path) or 'HOME nao registrado')
 print('1 HOME  2 Minerar  3 Scan')
 print('4 Voltar  5 Continuo  6 Sair')
 print('7 GPS HOME  8 Chunks  9 Update')
 print('10 Parear central  11 Remoto  12 Prioridade')
 print('13 Coordenadas HOME (F3)')
 print('14 Modo de mineracao | '..cfg.mineMode..' Y '..desiredY())
 print('15 Politica sem sinal: '..cfg.offline)
 local a=read()
 if a=='1' then
  if s then say('HOME ja existe; nao sobrescrito') elseif not dockOK() then say('Use baus vanilla acima e abaixo') else
   print('Direcao da frente (F3): n/e/s/w'); local d=({n=1,e=2,s=3,w=4})[read()]
   if d then s={x=0,y=0,z=0,dir=d,homeDir=d,path={}}; save(); say('HOME salvo') else say('Direcao invalida') end
  end
 elseif a=='2' then mission()
 elseif a=='3' then if s then local b,e=scan(); if b then local t=targets(b); print('Alvos permitidos: '..#t); for i=1,math.min(8,#t) do print(t[i].name) end else say(e) end else say('Configure HOME') end
 elseif a=='4' then if s then local ok,e=home(); if ok then ok,e=service() end; say(ok and 'HOME OK' or tostring(e)) end
 elseif a=='5' then while mission() do sleep(cfg.dockSeconds) end
 elseif a=='6' then break
 elseif a=='7' then if s and #s.path==0 and dockOK() then local pos,e=gpsPosition(); if pos then s.absolute=pos; save(); say('GPS HOME salvo') else say(e) end else say('Registre HOME e esteja na estacao') end
 elseif a=='8' then chunks()
 elseif a=='9' then if update() then break end
 elseif a=='10' then print('ID desta turtle: '..os.getComputerID()); print('ID do computador central:'); local id=tonumber(read()); if id and id>=0 and id%1==0 then cfg.controller=id; saveConfig(); print('Central salva') end
 elseif a=='11' then remoteLoop()
 elseif a=='13' then
  if not s or #s.path~=0 or not dockOK() then print('Somente em HOME') else
   print('XYZ do bloco da turtle (F3), separados por espaco:'); local x,y,z=read():match('^%s*(-?%d+)%s+(-?%d+)%s+(-?%d+)%s*$')
   if x then cfg.manualHome={x=tonumber(x),y=tonumber(y),z=tonumber(z)}; cfg.homeY=tonumber(y); saveConfig(); print('HOME XYZ salvo (manual, nao GPS)') else print('XYZ invalido') end
  end
 elseif a=='15' then
  print('return = voltar / continue = autonomia'); local v=read(); print(applyCommand({cmd='offline',value=v}) and 'Salvo' or 'Recusado')
 elseif a=='14' then
  if not s or #s.path~=0 then print('Somente em HOME') else
   print('auto/all/deep/layer/target:'); local m=read(); local msg={cmd='mode',value=m}
   if m=='layer' or m=='target' then print('Camada Y:'); msg.y=tonumber(read()) end
   if m=='target' then print('ID do minerio:'); msg.ore=read() end
   print(applyCommand(msg) and 'Modo salvo' or 'Modo invalido')
  end
 elseif a=='12' then print('ID exato do minerio ou all:'); local n=read(); if n=='all' then cfg.priorities={} else print('0 ignorar, 1 baixa, 2 normal, 3 alta'); local v=tonumber(read()); if v and v>=0 and v<=3 then cfg.priorities[n]=v end end; saveConfig() end
end
]====]
local control=[====[
-- GEO MINER CONTROL 0.3.4
local protocol='geominer.v3'
local side
for _,n in ipairs(peripheral.getNames()) do if peripheral.hasType(n,'modem') and peripheral.call(n,'isWireless') then side=n; break end end
assert(side,'Instale um Wireless Modem no computador')
rednet.open(side)
local target=settings.get('geominer.target')
if not target then print('ID da turtle:'); target=assert(tonumber(read()),'ID invalido'); settings.set('geominer.target',target); settings.save() end
local pending,last,seen,ack
local lastTime
local history={}
local function path() return '/geominer.last.'..target end
local function restore()
 last=nil; lastTime=nil; seen=nil; history={}
 local p=path(); if not fs.exists(p) then p=p..'.bak' end
 if fs.exists(p) then local f=fs.open(p,'r'); local d=textutils.unserialize(f.readAll()); f.close(); if type(d)=='table' then last=d.message; lastTime=d.time; history=d.history or {} end end
end
local function persist()
 local p=path(); local f=assert(fs.open(p..'.tmp','w')); f.write(textutils.serialize({message=last,time=lastTime,history=history})); f.close()
 if fs.exists(p) then if fs.exists(p..'.bak') then fs.delete(p..'.bak') end; fs.move(p,p..'.bak') end
 fs.move(p..'.tmp',p)
end
restore()
local function locate()
 if not last or type(last.pos)~='table' then print('Nenhuma posicao recebida'); return end
 print(('Ultima posicao relativa: %d %d %d'):format(last.pos[1],last.pos[2],last.pos[3]))
 local o=last.origin or settings.get('geominer.origin.'..target)
 if o then print(('XYZ estimado: %d %d %d'):format(o.x+last.pos[1],o.y+last.pos[2],o.z+last.pos[3])) else print('Use home X Y Z para informar a estacao') end
 if lastTime then print('Idade do registro: '..math.max(0,math.floor((os.epoch('utc')-lastTime)/1000))..' s') end
 print('Ultimo contato, nao localizacao ao vivo')
end
local seq=os.epoch('utc')
local function listen()
 while true do
  local id,m=rednet.receive(protocol)
  if id==target and type(m)=='table' then
   if m.kind=='poll' then last=m; seen=os.clock(); lastTime=os.epoch('utc'); if type(m.pos)=='table' then local prev=history[#history]; if not prev or prev[1]~=m.pos[1] or prev[2]~=m.pos[2] or prev[3]~=m.pos[3] then history[#history+1]={m.pos[1],m.pos[2],m.pos[3]}; if #history>100 then table.remove(history,1) end end end; persist(); rednet.send(id,pending or {kind='command',cmd='status'},protocol)
   elseif m.kind=='ack' and pending and m.seq==pending.seq then ack=m.accepted and 'Aceito' or 'Recusado'; pending=nil end
  end
 end
end
local function send(m)
 if pending and m.cmd~='return' then print('Aguarde confirmacao do comando anterior'); return end
 seq=seq+1; m.kind='command'; m.seq=seq; pending=m; ack='Aguardando contato'; print(ack)
end
local function ui()
 print('GEO MINER CONTROL 0.3.4 | ID '..os.getComputerID()..' | Turtle '..target)
 print('start return pause resume status catalog priority all limits range stats pair locate history home exit\nmode offline addore timers')
 while true do
  write('> '); local line=read(); local a={}; for w in line:gmatch('%S+') do a[#a+1]=w end
  local c=a[1]
  if c=='exit' then return
  elseif c=='pair' then local n=tonumber(a[2]); if n then target=n; settings.set('geominer.target',n); settings.save(); pending=nil; restore() end
  elseif c=='locate' then locate()
  elseif c=='history' then for i=math.max(1,#history-19),#history do local p=history[i]; print(('%d: %d %d %d'):format(i,p[1],p[2],p[3])) end
  elseif c=='home' then local x,y,z=tonumber(a[2]),tonumber(a[3]),tonumber(a[4]); if x and y and z and x%1==0 and y%1==0 and z%1==0 then settings.set('geominer.origin.'..target,{x=x,y=y,z=z}); settings.save(); print('HOME manual salvo') else print('home X Y Z') end
  elseif c=='status' then print('Link: '..(seen and os.clock()-seen<10 and 'ONLINE' or 'OFFLINE')); print('Comando: '..tostring(ack)); if last then print(last.status..' | Pos relativa '..textutils.serialize(last.pos,{compact=true})); print('Fuel: '..tostring(last.fuel)..' | Slots livres: '..last.free); if last.timers then print('Tempos (s): '..table.concat(last.timers,' / ')) end; if last.remaining then print('Tempo restante: '..last.remaining..' s') end; print('Modo: '..tostring(last.mineMode)..' Y '..tostring(last.layer)..' | Offline: '..tostring(last.offline)) end
  elseif c=='catalog' then if last then for n in pairs(last.catalog or {}) do print(n..' = '..((last.priorities or {})[n] or 2)) end end
  elseif c=='stats' then if last then for n,v in pairs(last.counts or {}) do print(n..': '..v) end end
  elseif c=='timers' and tonumber(a[2]) and tonumber(a[3]) and tonumber(a[4]) then send({cmd=c,mine=tonumber(a[2]),total=tonumber(a[3]),dock=tonumber(a[4])})
  elseif c=='mode' and a[2] then send({cmd=c,value=a[2],y=tonumber(a[3]),ore=a[4]})
  elseif c=='offline' and a[2] then send({cmd=c,value=a[2]})
  elseif c=='addore' and a[2] then send({cmd=c,ore=a[2]})
  elseif c=='priority' and a[2] and tonumber(a[3]) then send({cmd=c,ore=a[2],value=tonumber(a[3])})
  elseif c=='limits' and tonumber(a[2]) and tonumber(a[3]) and tonumber(a[4]) then send({cmd=c,homeY=tonumber(a[2]),minY=tonumber(a[3]),maxY=tonumber(a[4])})
  elseif c=='range' and tonumber(a[2]) then send({cmd=c,value=tonumber(a[2])})
  elseif c=='start' or c=='return' or c=='pause' or c=='resume' or c=='all' then send({cmd=c})
  else print('priority <id> <0-3> | limits <HOME Y> <minY> <maxY> | range <6-48>') end
 end
end
parallel.waitForAny(listen,ui)
rednet.close(side)
]====]
local path=turtle and '/geominer.lua' or '/control.lua'
local code=turtle and miner or control
assert(load(code,'@install','t',{}),'Lua invalido')
local args={...}
if args[1]=='clean' then
 if turtle then
  local function chest(fn) local ok,b=fn(); return ok and (b.name=='minecraft:chest' or b.name=='minecraft:trapped_chest' or b.name=='minecraft:barrel') end
  assert(chest(turtle.inspectUp) and chest(turtle.inspectDown),'Coloque a turtle no HOME entre os dois baus antes de limpar')
  print('Confirme que esta no HOME fisico original. A rota e o pareamento serao zerados.')
 else print('Limpar configuracoes, pareamento e historico GEO MINER.') end
 print('Digite LIMPAR para confirmar:')
 if read()~='LIMPAR' then print('Cancelado'); return end
 local dir='/geominer-reset-backup-'..os.epoch('utc')
 fs.makeDir(dir)
 local names={'geominer.state','geominer.state.tmp','geominer.state.bak','geominer.recovery','geominer.config','geominer.config.tmp','geominer.config.bak'}
 for _,n in ipairs(fs.list('/')) do if n:match('^geominer%.last%.%d+') then names[#names+1]=n end end
 for _,n in ipairs(names) do local f='/'..n; if fs.exists(f) and not fs.isDir(f) then fs.copy(f,dir..'/'..n); fs.delete(f) end end
 if fs.exists('/.settings') then fs.copy('/.settings',dir..'/settings.backup') end
 for _,n in ipairs(settings.getNames()) do if n:match('^geominer%.') then settings.unset(n) end end
 settings.save()
 print('Configuracoes zeradas. Backup: '..dir)
end
local backup='/geominer-install-backup'
if not fs.exists(backup) then fs.makeDir(backup) end
for _,name in ipairs({'geominer.lua','control.lua','geominer.previous','geominer.lua.previous','control.lua.previous','geominer.new','geominer.lua.new','control.lua.new','geominer.url'}) do
 local old='/'..name
 if fs.exists(old) and not fs.isDir(old) then
  local dest=backup..'/'..name..'.'..os.epoch('utc')
  fs.copy(old,dest); fs.delete(old)
 end
end
local f=assert(fs.open(path,'w')); f.write(code); f.close()
if turtle then local u=assert(fs.open('/geominer.url','w')); u.write('https://raw.githubusercontent.com/yorukage-DieForU/Bluma-minecraft/main/geominer.lua'); u.close() end
local startup='/startup.lua'
local boot=turtle and "-- GEO MINER MANAGED\nif fs.exists('/geominer.lua') then shell.run('/geominer.lua','boot') end\n" or "-- GEO MINER MANAGED\nif fs.exists('/control.lua') then shell.run('/control.lua') end\n"
local canWrite=true
if fs.exists(startup) and not fs.isDir(startup) then
 local h=assert(fs.open(startup,'r')); local previous=h.readAll(); h.close()
 if not previous:find('-- GEO MINER MANAGED',1,true) then print('startup.lua existente preservado; inicio automatico nao instalado.'); canWrite=false end
end
if fs.exists('/startup') or fs.isDir('/startup.lua') then canWrite=false; print('Startup existente: inicio automatico nao alterado') end
if canWrite then local h=assert(fs.open(startup,'w')); h.write(boot); h.close() end
print(args[1]=='clean' and 'Instalado 0.3.4. Configure HOME e pareamento novamente.' or 'Instalado 0.3.4. HOME, config e pareamento preservados.')
print(turtle and 'Execute geominer' or 'Execute control')
