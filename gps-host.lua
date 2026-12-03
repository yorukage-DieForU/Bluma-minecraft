-- Run on four stationary computers with Ender Modems.
local a={...}; local x,y,z=tonumber(a[1]),tonumber(a[2]),tonumber(a[3])
if not x or not y or not z then error('Uso: gps-host X Y Z') end
shell.run('gps','host',tostring(x),tostring(y),tostring(z))
