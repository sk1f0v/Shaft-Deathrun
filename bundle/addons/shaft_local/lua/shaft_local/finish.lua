if not SERVER or engine.ActiveGamemode()~="deathrun" then return end
-- Only use named finish destinations on known BSP layouts.
-- No edits to the BSP or to existing custom zones.
local candidates={
    deathrun_challenging_v1={"finish"}
}
-- Approach faces before the final teleport brushes, in BSP coordinates.
local stone={Vector(6624,3610,81),Vector(6846,3720,220),"max"} -- after trap16
local gates={
    -- Past the closing doors, before the stairs into the choice room.
    deathrun_cb_egypt_v1={Vector(5464,2304,-176),Vector(5552,2560,64)},
    -- Map-authored zone_end_1 / zone_end_2, matching finish_heal.
    deathrun_diggerworld_b2={Vector(9344,-128,0),Vector(9728,384,160)},
    -- tele19_t arrival, before the tele20/21/22/26/44 exits.
    deathrun_holyshit_gmoddn={Vector(3616,-1232,32),Vector(4064,-896,272)},
    deathrun_deluxe_v7_1={Vector(-1472,3496,1),Vector(-960,3624,126),"min"}, -- ctbhop/mp7_ct/ctnade
    deathrun_no_stone_retextured=stone,
}
for map,point in pairs(include("shaft_local/finish_points.lua")) do
    local center=Vector(point[1],point[2],point[3])
    local half=Vector(point[4],point[5],60)
    gates[map]={center-half,center+half}
end
local enabled=CreateConVar("shaft_auto_finish","1",FCVAR_ARCHIVE,"Recognize named finish teleports",0,1)
local disabledPath="deathrun/zones/"..game.GetMap().."_shaft_off.txt"
local store=include("shaft_local/finish_store.lua")
local function hasManualZone()
    for _,z in pairs(ZONE.zones or {}) do if z.type=="end" then return true end end
    return false
end
local function detect()
    if not ZONE or not ZONE.zones then return end
    local changed,off=store.apply(ZONE.zones)
    if off or not enabled:GetBool() or hasManualZone() or (off==nil and file.Exists(disabledPath,"DATA")) then return changed end
    local gate=gates[game.GetMap()]
    if gate then
        ZONE.zones.shaft_auto_gate={type="end",front=gate[3],pos1=gate[1],pos2=gate[2],color=Color(91,190,156)}
        print("[Shaft] Finish ready on "..game.GetMap())
        return true
    end
    if not candidates[game.GetMap()] then return end
    local count=0
    for _,name in ipairs(candidates[game.GetMap()]) do
        for _,dest in ipairs(ents.FindByName(name)) do
            if dest:GetClass()=="info_teleport_destination" then
                local pos=dest:GetPos()
                count=count+1
                ZONE.zones["shaft_auto_"..name]={type="end",pos1=pos-Vector(36,36,18),pos2=pos+Vector(36,36,88),color=Color(91,190,156)}
            end
        end
    end
    print("[Shaft] Finish destinations: "..count)
    return count>0
end
-- sv_zone reloads the saved zones from disk. Automatic finishes only live in memory.
local function ensureFinish()
    if detect() and #player.GetHumans()>0 then ZONE:BroadcastZones() end
end
hook.Add("InitPostEntity","ShaftFinishAuto",ensureFinish)
hook.Add("PostCleanupMap","ShaftFinishAuto",ensureFinish)
hook.Add("DeathrunBeginActive","ShaftFinishAuto",ensureFinish)

local function announce(p,seconds)
    local cs=math.max(1,math.Round(seconds*100))
    local verb=p:GetPData("woman")=="true" and "прошла" or "прошёл"
    DR:ChatBroadcast(string.format("%s %s карту за %02d:%02d:%02d!",p:Nick(),verb,math.floor(cs/6000),math.floor(cs/100)%60,cs%100))
end
hook.Add("ShaftFinishMessage","ShaftChat",announce)

hook.Add("ShaftBeforeFinish","ShaftTimedRun",function(p,seconds)
    if ROUND:GetCurrent()~=ROUND_ACTIVE or not seconds or seconds<=0 then return true end
end)

-- Read the native finish records after Deathrun has committed the run.
util.AddNetworkString("ShaftMapNine")
local function publish(p)
    local rows=sql.Query([[SELECT CAST(r.sid64 AS TEXT) AS uid, COALESCE(NULLIF(p.nick,''),'Игрок') AS nick, MIN(r.seconds) AS best
        FROM deathrun_records r LEFT JOIN shaft_profiles_v1 p ON p.uid=CAST(r.sid64 AS TEXT)
        WHERE r.seconds>0 AND CAST(r.sid64 AS INTEGER)>76561197960265728 AND r.mapname=]]..sql.SQLStr(game.GetMap())..
        " GROUP BY r.sid64 ORDER BY best ASC,r.sid64 ASC")
    if rows==false then ErrorNoHalt("[Shaft] "..sql.LastError().."\n") return end
    rows=rows or {}
    local best={}
    for _,row in ipairs(rows) do
        best[row.uid]=math.max(1,math.Round(tonumber(row.best)*100))
    end
    local count=math.min(9,#rows)
    for _,target in ipairs(p and {p} or player.GetHumans()) do
        net.Start("ShaftMapNine")
        net.WriteUInt(count,4)
        for i=1,count do
            local row=rows[i]
            net.WriteString((row.nick:gsub("%c"," ")))
            net.WriteUInt(best[row.uid],32)
        end
        net.WriteUInt(best[target:SteamID64()] or 0,32)
        net.Send(target)
    end
end
hook.Add("PlayerInitialSpawn","ShaftMapNine",function(p)
    timer.Simple(2,function() if IsValid(p) and not p:IsBot() then publish(p) end end)
end)
hook.Add("DeathrunPlayerFinishMap","ShaftMapNine",function()
    timer.Create("ShaftRefreshNine",0.1,1,function() publish() end)
end)
hook.Add("DeathrunBeginPrep","ShaftMapNine",function() publish() end)
local function syncFinish()
    timer.Create("ShaftSyncFinish",0.25,1,function()
        detect()
        if #player.GetHumans()>0 and ZONE and ZONE.zones then
            ZONE:BroadcastZones()
            publish()
        end
    end)
end
hook.Add("OnReloaded","ShaftFinishAuto",syncFinish)
include("shaft_local/finish_admin.lua")(detect,disabledPath,publish,store)
if #player.GetHumans()>0 then syncFinish() end
