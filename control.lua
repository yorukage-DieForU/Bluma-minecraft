-- GEO MINER CONTROL 0.5.0
local protocol='geominer.v3'
local side
for _,n in ipairs(peripheral.getNames()) do if peripheral.hasType(n,'modem') and peripheral.call(n,'isWireless') then side=n; break end end
assert(side,'Instale um Wireless Modem no computador')
rednet.open(side)
local target=settings.get('geominer.target')
if not target then print('ID da turtle:'); target=assert(tonumber(read()),'ID invalido'); settings.set('geominer.target',target); settings.save() end
local pending,last,seen,ack
local queue={}
local screen="home"
local offset=0
local itemOffset=0
local notice=""
local reportId
local seq=os.epoch('utc')
local function notify(t) notice=t end
local lastTime
local history={}
local function path() return '/geominer.last.'..target end
local function restore()
 last=nil; lastTime=nil; seen=nil; history={}; pending=nil; queue={}; ack=nil; reportId=nil
 local p=path(); if not fs.exists(p) then p=p..'.bak' end
 if fs.exists(p) then local f=fs.open(p,'r'); local d=textutils.unserialize(f.readAll()); f.close(); if type(d)=='table' then last=d.message; lastTime=d.time; history=d.history or {}; pending=d.pending; queue=d.queue or {}; ack=d.ack; reportId=d.reportId; seq=math.max(seq,d.seq or 0) end end
end
local function latestReport(m) return m and ((m.reports and m.reports[1]) or m.report) end
local function persist()
 local p=path(); local f=assert(fs.open(p..'.tmp','w')); f.write(textutils.serialize({message=last,time=lastTime,history=history,pending=pending,queue=queue,ack=ack,seq=seq,reportId=reportId},{allow_repetitions=true})); f.close()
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
local function listen()
 while true do
  local id,m=rednet.receive(protocol)
  if id==target and type(m)=='table' then
   if m.kind=='poll' then last=m; local latest=latestReport(m); if latest and latest.id~=reportId then reportId=latest.id; notify("Missao recebida! [4] Relatorios"); end; seen=os.clock(); lastTime=os.epoch('utc'); if type(m.pos)=='table' then local prev=history[#history]; if not prev or prev[1]~=m.pos[1] or prev[2]~=m.pos[2] or prev[3]~=m.pos[3] then history[#history+1]={m.pos[1],m.pos[2],m.pos[3]}; if #history>100 then table.remove(history,1) end end end; persist(); rednet.send(id,pending or {kind='command',cmd='status'},protocol)
   elseif m.kind=='ack' and pending and m.seq==pending.seq then ack=pending.cmd..': '..(m.accepted and 'Aceito' or 'Recusado'); pending=table.remove(queue,1); if not m.accepted then queue={}; pending=nil end; notify(ack); persist() end
  end
 end
end
local function send(m)
 seq=seq+1; m.kind='command'; m.seq=seq
 if m.cmd=='return' then queue={}; pending=m
 elseif pending then if #queue>=32 then notify('Fila cheia'); return end; queue[#queue+1]=m; notify('Na fila: '..m.cmd); persist(); return
 else pending=m end
 ack='Aguardando contato: '..m.cmd; notify(ack); persist()
end
local function advanced()
 print('GEO MINER CONTROL 0.5.0 | ID '..os.getComputerID()..' | Turtle '..target)
 print('start return pause resume status catalog priority all limits range stats pair locate history home exit\nmode offline addore timers preset profile waste')
 while true do
  write('> '); local line=read(); local a={}; for w in line:gmatch('%S+') do a[#a+1]=w end
  local c=a[1]
  if c=='exit' or c=='back' then return
  elseif c=='pair' then local n=tonumber(a[2]); if n then target=n; settings.set('geominer.target',n); settings.save(); pending=nil; queue={}; restore() end
  elseif c=='locate' then locate()
  elseif c=='history' then for i=math.max(1,#history-19),#history do local p=history[i]; print(('%d: %d %d %d'):format(i,p[1],p[2],p[3])) end
  elseif c=='home' then local x,y,z=tonumber(a[2]),tonumber(a[3]),tonumber(a[4]); if x and y and z and x%1==0 and y%1==0 and z%1==0 then settings.set('geominer.origin.'..target,{x=x,y=y,z=z}); settings.save(); print('HOME manual salvo') else print('home X Y Z') end
  elseif c=='status' then print('Fila: '..(#queue+(pending and 1 or 0))); if last then print('Turtle: '..tostring(last.version or 'antiga')); print('Motivo: '..tostring(last.reason or 'nao informado')) end; print('Link: '..(seen and os.clock()-seen<10 and 'ONLINE' or 'OFFLINE')); print('Comando: '..tostring(ack)); if last then print(last.status..' | Pos relativa '..textutils.serialize(last.pos,{compact=true})); print('Fuel: '..tostring(last.fuel)..' | Slots livres: '..last.free); if last.timers then print('Tempos (s): '..table.concat(last.timers,' / ')) end; if last.remaining then print('Tempo restante: '..last.remaining..' s') end; print('Modo: '..tostring(last.mineMode)..' Y '..tostring(last.layer)..' | Offline: '..tostring(last.offline)) end
  elseif c=='catalog' then if last then for n in pairs(last.catalog or {}) do print(n..' = '..((last.priorities or {})[n] or 2)) end end
  elseif c=='stats' then if last then for n,v in pairs(last.counts or {}) do print(n..': '..v) end end
  elseif c=='timers' and tonumber(a[2]) and tonumber(a[3]) and tonumber(a[4]) then send({cmd=c,mine=tonumber(a[2]),total=tonumber(a[3]),dock=tonumber(a[4])})
  elseif c=='mode' and a[2] then send({cmd=c,value=a[2],y=tonumber(a[3]),ore=a[4]})
  elseif c=='offline' and a[2] then send({cmd=c,value=a[2]})
  elseif c=='addore' and a[2] then send({cmd=c,ore=a[2]})
  elseif c=='priority' and a[2] and tonumber(a[3]) then send({cmd=c,ore=a[2],value=tonumber(a[3])})
  elseif c=='limits' and tonumber(a[2]) and tonumber(a[3]) and tonumber(a[4]) then send({cmd=c,homeY=tonumber(a[2]),minY=tonumber(a[3]),maxY=tonumber(a[4])})
  elseif c=='range' and tonumber(a[2]) then send({cmd=c,value=tonumber(a[2])})
  elseif c=='profile' and a[2] then local ores={}; for i=3,#a do ores[#ores+1]=a[i] end; send({cmd=c,value=a[2],ores=ores})
  elseif c=='waste' and (a[2]=='on' or a[2]=='off') then send({cmd=c,value=a[2]=='on'})
  elseif c=='preset' or c=='start' or c=='return' or c=='pause' or c=='resume' or c=='all' then send({cmd=c})
  else print('priority <id> <0-5> | limits <HOME Y> <minY> <maxY> | range <6-48>') end
 end
end

local function fmt(n) n=math.max(0,math.floor(n or 0)); return ('%02d:%02d:%02d'):format(math.floor(n/3600),math.floor(n/60)%60,n%60) end
local function sum(t) local n=0; for _,v in pairs(t or {}) do n=n+v end; return n end
local function entries(t) local a={}; for k,v in pairs(t or {}) do a[#a+1]={k,v} end; table.sort(a,function(x,y) if x[2]==y[2] then return x[1]<y[1] end return x[2]>y[2] end); return a end
local function draw()
 local w,h=term.getSize(); term.setBackgroundColor(colors.black); term.setTextColor(colors.white); term.clear(); local y=1
 local function line(t,c,b) if y>=h then return end; term.setCursorPos(1,y); term.setBackgroundColor(b or colors.black); term.setTextColor(c or colors.white); term.clearLine(); term.write(tostring(t or ''):sub(1,w)); y=y+1 end
 local online=seen and os.clock()-seen<10
 line(' GEO MINER / 05',colors.white,colors.blue)
 line(' T'..target..' | '..(online and 'ONLINE' or 'OFFLINE / ultimo dado'),online and colors.lime or colors.orange)
 if screen=='home' then
  local m=last or {}; local names={ACCESS='Deslocamento',MINING='Mineracao',RETURNING='Retornando',DOCK_WAIT='Na estacao',HOME='Pronta',BLOCKED='Bloqueada',PREPARING='Preparando',PAUSED='Pausada'}
  line('Estado: '..(names[m.status] or m.status or 'Sem dados'))
  line('Alvo Y '..tostring(m.layer or '?')..' | Fuel '..tostring(m.fuel or '?'))
  line('Slots livres: '..tostring(m.free or '?')..' / 16')
  local r=m.activeReport; if r then line('Mineracao: '..fmt(r.times.mining)..' / '..fmt(r.requested)); line('Acesso: '..fmt(r.times.access)..' | Minerios: '..sum(r.ores)) else line('Mineracao: --'); line('Ultima: '..(latestReport(m) and sum(latestReport(m).items)..' itens no bau' or 'sem relatorio')) end
  line('Motivo: '..tostring(m.reason or '--'),colors.lightGray)
  line('Comando: '..tostring(ack or '--'),colors.lightGray)
  line('Fila: '..(#queue+(pending and 1 or 0))..' | '..(m.version or '?'))
  line('')
  line('[1] Iniciar  [2] Retornar',colors.cyan)
  line('[3] Pausar/continuar',colors.cyan)
  line('[4] Missoes  [5] Configurar',colors.cyan)
  line('[6] Avancado  [7] Localizar',colors.cyan)
 elseif screen=='config' then
  local m=last or {}; local t=m.timers or {}
  line('CONFIGURACAO',colors.cyan); line('Perfil: '..tostring(m.profile or m.mineMode)); line('Minerar: '..fmt(t[1])); line('Limite acesso: '..fmt(t[2])); line('Espera HOME: '..fmt(t[3])); line('Sem sinal: '..tostring(m.offline)); line(''); line('[1] Perfil industrial (60 min)'); line('[2] Tempo de mineracao'); line('[3] Camada / automatico'); line('[4] ID da turtle'); line('[5] Selecionar minerios'); line('[6] Todos sem prioridade'); line('[7] Descarte: '..(m.discardWaste and 'ON' or 'OFF')); line('Aplicar somente no HOME.',colors.orange)
 elseif screen=='reports' then
  local reports=last and (last.reports or (last.report and {last.report})) or {}; local r=reports[offset+1]; line('MISSOES | '..(offset+1)..'/'..#reports,colors.cyan)
  if r then local t=r.times or {}; line('Alvo Y '..r.goal..' | '..(r.ok and 'Camada atingida' or 'Interrompida')); line('Acesso '..fmt(t.access)..' / Mina '..fmt(t.mining)); line('Volta '..fmt(t.returning)..' / Bau '..fmt(t.dock)); line('Meta '..fmt(r.requested)..' | Ores '..sum(r.ores)); line('Fim: '..tostring(r.reason),colors.orange); line('Total: '..fmt((t.access or 0)+(t.mining or 0)+(t.returning or 0)+(t.dock or 0))); line('Itens no bau: '..sum(r.items)..' [Enter detalhes]'); local a=entries(r.items); for i=1,math.min(#a,math.max(0,h-y-2)) do line(a[i][2]..' x '..a[i][1]) end else line('Nenhum relatorio recebido') end
  line('Setas: missao anterior/proxima',colors.lightGray)
 elseif screen=='items' then
  local r=last and last.reports and last.reports[offset+1]; local a=entries(r and r.items); line('ITENS DEPOSITADOS',colors.cyan); for i=(itemOffset or 0)+1,math.min(#a,(itemOffset or 0)+h-5) do line(a[i][2]..' x '..a[i][1]) end
 elseif screen=='location' then
  line('ULTIMO CONTATO',colors.cyan); local m=last or {}; if m.pos then local o=m.origin or settings.get('geominer.origin.'..target); line('Rel: '..table.concat(m.pos,' ')); if o then line('XYZ: '..(o.x+m.pos[1])..' '..(o.y+m.pos[2])..' '..(o.z+m.pos[3])) end; line('Idade: '..fmt(lastTime and (os.epoch('utc')-lastTime)/1000)); line('Nao e posicao ao vivo.') end
 end
 term.setCursorPos(1,h); term.setBackgroundColor(colors.gray); term.setTextColor(colors.white); term.clearLine(); term.write((screen=='home' and (notice~='' and notice or 'ESC sair | teclas 1-7') or 'ESC voltar'):sub(1,w)); term.setBackgroundColor(colors.black); term.setTextColor(colors.white)
end
local function prompt(label)
 term.clear(); term.setCursorPos(1,1); print(label); write('> '); return read()
end
local function ui()
 local timer=os.startTimer(.5)
 while true do
  draw(); local e,k=os.pullEvent()
  if e=='timer' and k==timer then timer=os.startTimer(.5)
  elseif e=='key' then
   if k==keys.escape then if screen=='home' then return elseif screen=='items' then screen='reports' else screen='home' end
   elseif screen=='home' then
    if k==keys.one then send({cmd='start'}) elseif k==keys.two then send({cmd='return'}) elseif k==keys.three then send({cmd=last and last.status=='PAUSED' and 'resume' or 'pause'}) elseif k==keys.four then screen='reports'; offset=0 elseif k==keys.five then screen='config' elseif k==keys.six then term.clear(); term.setCursorPos(1,1); advanced() elseif k==keys.seven then screen='location' end
   elseif screen=='config' then
    if k==keys.one then send({cmd='preset'}); screen='home'
    elseif k==keys.two then local n=tonumber(prompt('Minutos minerando (1-120):')); if n and n>=1 and n<=120 and n%1==0 then send({cmd='timers',mine=n*60,total=math.max(n*60,last and last.timers and last.timers[2] or 5400),dock=last and last.timers and last.timers[3] or 30}); screen='home' end
    elseif k==keys.three then local v=prompt('auto ou camada Y (ex: -54)'); local n=tonumber(v); if v=='auto' then send({cmd='mode',value='auto'}); screen='home' elseif n and n%1==0 and n>=-64 and n<=319 then send({cmd='mode',value='layer',y=n}); screen='home' end
    elseif k==keys.five then local v=prompt('Recursos separados por espaco (ex: coal iron mithril)'); local a={}; for n in v:gmatch('%S+') do a[#a+1]=n end; if #a>0 then send({cmd='profile',value='selected',ores=a}); screen='home' end
    elseif k==keys.six then send({cmd='profile',value='all'}); screen='home'
    elseif k==keys.seven then send({cmd='waste',value=not (last and last.discardWaste)}); screen='home'
    elseif k==keys.four then local n=tonumber(prompt('ID da turtle:')); if n and n>=0 and n%1==0 then target=n; settings.set('geominer.target',n); settings.save(); pending=nil; queue={}; restore(); screen='home' end end
   elseif screen=='reports' then
    if k==keys.down or k==keys.right then offset=math.min(math.max(0,#(last and last.reports or {})-1),offset+1) elseif k==keys.up or k==keys.left then offset=math.max(0,offset-1) elseif k==keys.enter then screen='items'; itemOffset=0 end
   elseif screen=='items' then if k==keys.down then local r=last and last.reports and last.reports[offset+1]; itemOffset=math.min(math.max(0,#entries(r and r.items)-1),itemOffset+1) elseif k==keys.up then itemOffset=math.max(0,(itemOffset or 0)-1) end end
  end
 end
end
parallel.waitForAny(listen,ui)
rednet.close(side)
term.clear(); term.setCursorPos(1,1)
