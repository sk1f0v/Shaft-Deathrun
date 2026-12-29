-- Run once from the dedicated server console. No player can claim ownership.
concommand.Add("shaft_owner_setup",function(p,_,args)
    if IsValid(p) or not game.IsDedicated() then return end
    local uid=args[1] or ""
    local sid=util.SteamIDFrom64(uid)
    if not uid:match("^7656119%d%d%d%d%d%d%d%d%d%d$") or not sid or not sid:match("^STEAM_0:[01]:%d+$") or util.SteamIDTo64(sid)~=uid then
        print("shaft_owner_setup <SteamID64>")
        return
    end
    local existing=string.Trim(file.Read("shaft_owner.txt","DATA") or "")
    if existing~="" and existing~=uid then print("Owner already configured.") return end
    if not ULib or not ULib.ucl or not ULib.ucl.groups.superadmin then print("ULib not ready.") return end
    file.Write("shaft_owner.txt",uid)
    if file.Read("shaft_owner.txt","DATA")~=uid then print("Owner file write failed.") return end
    local user=ULib.ucl.users[sid] or {}
    ULib.ucl.addUser(sid,user.allow,user.deny,"superadmin")
    print("Owner configured.")
end)
