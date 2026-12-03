-- GEO MINER CONTROL 0.3.1
local protocol='geominer.v3'
local side
for _,n in ipairs(peripheral.getNames()) do if peripheral.hasType(n,'modem') and peripheral.call(n,'isWireless') then side=n; break end end
assert(side,'Instale um Wireless Modem no computador')
rednet.open(side)
local target=settings.get('geominer.target')
if not target then print('ID da turtle:'); target=assert(tonumber(read()),'ID invalido'); settings.set('geominer.target',target); settings.save() end
local pending,last,seen,ack
local seq=os.epoch('utc')
local function listen()
 while true do
  local id,m=rednet.receive(protocol)
  if id==target and type(m)=='table' then
   if m.kind=='poll' then last=m; seen=os.clock(); rednet.send(id,pending or {kind='command',cmd='status'},protocol)
   elseif m.kind=='ack' and pending and m.seq==pending.seq then ack=m.accepted and 'Aceito' or 'Recusado'; pending=nil end
  end
 end
end
local function send(m)
 seq=seq+1; m.kind='command'; m.seq=seq; pending=m; ack='Aguardando contato'; print(ack)
end
local function ui()
 print('GEO MINER CONTROL 0.3.1 | ID '..os.getComputerID()..' | Turtle '..target)
 print('start return pause resume status catalog priority all limits range stats pair exit')
 while true do
  write('> '); local line=read(); local a={}; for w in line:gmatch('%S+') do a[#a+1]=w end
  local c=a[1]
  if c=='exit' then return
  elseif c=='pair' then local n=tonumber(a[2]); if n then target=n; settings.set('geominer.target',n); settings.save(); pending=nil; last=nil; seen=nil end
  elseif c=='status' then print('Link: '..(seen and os.clock()-seen<10 and 'ONLINE' or 'OFFLINE')); print('Comando: '..tostring(ack)); if last then print(last.status..' | Pos relativa '..textutils.serialize(last.pos,{compact=true})); print('Fuel: '..tostring(last.fuel)..' | Slots livres: '..last.free) end
  elseif c=='catalog' then if last then for n in pairs(last.catalog or {}) do print(n..' = '..((last.priorities or {})[n] or 2)) end end
  elseif c=='stats' then if last then for n,v in pairs(last.counts or {}) do print(n..': '..v) end end
  elseif c=='priority' and a[2] and tonumber(a[3]) then send({cmd=c,ore=a[2],value=tonumber(a[3])})
  elseif c=='limits' and tonumber(a[2]) and tonumber(a[3]) and tonumber(a[4]) then send({cmd=c,homeY=tonumber(a[2]),minY=tonumber(a[3]),maxY=tonumber(a[4])})
  elseif c=='range' and tonumber(a[2]) then send({cmd=c,value=tonumber(a[2])})
  elseif c=='start' or c=='return' or c=='pause' or c=='resume' or c=='all' then send({cmd=c})
  else print('priority <id> <0-3> | limits <HOME Y> <minY> <maxY> | range <6-48>') end
 end
end
parallel.waitForAny(listen,ui)
rednet.close(side)
