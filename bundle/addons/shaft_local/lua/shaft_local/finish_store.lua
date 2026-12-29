-- Server SQLite is authoritative for local edits. Only map names and bounds travel with Git.
local path="shaft_finishes.json"
local map=game.GetMap()
local store={}
local rows={}
local function query(s)
    local result=sql.Query(s)
    if result==false then ErrorNoHalt("[Shaft finishes] "..sql.LastError().."\n") end
    return result
end
local function valid(name,v)
    if not isstring(name) or not name:match("^[%w_%-]+$") then return false end
    if v=="remove" or v=="reset" then return true end
    if not istable(v) then return false end
    local n=table.Count(v)
    if n~=6 and n~=9 then return false end
    for i=1,n do
        if not isnumber(v[i]) or not (math.abs(v[i])<=65536) then return false end
        if i>3 and i<=6 and v[i]<=v[i-3] then return false end
    end
    return true
end
local function encode(v)
    if isstring(v) then return '"'..v..'"' end
    local parts={}
    for i=1,#v do parts[i]=string.format("%.9g",v[i]) end
    return "["..table.concat(parts,",").."]"
end
local function put(name,v,edited)
    if not valid(name,v) then return false end
    local s="INSERT OR REPLACE INTO shaft_map_finishes(mapname,layout,edited) VALUES ("..
        sql.SQLStr(name)..","..sql.SQLStr(encode(v))..","..(edited and "1" or "0")..")"
    if query(s)==false then return false end
    rows[name]={value=v,edited=edited}
    return true
end
local ready=query("CREATE TABLE IF NOT EXISTS shaft_map_finishes(mapname TEXT PRIMARY KEY,layout TEXT NOT NULL,edited INTEGER NOT NULL)")~=false
local saved=query("SELECT mapname,layout,edited FROM shaft_map_finishes")
ready=ready and saved~=false
for _,r in ipairs(saved or {}) do
    local v=(util.JSONToTable("["..r.layout.."]") or {})[1]
    if valid(r.mapname,v) then rows[r.mapname]={value=v,edited=tonumber(r.edited)==1}
    else ready=false end
end
local function readSeed()
    if not file.Exists(path,"DATA") then return {} end
    local raw=file.Read(path,"DATA")
    if not raw or not raw:match("^%s*{") then return end
    local seed=util.JSONToTable(raw,true,true)
    if not seed then return end
    for name,v in pairs(seed) do if not valid(name,v) then return end end
    return seed
end
local function export()
    local seed=readSeed()
    if not seed or not ready then return false end
    for name,r in pairs(rows) do if r.edited or not seed[name] then seed[name]=r.value end end
    local lines={}
    for name,v in SortedPairs(seed) do lines[#lines+1]='  "'..name..'": '..encode(v) end
    local data="{\n"..table.concat(lines,",\n").."\n}\n"
    if file.Read(path,"DATA")==data then return true end
    file.Write(path,data)
    return file.Read(path,"DATA")==data
end
local function bounds(a,b)
    return {a.x,a.y,a.z,b.x,b.y,b.z}
end
-- Migrate old ULX edits before importing defaults, including disabled finishes.
if ready then
    local dir="deathrun/zones/"
    for _,f in ipairs(file.Find(dir.."*.txt","DATA")) do
        local name=f:match("^([%w_%-]+)%.txt$")
        if name and not rows[name] and not name:match("_shaft_off$") and not file.Exists(dir..name.."_shaft_off.txt","DATA") then
            local z=(util.JSONToTable(file.Read(dir..f,"DATA") or "") or {}).shaft_manual
            if z and z.type=="end" and isvector(z.pos1) and isvector(z.pos2) then
                local v=bounds(z.pos1,z.pos2)
                if isvector(z.shaftBoard) then v[7],v[8],v[9]=z.shaftBoard.x,z.shaftBoard.y,z.shaftBoard.z end
                put(name,v,true)
            end
        end
        local off=f:match("^([%w_%-]+)_shaft_off%.txt$")
        if off and not rows[off] then put(off,"remove",true) end
    end
    for name,v in pairs(readSeed() or {}) do
        local r=rows[name]
        if not r or (not r.edited and encode(r.value)~=encode(v)) then put(name,v,false) end
    end
    if not export() then ErrorNoHalt("[Shaft finishes] Check data/"..path.." before publishing\n") end
end
function store.save(mode,lo,hi,board)
    local v=lo and bounds(lo,hi) or mode
    if board and lo then v[7],v[8],v[9]=board.x,board.y,board.z end
    if not ready or not put(map,v,true) then return false end
    return true,export()
end
function store.apply(zones)
    if not rows[map] then return false,nil end
    local v=rows[map].value
    if store.loaded==zones then return false,v=="remove" end
    store.loaded=zones
    for k,z in pairs(zones) do if z.type=="end" then zones[k]=nil end end
    if istable(v) then
        zones.shaft_manual={type="end",pos1=Vector(v[1],v[2],v[3]),pos2=Vector(v[4],v[5],v[6]),color=color_white,shaftCustom=true}
        if v[7] then zones.shaft_manual.shaftBoard=Vector(v[7],v[8],v[9]) end
    end
    return true,v=="remove"
end
return store
