-- Local profiles share the server's SQLite database across map changes.
if not SERVER or engine.ActiveGamemode()~="deathrun" then return end
local start=CreateConVar("shaft_start_points","50",FCVAR_ARCHIVE,"Starting balance",0,100000)
local function db(q)
    local r=sql.Query(q)
    if r==false then error("Shaft SQLite: "..sql.LastError()) end
    return r or {}
end
db([[CREATE TABLE IF NOT EXISTS shaft_profiles_v1 (
    uid TEXT PRIMARY KEY, nick TEXT, points INTEGER NOT NULL, kills INTEGER DEFAULT 0,
    deaths INTEGER DEFAULT 0, wins INTEGER DEFAULT 0, finishes INTEGER DEFAULT 0,
    minutes INTEGER DEFAULT 0, owned INTEGER DEFAULT 0, equipped INTEGER DEFAULT 0
)]])
local function key(p)
    if not IsValid(p) or not p:IsPlayer() or p:IsBot() or not p:IsFullyAuthenticated() then return end
    local id=p:SteamID64()
    if id and id~="0" and id:match("^%d+$") then return sql.SQLStr(id) end
end
local function load(p)
    local k=key(p)
    if not k then return end
    local nick=sql.SQLStr(p:Nick())
    db("INSERT OR IGNORE INTO shaft_profiles_v1(uid,nick,points) VALUES("..k..","..nick..","..start:GetInt()..")")
    db("UPDATE shaft_profiles_v1 SET nick="..nick.." WHERE uid="..k)
    local row=db("SELECT * FROM shaft_profiles_v1 WHERE uid="..k)[1]
    for _,field in ipairs({"points","owned","equipped","wins","kills","deaths","minutes","finishes"}) do
        p:SetNWInt("shaft_"..field,tonumber(row[field]))
    end
    local first=p.ShaftProfile~=k
    p.ShaftProfile=k
    if first then hook.Run("ShaftProfileReady",p) end
    return row
end
local function update(p,change,condition)
    local k=key(p)
    if not k then return end
    if p.ShaftProfile~=k then load(p) end
    db("UPDATE shaft_profiles_v1 SET "..change.." WHERE uid="..k..(condition or ""))
    return load(p)
end
-- Retire legacy trail callbacks on Lua refresh without deleting saved purchases.
concommand.Remove("shaft_trail")
hook.Remove("PlayerDeath","ShaftClearTrail")
for _,p in ipairs(player.GetHumans()) do
    if IsValid(p.ShaftTrail) then p.ShaftTrail:Remove() end
end
local function spawn(p)
    timer.Simple(0.4,function() if IsValid(p) then load(p) end end)
end
hook.Add("PlayerSpawn","ShaftAccount",spawn)
hook.Add("PlayerAuthed","ShaftAccount",spawn)
hook.Add("PlayerDeath","ShaftDeathStats",function(p)
    update(p,"deaths=deaths+1")
end)
local function rewardAmount(kind,default)
    local cv=GetConVar("deathrun_pointshop_"..kind.."_reward")
    local amount=math.Clamp(cv and cv:GetInt() or default,0,100000)
    if amount>=1 and amount<=30 then return amount*10 end
    return amount
end
local function reward(p,field,cvar)
    local amount=rewardAmount(cvar,0)
    if update(p,field.."="..field.."+1,points=points+"..amount) and amount>0 then
        ShaftNotify(p,"Ты получил "..amount.." поинтов "..(field=="wins" and "за победу в раунде" or "за прохождение карты").."!",0,3)
    end
end
util.AddNetworkString("ShaftPresence")
hook.Add("ShaftPresence","ShaftPlayerMessage",function(p,joined)
    local female=not p:IsBot() and p:GetPData("woman","false")=="true"
    if joined then p:SetNWBool("shaft_woman",female) end
    local text=joined and (female and " зашла на сервер." or " зашел на сервер.")
        or (female and " вышла с сервера." or " вышел с сервера.")
    net.Start("ShaftPresence")
    net.WriteString(p:SteamID())
    net.WriteString(p:Nick())
    net.WriteString(text)
    net.Broadcast()
end)
concommand.Add("shaft_gender",function(p,_,args)
    if not key(p) or (args[1]~="0" and args[1]~="1") or (p.ShaftGenderNext or 0)>CurTime() then return end
    p.ShaftGenderNext=CurTime()+0.3
    local female=args[1]=="1"
    p:SetPData("woman",tostring(female))
    p:SetNWBool("shaft_woman",female)
end)
util.AddNetworkString("ShaftKillReward")
-- Existing servers can still have the original archived default.
timer.Simple(0,function()
    local cv=GetConVar("deathrun_pointshop_kill_reward")
    if cv and cv:GetInt()==5 then cv:SetInt(100) end
end)
hook.Add("PlayerDeath","ShaftKill",function(victim,_,p)
    if ROUND:GetCurrent()~=ROUND_ACTIVE or not IsValid(p) or not p:IsPlayer() or p:IsBot() or p==victim then return end
    if victim:IsBot() then return end
    local a,b=p:Team(),victim:Team()
    if not ((a==TEAM_RUNNER and b==TEAM_DEATH) or (a==TEAM_DEATH and b==TEAM_RUNNER)) then return end
    local amount=rewardAmount("kill",100)
    if not update(p,"kills=kills+1,points=points+"..amount) or amount==0 then return end
    net.Start("ShaftKillReward")
    net.WriteString("Вы получили "..amount.." поинтов убийство "..victim:Nick().."!")
    net.Send(p)
end)
hook.Add("DeathrunRoundWin","ShaftWin",function(id)
    if id~=TEAM_RUNNER and id~=TEAM_DEATH then return end
    if #player.GetBots()>0 then return end
    for _,p in ipairs(player.GetHumans()) do if p:Team()==id then reward(p,"wins","win") end end
end)
hook.Add("DeathrunPlayerFinishMap","ShaftFinish",function(p) reward(p,"finishes","finish") end)
timer.Create("ShaftMinutes",60,0,function()
    for _,p in ipairs(player.GetHumans()) do update(p,"minutes=minutes+1") end
end)
local best,nextBest={},0
local function resetBest() nextBest=0 end
hook.Add("DeathrunPlayerFinishMap","ShaftRefreshBest",resetBest)
hook.Add("ShaftRecordsRemoved","ShaftRefreshBest",resetBest)
local function snapshot()
    local rows=db("SELECT nick,kills,deaths,wins,finishes,minutes FROM shaft_profiles_v1 ORDER BY wins DESC,finishes DESC,kills DESC,minutes DESC LIMIT 100")
    if CurTime()>=nextBest and sql.TableExists("deathrun_records") then
        nextBest=CurTime()+60
        best=db([[SELECT r.mapname AS map, COALESCE(p.nick,'—') AS nick, MIN(r.seconds) AS seconds
            FROM deathrun_records r LEFT JOIN shaft_profiles_v1 p ON p.uid=CAST(r.sid64 AS TEXT)
            WHERE r.seconds>0 AND CAST(r.sid64 AS INTEGER)>76561197960265728 GROUP BY r.mapname ORDER BY r.mapname LIMIT 100]])
    end
    local players={}
    for _,p in ipairs(player.GetHumans()) do
        if not p.ShaftProfile then load(p) end
        players[#players+1]={nick=p:Nick(),ping=p:Ping(),team=team.GetName(p:Team()),alive=p:Alive()}
    end
    file.Write("shaft_community.json",util.TableToJSON({rank=rows,records=best,players=players,map=game.GetMap(),time=os.time()}))
end
timer.Create("ShaftCommunity",5,0,snapshot)
for _,p in ipairs(player.GetHumans()) do spawn(p) end

