-- Keep Steam on the OS default route. Restrict joins to the selected overlay.
local vpn = file.Read("shaft_vpn_prefix.txt", "DATA") or ""
if vpn ~= "" then
    print("[Shaft] VPN only: " .. vpn .. ".x.x.x")
    hook.Add("CheckPassword", "ShaftVpnOnly", function(_, address)
        local prefix = (address or ""):match("^(%d+)%.")
        if (vpn ~= "26" and vpn ~= "25") or prefix ~= vpn then
            return false, "Connect via the server VPN."
        end
    end)
end
local function report()
    local authenticated, profiles = 0, 0
    for _,p in ipairs(player.GetHumans()) do
        if p:IsFullyAuthenticated() then authenticated = authenticated + 1 end
        if p.ShaftProfile then profiles = profiles + 1 end
    end
    file.Write("shaft_status.json", util.TableToJSON({
        name=game.GetMap(), mode=engine.ActiveGamemode(),
        authenticated=authenticated, profiles=profiles, players=player.GetCount(), max_players=game.MaxPlayers(),
        lan=GetConVar("sv_lan"):GetBool(), host=GetHostName(), tick=engine.TickCount()
    }))
end
timer.Create("ShaftLocalStatus",5,0,report)
hook.Add("ShutDown","ShaftLocalStatus",function() file.Delete("shaft_status.json") end)

for _,name in ipairs({"profiles","chat","finish"}) do
    local ok,err=pcall(include,"shaft_local/"..name..".lua")
    if not ok then ErrorNoHalt("[Shaft] "..tostring(err).."\n") end
end
