-- Local integration for the published Shaft.CC panels. No remote API required.
if engine.ActiveGamemode() ~= "deathrun" then return end
local files={"catalog","maps","notices","anim_compat","fonts","buttons","frame","panel","scoreboard","shop","ui","badges","classic","blades","pointshop","gear_data","gear","boombox","arm_models","lidi_guns","anim_paths","archive_play"}
if SERVER then
    AddCSLuaFile()
    for _,name in ipairs(files) do
        local path="shaft_local/"..name..".lua"
        AddCSLuaFile(path)
        local compiled=CompileFile(path)
        if not isfunction(compiled) then error("Shaft client syntax: "..path) end
    end
    util.AddNetworkString("ShaftNotice")
    function ShaftNotify(p,text,kind,duration)
        net.Start("ShaftNotice")
        net.WriteString(text)
        net.WriteUInt(kind or 0,3)
        net.WriteUInt(duration or 3,5)
        net.Send(p)
    end
    include("shaft_local/archive_play.lua")
    include("shaft_local/resources.lua")
    for _,name in ipairs({"highhat","bunnyears","tot/particle_glow_05","models/marquis/tri/tridagger_elite"}) do
        resource.AddSingleFile("materials/"..name..".vtf")
    end
    for _,name in ipairs(file.Find("materials/shaft_detail/*.vtf","GAME")) do
        resource.AddSingleFile("materials/shaft_detail/"..name)
    end
    include("shaft_local/badges.lua")
    include("shaft_local/classic.lua")
    include("shaft_local/blades.lua")
    include("shaft_local/gear.lua")
    include("shaft_local/boombox.lua")
    resource.AddSingleFile("materials/effects/rocketrailsmoke.vmt")
    for _,font in ipairs(file.Find("resource/fonts/*-shaftim.ttf","GAME")) do resource.AddFile("resource/fonts/"..font) end
    local models=include("shaft_local/catalog.lua")
    local maps=include("shaft_local/maps.lua")
    local allowed={}
    for _,path in ipairs(models) do allowed[path]=true end
    local function selected(p)
        if not p:IsFullyAuthenticated() then return end
        local path=p:GetPData("shaft_model","")
        if allowed[path] and util.IsValidModel(path) then return path end
    end
    hook.Add("ChangePlayerModel","ShaftLocal",function(p)
        if p:Team()==TEAM_RUNNER then return ShaftModelPath(selected(p)) end
    end)
    local function apply(p)
        if not IsValid(p) then return end
        local path=selected(p)
        p:SetNWString("shaft_selected",path or "")
        if path and p:Alive() and p:Team()==TEAM_RUNNER then
            local model=ShaftModelPath(path)
            if p:GetModel()~=model then p:SetModel(model) end
            p:ResetSequenceInfo()
            local idle=ShaftIdleSequence(p)
            if idle then p:ResetSequence(idle) end
            p:SetSkin(math.Clamp(tonumber(p:GetPData("shaft_skin",0)) or 0,0,math.max(0,p:SkinCount()-1)))
            local groups=util.JSONToTable(p:GetPData("shaft_groups","{}")) or {}
            for i=0,p:GetNumBodyGroups()-1 do
                p:SetBodygroup(i,math.Clamp(tonumber(groups[i+1]) or 0,0,math.max(0,p:GetBodygroupCount(i)-1)))
            end
            p:SetupHands(p)
        end
    end
    hook.Add("PlayerSpawn","ShaftRestore",function(p) timer.Simple(0,function() apply(p) end) end)
    hook.Add("ShaftProfileReady","ShaftWearAuth",apply)
    util.AddNetworkString("ShaftWear")
    net.Receive("ShaftWear",function(bits,p)
        if not p:IsFullyAuthenticated() or bits>600 or (p.ShaftNext or 0)>CurTime() then return end
        p.ShaftNext=CurTime()+0.4
        local id=net.ReadUInt(16)
        if id~=0 and (not models[id] or not util.IsValidModel(models[id])) then return end
        local skin=net.ReadUInt(8)
        local groups={}
        local count=net.ReadUInt(7)
        if count>64 or bits<31+count*8 then return end
        for i=1,count do groups[i]=net.ReadUInt(8) end
        p:SetPData("shaft_model",models[id] or "")
        p:SetPData("shaft_skin",skin)
        p:SetPData("shaft_groups",util.TableToJSON(groups))
        apply(p)
    end)
    hook.Add("Initialize","ShaftKeys",function()
        hook.Add("ShowTeam","ShaftShop",function(p) p:ConCommand("tts_shop") end)
        hook.Add("ShowSpare1","ShaftThirdPerson",function(p) p:ConCommand("shaft_camera") end)
        hook.Add("ShowSpare2","ShaftRoll",function(p) p:ConCommand("shaft_cases") end)
    end)
else
    for i=3,#files do include("shaft_local/"..files[i]..".lua") end
end
