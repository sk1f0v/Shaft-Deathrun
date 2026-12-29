local function report()
    file.Write("shaft_status.json", util.TableToJSON({
        name=game.GetMap(), mode=engine.ActiveGamemode(),
        players=player.GetCount(), max_players=game.MaxPlayers(),
        lan=GetConVar("sv_lan"):GetBool(), host=GetHostName(), tick=engine.TickCount()
    }))
end
timer.Create("ShaftLocalStatus",5,0,report)
hook.Add("ShutDown","ShaftLocalStatus",function() file.Delete("shaft_status.json") end)

for _,name in ipairs({"profiles","chat","finish"}) do
    local ok,err=pcall(include,"shaft_local/"..name..".lua")
    if not ok then ErrorNoHalt("[Shaft] "..tostring(err).."\n") end
end
