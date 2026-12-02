-- GEO MINER installer 0.2
if not turtle then error('Execute em uma turtle') end
local args={...}
local code=[====[
-- GEO MINER 0.1 - CC:Tweaked / Advanced Peripherals
local VERSION='0.2.0'
local FILE='/geominer.state'
local cfg={radius=8,range=48,protect=5,reserve=160,free=3,scanBudget=80,coal=16}
local args={...}
if not turtle then error('Execute em uma turtle') end
local geo=peripheral.find('geo_scanner') or peripheral.find('geoScanner')
local dirs={{0,0,-1},{1,0,0},{0,0,1},{-1,0,0},{0,1,0},{0,-1,0}}
local opposite={3,4,1,2,6,5}
local s
local function readfile(path)
 local f=fs.open(path,'r'); if not f then return nil end
 local v=f.readAll(); f.close(); return v
end
local function writefile(path,v) local f=assert(fs.open(path,'w')); f.write(v); f.close() end
local function gpsPosition()
 -- Scanner and pickaxe occupy both sides. Temporarily swap scanner for modem.
 local side
 for _,n in ipairs({'left','right'}) do if peripheral.hasType(n,'geo_scanner') or peripheral.hasType(n,'geoScanner') then side=n end end
 local slot
 for i=1,16 do local d=turtle.getItemDetail(i); if d and d.name=='computercraft:wireless_modem_advanced' then slot=i; break end end
 local equip=side=='left' and turtle.equipLeft or turtle.equipRight
 if side and slot then
  if turtle.getItemCount(slot)~=1 then return nil,'Use um unico modem no slot' end
  turtle.select(slot); if not equip() then return nil,'Falha ao equipar modem' end
 end
 local ok,x,y,z=pcall(gps.locate,5,false)
 if side and slot then turtle.select(slot); if not equip() then error('Reinstale scanner manualmente') end end
 turtle.select(1); geo=peripheral.find('geo_scanner') or peripheral.find('geoScanner')
 if ok and x and y and z then return {x=math.floor(x+.5),y=math.floor(y+.5),z=math.floor(z+.5)} end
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
 if b.name=='minecraft:ancient_debris' or b.name:match('^minecraft:.*_ore$') then return true end
 for k,v in pairs(b.tags or {}) do local t=type(k)=='string' and k or v; if type(t)=='string' and (t=='c:ores' or t=='forge:ores' or t:match('^c:ores/') or t:match('^forge:ores/')) then return true end end
 return false
end
local natural={}
for _,n in ipairs({'stone','deepslate','tuff','andesite','diorite','granite','dirt','gravel','netherrack','calcite'}) do natural['minecraft:'..n]=true end
local function safe(b) return b and (natural[b.name] or ore(b)) end
local function turn(d)
 while s.dir~=d do
  s.pending='turn'; save()
  local ok=turtle.turnRight(); if ok then s.dir=s.dir%4+1 end
  s.pending=nil; save(); if not ok then error('Falha ao girar') end
 end
end
local function nextpos(d) local v=dirs[d]; return s.x+v[1],s.y+v[2],s.z+v[3] end
local function protected(x,y,z) return math.max(math.abs(x),math.abs(y),math.abs(z))<=cfg.protect end
local function move(d, mining, returning)
 local x,y,z=nextpos(d)
 if not returning and (math.max(math.abs(x),math.abs(y),math.abs(z))>cfg.range or not ensure(#s.path+2+cfg.reserve)) then return false,'limite/combustivel' end
 if returning and not ensure(#s.path) then return false,'combustivel de retorno' end
 local inspect,dig,go
 if d<=4 then turn(d); inspect,dig,go=turtle.inspect,turtle.dig,turtle.forward
 elseif d==5 then inspect,dig,go=turtle.inspectUp,turtle.digUp,turtle.up
 else inspect,dig,go=turtle.inspectDown,turtle.digDown,turtle.down end
 -- Never break a block on return. Never dig in protected cube.
 for attempt=1,4 do
  local exists,b=inspect()
  if exists then
   if not mining or protected(x,y,z) or not safe(b) or free()<cfg.free then return false,'bloco protegido/obstaculo' end
   if not dig() then return false,'falha ao escavar' end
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
 while #s.path>0 do local ok,e=move(opposite[s.path[#s.path]],false,true); if not ok then return false,e end end
 turn(s.homeDir); return true
end
local function service()
 if #s.path~=0 or s.x~=0 or s.y~=0 or s.z~=0 or not dockOK() then return false,'HOME/bau invalido' end
 local keep=cfg.coal
 for i=1,16 do
  local n=turtle.getItemCount(i); local preserve=0
  if coal(i) then preserve=math.min(n,keep); keep=keep-preserve end
  local item=turtle.getItemDetail(i); if item and (item.name=='computercraft:wireless_modem_advanced' or item.name=='advancedperipherals:geo_scanner') then preserve=n end
  if n>preserve then
   if not chest(turtle.inspectDown) then return false,'bau inferior ausente' end
   turtle.select(i); turtle.dropDown(n-preserve)
   if turtle.getItemCount(i)>preserve then return false,'bau inferior cheio' end
  end
 end
 if not ensure(cfg.reserve+cfg.scanBudget+2*cfg.range) then
  for i=1,16 do if turtle.getItemCount(i)==0 then
   if not chest(turtle.inspectUp) then return false,'bau superior ausente' end
   turtle.select(i); if not turtle.suckUp(64) then break end
   if not coal(i) then return false,'bau superior deve conter apenas carvao' end
   if ensure(cfg.reserve+cfg.scanBudget+2*cfg.range) then break end
  end end
 end
 turtle.select(1)
 return ensure(cfg.reserve+cfg.scanBudget+2*cfg.range),'carvao insuficiente'
end
local function scan()
 if not geo then return nil,'scanner ausente' end
 local fn=geo.scanBlocks or geo.scan; if not fn then return nil,'API desconhecida' end
 -- Guard scan fuel: configured budget; use reported cost if available, conservatively.
 local budget=cfg.scanBudget
 if geo.cost then local ok,c=pcall(geo.cost,cfg.radius); if ok and type(c)=='number' then budget=math.max(budget,math.ceil(c)) end end
 if not ensure(#s.path+cfg.reserve+budget) then return nil,'combustivel para scan' end
 for i=1,8 do
  if not ensure(#s.path+cfg.reserve+budget) then return nil,'combustivel para scan' end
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
  if dist>0 and not protected(x,y,z) and math.max(math.abs(x),math.abs(y),math.abs(z))<=cfg.range then
   local priority=(b.name:find('diamond') or b.name:find('iron') or b.name:find('redstone') or b.name:find('coal')) and 3 or 0
   out[#out+1]={x=x,y=y,z=z,score=dist-priority,name=b.name}
  end
 end end
 table.sort(out,function(a,b) return a.score<b.score end); return out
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
    if math.max(math.abs(x),math.abs(y),math.abs(z))<=cfg.range and math.max(math.abs(x-s.x),math.abs(y-s.y),math.abs(z-s.z))<=cfg.radius and not protected(x,y,z) and (not block or safe(block)) then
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
local function mission()
 if not s then return say('Configure HOME primeiro') end
 if not geo then return say('Scanner ausente: restaure o equipamento antes de iniciar') end
 if #s.path>0 then local ok,e=home(); if not ok then return say(e) end end
 local ok,e=service(); if not ok then return say(e) end
 -- User prepares a straight six-block exit, outside protected cube.
 for i=1,cfg.protect+1 do if not move(s.homeDir,false,false) then home(); return say('Prepare corredor livre de 6 blocos') end end
 local idle=0
 for i=1,100 do
  if free()<cfg.free or not ensure(#s.path+cfg.reserve+cfg.scanBudget+2) then break end
  local b,err=scan(); if not b then say(err); break end
  remember(b); local ts=targets(b); local progressed=false
  for j=1,math.min(#ts,8) do
   local before=#s.path
   if approach(ts[j]) then say('Alvo: '..ts[j].name); progressed=true; break end
   if #s.path>before then progressed=true; break end
  end
  if not progressed then
   -- deterministic straight exploration along original exit direction
   for j=1,4 do if free()<cfg.free or not move(s.homeDir,true,false) then break end; progressed=true end
  end
  if progressed then idle=0 else idle=idle+1 end
  if idle>=2 then break end
 end
 ok,e=home(); if not ok then return say('RETORNO BLOQUEADO: '..tostring(e)) end
 ok,e=service(); say(ok and 'HOME: ciclo concluido' or tostring(e)); return ok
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
 if not s or not s.absolute then return say('Registre GPS HOME primeiro') end
 local r=cfg.range+cfg.radius; local x,z=s.absolute.x,s.absolute.z
 print('Execute na dimensao correta como OP:')
 print(('/forceload add %d %d %d %d'):format(x-r,z-r,x+r,z+r))
 print('Para remover (se area exclusiva):')
 print(('/forceload remove %d %d %d %d'):format(x-r,z-r,x+r,z+r))
end
loadState()
if args[1]=='update' then update(); return end
if args[1]=='chunks' then chunks(); return end
if args[1]=='auto-update' then if update(true) then return end end
if not args[1] and s and #s.path==0 and dockOK() and fs.exists('/geominer.url') then if update(true) then return end end
if args[1]=='diagnostico' then print('Scanner: '..tostring(geo~=nil)); print('Fuel: '..tostring(fuel())); print('Baus: '..tostring(dockOK())); return end
while true do
 print('\nGEO MINER '..VERSION)
 print(s and ('Pos: '..s.x..','..s.y..','..s.z..' | rota '..#s.path) or 'HOME nao registrado')
 print('1 HOME  2 Minerar  3 Scan')
 print('4 Voltar  5 Continuo  6 Sair')
 print('7 GPS HOME  8 Chunks  9 Update')
 local a=read()
 if a=='1' then
  if s then say('HOME ja existe; nao sobrescrito') elseif not dockOK() then say('Use baus vanilla acima e abaixo') else
   print('Direcao da frente (F3): n/e/s/w'); local d=({n=1,e=2,s=3,w=4})[read()]
   if d then s={x=0,y=0,z=0,dir=d,homeDir=d,path={}}; save(); say('HOME salvo') else say('Direcao invalida') end
  end
 elseif a=='2' then mission()
 elseif a=='3' then if s then local b,e=scan(); if b then local t=targets(b); print('Alvos permitidos: '..#t); for i=1,math.min(8,#t) do print(t[i].name) end else say(e) end else say('Configure HOME') end
 elseif a=='4' then if s then local ok,e=home(); if ok then ok,e=service() end; say(ok and 'HOME OK' or tostring(e)) end
 elseif a=='5' then while mission() do sleep(3) end
 elseif a=='6' then break
 elseif a=='7' then if s and #s.path==0 and dockOK() then local pos,e=gpsPosition(); if pos then s.absolute=pos; save(); say('GPS HOME salvo') else say(e) end else say('Registre HOME e esteja na estacao') end
 elseif a=='8' then chunks()
 elseif a=='9' then if update() then break end end
end
]====]
if not load(code,'@geominer','t',{}) then error('Codigo invalido') end
if fs.exists('/geominer.lua') then
 print('Atualize apenas com turtle parada em HOME. Digite SIM:')
 if read()~='SIM' then return end
 if fs.exists('/geominer.previous') then fs.delete('/geominer.previous') end
 fs.copy('/geominer.lua','/geominer.previous'); fs.delete('/geominer.lua')
end
local f=assert(fs.open('/geominer.lua','w')); f.write(code); f.close()
if args[1] and args[1]:match('^https://raw%.githubusercontent%.com/') then
 local u=assert(fs.open('/geominer.url','w')); u.write(args[1]); u.close()
end
print('Instalado. Execute geominer.')
