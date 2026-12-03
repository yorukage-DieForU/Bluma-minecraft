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
