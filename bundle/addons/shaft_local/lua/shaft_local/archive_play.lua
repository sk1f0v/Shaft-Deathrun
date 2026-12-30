-- LiDi equipment adapted to Deathrun. No Murder roles or remote TTS dependencies.
local variants=include("shaft_local/anim_paths.lua")
local hands=include("shaft_local/arm_models.lua")
local catalog={}
for _,path in ipairs(include("shaft_local/catalog.lua")) do catalog[path]=true end
local function usable(p,i)
    if not i or i<0 then return false end
    local name=string.lower(p:GetSequenceName(i) or "")
    return name~="" and name~="reference" and name~="ragdoll" and name~="tpose" and name~="a_proportions"
end
for path,variant in pairs(variants) do
    catalog[variant]=true
    hands[variant]=hands[path]
end
function ShaftNeedsArms(model)
    return catalog[model] and not hands[model]
end
function ShaftModelPath(path)
    local variant=variants[path]
    if variant and file.Exists(variant,"GAME") then return variant end
    return path
end
function ShaftIdleSequence(p)
    for _,name in ipairs({"idle_all_01","idle_all_02","idle_unarmed","idle_passive","idle_suitcase"}) do
        local seq=p:LookupSequence(name)
        if usable(p,seq) then return seq end
    end
    for _,act in ipairs({ACT_HL2MP_IDLE,ACT_HL2MP_IDLE_PASSIVE,ACT_HL2MP_IDLE_PISTOL}) do
        local seq=p:SelectWeightedSequence(act)
        if usable(p,seq) then return seq end
    end
end
-- Some older player rigs have no knife-specific animation set.
local fallback={
    [ACT_MP_STAND_IDLE]=ACT_HL2MP_IDLE,[ACT_MP_WALK]=ACT_HL2MP_WALK,
    [ACT_MP_RUN]=ACT_HL2MP_RUN,[ACT_MP_CROUCH_IDLE]=ACT_HL2MP_IDLE_CROUCH,
    [ACT_MP_CROUCHWALK]=ACT_HL2MP_WALK_CROUCH,[ACT_MP_JUMP]=ACT_HL2MP_JUMP
}
local decisions={}
hook.Add("TranslateActivity","ShaftModelActivity",function(p,act)
    local base=fallback[act]
    local model=p:GetModel()
    if not base or not catalog[model] then return end
    local actual=p:TranslateWeaponActivity(act)
    if actual==act then actual=base end
    local key=model.."/"..act.."/"..actual
    if not decisions[key] then
        local result=actual
        if not usable(p,p:SelectWeightedSequence(actual)) then
            result=base
            if not usable(p,p:SelectWeightedSequence(base)) then
                local idle=ShaftIdleSequence(p)
                if idle then result=p:GetSequenceActivity(idle) end
            end
        end
        decisions[key]=result
    end
    return decisions[key]
end)
if SERVER then
    hook.Add("PlayerSetHandsModel","ShaftMatchingHands",function(p,h)
        if not IsValid(p) or not IsValid(h) then return end
        local model=p:GetModel()
        if not catalog[model] then return end
        local path=hands[model]
        if not path or not util.IsValidModel(path) then path="models/weapons/c_arms_citizen.mdl" end
        h:SetModel(path)
        h:SetSkin(math.Clamp(p:GetSkin(),0,math.max(0,h:SkinCount()-1)))
        h:SetBodyGroups("00000000")
        return true
    end)
end

-- Preserve the map's weapon classes, ammo types and Deathrun damage hooks.
local guns=include("shaft_local/lidi_guns.lua")
hook.Add("Initialize","ShaftLiDiWeapons",function()
    for class,profile in pairs(guns) do
        local w=weapons.GetStored(class)
        if w then
            w.Primary=table.Copy(w.Primary or {})
            for k,v in pairs(profile.Primary) do w.Primary[k]=v end
        else
            profile.Base="weapon_cs_base"
            profile.Spawnable=false
            profile.UseHands=true
            profile.Slot=class=="weapon_elite" and 1 or 3
            profile.Primary.Ammo=class=="weapon_elite" and "pistol" or "smg1"
            profile.Secondary={Ammo="none",Automatic=false}
            weapons.Register(profile,class)
        end
    end
end)

if SERVER then
    local function logStage(stage)
        print("[ShaftRound] "..os.date("%H:%M:%S").." "..game.GetMap().." "..stage)
    end
    for _,event in ipairs({"DeathrunBeginPrep","DeathrunBeginOver","PreCleanupMap","PostCleanupMap","PlayerDeath"}) do
        local stage=event
        hook.Add(stage,"ShaftRoundTimeline",function() logStage(stage) end)
    end
end

-- RTD reconstruction from Shaft screenshots and rule 2.DR.1.
local function movement(p,mv)
    local speed=p:GetNWFloat("shaft_dice_speed",1)
    if speed==1 or not p:Alive() or ROUND:GetCurrent()~=ROUND_ACTIVE then return end
    local limit=p:GetWalkSpeed()*speed
    mv:SetMaxClientSpeed(limit)
    mv:SetMaxSpeed(limit)
end
hook.Add("SetupMove","ShaftDiceSpeed",movement)
if CLIENT then
    hook.Add("InitPostEntity","ShaftAnimationCheck",function()
        timer.Simple(5,function()
            local p=LocalPlayer()
            if not IsValid(p) or p:GetSequenceCount()>20 then return end
            if p:LookupSequence("_base_wiltos_enabled_")>=0 or p:LookupSequence("_yufu_anims_ok_")>=0 then
                print("[Shaft] Не удалось загрузить анимации игрока. Возможен конфликт аддонов Workshop.")
            end
        end)
    end)
    net.Receive("ShaftDice",function()
        local p=net.ReadEntity()
        local msg=net.ReadString()
        local loss=msg:find("^потерял") or msg:find("пинок") or msg:find("увеличенную гравитацию") or msg:find("низкую скорость")
        local shade=msg:find("^ничего ") and color_white or loss and Color(190,45,35) or Color(70,135,20)
        local who=IsValid(p) and team.GetColor(p:Team()) or color_white
        if IsValid(p) and p:GetNWBool("shaft_woman") then
            msg=msg:gsub("^получил ","получила "):gsub("^потерял ","потеряла "):gsub("^ничего не получил","ничего не получила")
        end
        local verb,result=msg:match("^(%S+) (.+)$")
        chat.AddText(Color(145,65,145),"[Кости] ",who,IsValid(p) and p:Nick() or "Игрок",color_white," "..(verb or msg).." ",shade,result or "")
    end)
    return
end
util.AddNetworkString("ShaftDice")
local cd=CreateConVar("shaft_rtd_cooldown","60",FCVAR_ARCHIVE,"Seconds between rolls",1,3600)
-- 50 is visible in the archived chat. The requested server range is 20 to 99.
local lossMin=CreateConVar("shaft_rtd_loss_min","20",FCVAR_ARCHIVE,"Minimum HP lost on a bad roll",1,100)
local lossMax=CreateConVar("shaft_rtd_loss_max","99",FCVAR_ARCHIVE,"Maximum HP lost on a bad roll",1,100)
local function clear(p)
    if not IsValid(p) then return end
    local gravity=p.ShaftDiceGravity
    if gravity then
        if math.abs(p:GetGravity()-gravity.applied)<0.0001 then p:SetGravity(gravity.original) end
        p.ShaftDiceGravity=nil
    end
    if p:GetNWFloat("shaft_dice_speed",1)~=1 then p:SetNWFloat("shaft_dice_speed",1) end
end
local function reset()
    for _,p in ipairs(player.GetAll()) do clear(p) end
end
for _,name in ipairs({"DeathrunBeginOver","DeathrunBeginPrep","DeathrunBeginWaiting"}) do hook.Add(name,"ShaftDiceReset",reset) end
hook.Add("PlayerDeath","ShaftDiceReset",clear)
hook.Add("PlayerSpawn","ShaftDiceReset",clear)
-- Track eligibility separately from temporary effects. Respawning or reconnecting
-- during the same round must not turn a roll into a ranked run.
hook.Add("DeathrunBeginActive","ShaftDiceNewRun",function() DR.ShaftDiceRuns={} end)
local function gravity(p,factor)
    local original=p:GetGravity()
    local applied=(original==0 and 1 or original)*factor
    p.ShaftDiceGravity={original=original,applied=applied}
    p:SetGravity(applied)
end
local empty="ничего не получил.."
-- Shaft TTS sh_slap.lua uses two independent horizontal impulses and +10 Z.
-- Preserve the length of the zero-damage slap, but aim the full impulse.
local slapSounds={
    "physics/body/body_medium_impact_hard1.wav",
    "physics/body/body_medium_impact_hard2.wav",
    "physics/body/body_medium_impact_hard3.wav",
    "physics/body/body_medium_impact_hard5.wav",
    "physics/body/body_medium_impact_hard6.wav",
    "physics/body/body_medium_impact_soft5.wav",
    "physics/body/body_medium_impact_soft6.wav",
    "physics/body/body_medium_impact_soft7.wav"
}
local effects={
    function(p) gravity(p,1.6) return "получил увеличенную гравитацию" end,
    function(p) gravity(p,1/1.6) return "получил уменьшенную гравитацию" end,
    function(p) p:SetNWFloat("shaft_dice_speed",0.55) return "получил низкую скорость" end,
    function(p) p:SetNWFloat("shaft_dice_speed",1.6) return "получил высокую скорость" end,
    function(p) p:SetHealth(p:Health()+50) return "получил 50 единиц здоровья" end,
    function(p)
        local a,b=lossMin:GetInt(),lossMax:GetInt()
        local loss=math.random(math.min(a,b),math.max(a,b))
        local hp=p:Health()
        if hp<=loss then p:Kill() else p:SetHealth(hp-loss) end
        local amount=math.min(hp,loss)
        local unit="единиц"
        if amount%100<11 or amount%100>14 then
            if amount%10==1 then unit="единицу" elseif amount%10>=2 and amount%10<=4 then unit="единицы" end
        end
        return "потерял "..amount.." "..unit.." здоровья"
    end,
    function(p)
        local class="weapon_hegrenade"
        if p:HasWeapon(class) or not IsValid(p:Give(class)) then return empty end
        p:SelectWeapon(class)
        return "получил осколочную гранату"
    end,
    function(p)
        local x,y=math.random(-225,225),math.random(-225,225)
        p:SetVelocity(p:GetAimVector()*math.sqrt(x*x+y*y+10*10))
        p:EmitSound(slapSounds[math.random(#slapSounds)])
        return "получил пинок"
    end,
    function() return empty end
}
local function roll(p)
    if not IsValid(p) or not p:Alive() or (p:Team()~=TEAM_RUNNER and p:Team()~=TEAM_DEATH) or ROUND:GetCurrent()~=ROUND_ACTIVE then
        if IsValid(p) then p:DeathrunChatPrint("[Кости] Бросок доступен живым участникам обеих команд во время раунда.") end
        return
    end
    local wait=math.ceil((p.ShaftRollTime or 0)-CurTime())
    if wait>0 then p:DeathrunChatPrint("[Кости] Подождите "..wait.." сек.") return end
    clear(p)
    p.ShaftRollTime=CurTime()+cd:GetInt()
    if not p:IsBot() then
        DR.ShaftDiceRuns=DR.ShaftDiceRuns or {}
        DR.ShaftDiceRuns[p:SteamID64()]=true
    end
    local msg=effects[math.random(#effects)](p)
    net.Start("ShaftDice") net.WriteEntity(p) net.WriteString(msg) net.Broadcast()
end
concommand.Add("shaft_rtd",roll)
hook.Add("PlayerSay","ShaftDice",function(p,text)
    local cmd=string.Trim(text):lower()
    if cmd=="!rtd" or cmd=="/rtd" or cmd=="!кости" or cmd=="!Кости" then roll(p) return "" end
end)
