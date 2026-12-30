local goods=include("shaft_local/gear_data.lua")
-- Append only. Existing item IDs are persisted in PData and in outfit filenames.
-- moomb/shop/cl_admin_psitem_reposition_frame.lua (eyes, zero rotation).
-- YandereRP darkrp-29340.zip, module/hats/hats.lua uses eyes + local pitch.
-- The last four models are different exports, so these are initial fits only.
local function eyeHat(name,path,x,z,scale,pitch)
    goods.hats[#goods.hats+1]={name,"models/"..path..".mdl",eyes={x=x,z=z,scale=scale,pitch=pitch or 0}}
end
local headgear="props_splatoon/gear/headgear/"
eyeHat("Головной убор воина",headgear.."unique/warrior_headdress/warrior_headdress",-1.5,-2.5,.4)
eyeHat("Наушники героя","tomato/splatoon/gear/headgear/hero_mode/hero_headphones",-3.27,-3.27,.43)
eyeHat("Искатель сокровищ",headgear.."outdoors/treasure_hunter/treasure_hunter",-2.3,-2.08,.4)
eyeHat("Тактические очки",headgear.."goggles/stealth_goggles/stealth_goggles",-2.08,-2.08,.4,-3.21)
eyeHat("Берет спецназа",headgear.."unique/special_forces_beret/special_forces_beret",-2.68,-2.08,.45,-1.07)
eyeHat("Скандинавская шапка",headgear.."beanies/squid_nordic/squid_nordic",-2.08,-3.27,.4)
-- Keep the existing six headgear IDs stable.
table.insert(goods.hats,{"Цилиндр Крим","models/prop/crim_plie_top_hat.mdl"})
table.insert(goods.hats,{"Шляпа Тамамо","models/pacagma/fate_extella/tamamo_no_mae_beach_flower/hat.mdl"})
table.insert(goods.hats,{"Шляпа Мораг","models/pacagma/xenoblade_chronicles_2/morag/hat.mdl"})
table.insert(goods.hats,{"Мотошлем","models/fallout 3/motorcycle_helmet.mdl","Head1",12})
table.insert(goods.hats,{"Польский берет","models/fallout 3/polish_beret.mdl","Head1",12})
ShaftGoodsCatalog=goods
ShaftDeathEffectsEnabled=false -- Temporary switch, keep saved equipment intact.
local function key(k) return "shaft_gear_"..k end
local wearSlots={"hats","face","masks","medals","casehat"}
local function equipped(p,k)
    return p:GetNWInt(k=="casehat" and "shaft_hat" or key(k),0)
end
local function item(k,id)
    if k=="casehat" then
        if ShaftMarket and ShaftMarket.items[id] then return {ShaftMarket.items[id][1],ShaftMarket.model(id)} end
    elseif goods[k] then return goods[k][id] end
end
local function fitKey(p,k,id)
    local path=p:GetModel()
    if p.ShaftFitModel~=path then
        p.ShaftFitModel=path
        p.ShaftFitCRC=util.CRC(path)
    end
    return "shaft_fit_"..p.ShaftFitCRC.."_"..k.."_"..id
end
-- Keep the model and item identity in the same update as the offsets.
-- The PData key and the saved array stay unchanged.
local function fitPayload(owner,target,k,id)
    if id~=equipped(owner,k) or target:GetModel()~=owner:GetModel() then return "" end
    local ref,data=owner:GetNWString("shaft_fit_v2_"..k,""):match("^([^|]+)|(.*)$")
    if ref and ref==fitKey(target,k,id) then return data end
    return nil
end
if SERVER then
    util.AddNetworkString("ShaftFit")
    local function sync(p)
        if not IsValid(p) or p:IsBot() then return end
        p.ShaftFitKeysV2=p.ShaftFitKeysV2 or {}
        for _,k in ipairs(wearSlots) do
            local id=equipped(p,k)
            local name=fitKey(p,k,id)
            if p.ShaftFitKeysV2[k]~=name then
                p.ShaftFitKeysV2[k]=name
                local data=id>0 and p:GetPData(name,"") or ""
                p:SetNWString("shaft_fit_v2_"..k,id>0 and name.."|"..data or "")
            end
        end
    end
    timer.Create("ShaftFitSync",.35,0,function()
        for _,p in ipairs(player.GetHumans()) do sync(p) end
    end)
    net.Receive("ShaftFit",function(len,p)
        if len>3800 or not p:IsFullyAuthenticated() or (p.ShaftFitNext or 0)>CurTime() then return end
        p.ShaftFitNext=CurTime()+.2
        if net.ReadUInt(32)~=tonumber(util.CRC(p:GetModel())) then return end
        for _,k in ipairs(wearSlots) do
            local id=net.ReadUInt(8)
            if id>0 then
                local values={}
                for i=1,7 do
                    local limit=i<4 and 4000 or 180
                    values[i]=math.Clamp(net.ReadInt(14),i==7 and 750 or -limit,i==7 and 1250 or limit)/((i<4 or i==7) and 1000 or 1)
                end
                values[8]=net.ReadUInt(8)
                local count=net.ReadUInt(7)
                if count>64 then return end
                values[9]={}
                for i=1,count do values[9][i]=net.ReadUInt(8) end
                if id==equipped(p,k) and item(k,id) then
                    p:SetPData(fitKey(p,k,id),util.TableToJSON(values))
                    p.ShaftFitKeysV2=nil
                end
            end
        end
        sync(p)
    end)
end
local guns=goods.firearms
local root="models/weapons/tfa_csgo/"
local slots={}
for i,g in ipairs(guns) do slots["weapon_"..g[5]]=g[5] end
slots.weapon_autoshotgun="xm1014"
local function selected(p,slot)
    return p:GetNWInt(key("gun_"..slot),0)
end
local function applyModel(p,w)
    if not IsValid(p) or not IsValid(w) then return end
    local slot=slots[w:GetClass()]
    if not slot then return end
    local g=guns[selected(p,slot)]
    if g and g[5]~=slot then g=nil end
    if not g and not w.ShaftBaseVM then return end
    if not w.ShaftBaseVM then
        w.ShaftBaseVM=w.ViewModel w.ShaftBaseWM=w.WorldModel
    end
    local vm=g and root.."c_"..g[4]..".mdl" or w.ShaftBaseVM
    local wm=g and root.."w_"..g[3]..".mdl" or w.ShaftBaseWM
    w.ViewModel=vm w.WorldModel=wm
    w.ShaftTranslate=g~=nil
    if SERVER then
        if w:GetModel()~=wm then w:SetModel(wm) end
        local ent=p:GetViewModel()
        if w==p:GetActiveWeapon() and IsValid(ent) and ent:GetModel()~=vm then
            ent:SetWeaponModel(vm,w)
        end
    end
end
if SERVER then
    hook.Add("PlayerSpawn","ShaftGunRestore",function(p)
        if p:IsBot() then return end
        for _,slot in pairs(slots) do
            local k=key("gun_"..slot)
            local id=tonumber(p:GetPData(k,"0"))
            p:SetNWInt(k,guns[id] and guns[id][5]==slot and id or 0)
        end
    end)
    concommand.Add("shaft_finish",function(p,_,args)
        local id=tonumber(args[1])
        local g=guns[id]
        if not IsValid(p) or not p:IsFullyAuthenticated() or not g or (p.ShaftGunNext or 0)>CurTime() then return end
        p.ShaftGunNext=CurTime()+0.18
        local k=key("gun_"..g[5])
        local n=selected(p,g[5])==id and 0 or id
        p:SetPData(k,n) p:SetNWInt(k,n)
        for _,w in ipairs(p:GetWeapons()) do
            if slots[w:GetClass()]==g[5] then applyModel(p,w) end
        end
    end)
    hook.Add("WeaponEquip","ShaftGunEquip",function(w,p)
        if slots[w:GetClass()] then timer.Simple(0,function() if IsValid(w) and w:GetOwner()==p then applyModel(p,w) end end) end
    end)
    hook.Add("PlayerSwitchWeapon","ShaftGunSwitch",function(p,old,w)
        if IsValid(w) and slots[w:GetClass()] then timer.Simple(0,function() applyModel(p,w) end) end
    end)
end
if SERVER then
    util.AddNetworkString("ShaftDeathFX")
    hook.Add("PlayerDeath","ShaftDeathFX",function(p)
        if not ShaftDeathEffectsEnabled then return end
        local id=equipped(p,"deathfx")
        if not goods.deathfx[id] then return end
        net.Start("ShaftDeathFX")
        net.WriteEntity(p)
        net.WriteVector(p:WorldSpaceCenter())
        net.WriteUInt(id,8)
        net.Broadcast()
    end)
    local function restore(p)
        if not IsValid(p) or p:IsBot() or not p:IsFullyAuthenticated() then return end
        if p:GetPData("shaft_gear_revision","0")=="0" then
            local old=tonumber(p:GetPData(key("fx"),"0")) or 0
            if old>=62 and old<=64 then
                if ShaftDeathEffectsEnabled then p:SetPData(key("deathfx"),old-61) end
                p:SetPData(key("fx"),0)
            end
            local hat=tonumber(p:GetPData(key("hats"),"0")) or 0
            if hat>=20 then
                local new=({[24]=20,[25]=21})[hat] or 0
                p:SetPData(key("hats"),new)
                if new>0 then
                    local saved=p:GetPData(fitKey(p,"hats",hat),"")
                    if saved~="" then p:SetPData(fitKey(p,"hats",new),saved) end
                end
            end
            p:SetPData("shaft_gear_revision","1")
        end
        for k,list in pairs(goods) do
            local id=tonumber(p:GetPData(key(k),"0"))
            if k=="deathfx" and not ShaftDeathEffectsEnabled and id~=0 then
                p:RemovePData(key(k))
                id=0
            end
            p:SetNWInt(key(k),list[id] and id or 0)
        end
    end
    hook.Add("PlayerSpawn","ShaftGear",restore)
    hook.Add("ShaftProfileReady","ShaftGearAuth",restore)
    concommand.Add("shaft_gear",function(p,_,args)
        local k,id=args[1],tonumber(args[2])
        if k=="deathfx" and not ShaftDeathEffectsEnabled then return end
        if k=="firearms" or not IsValid(p) or not p:IsFullyAuthenticated() or not goods[k] or (id~=0 and not goods[k][id]) or (p.ShaftGearNext or 0)>CurTime() then return end
        p.ShaftGearNext=CurTime()+0.15
        if k=="skin" and id>0 and not ShaftSelectBlade(p,goods.skin[id][3]) then return end
        p:SetPData(key(k),id)
        p:SetNWInt(key(k),id)
    end)
    return
end
hook.Add("InitPostEntity","ShaftParticles",function()
    local loaded={}
    for _,group in ipairs({goods.fx,ShaftDeathEffectsEnabled and goods.deathfx or nil}) do
      for _,v in ipairs(group) do
        if not loaded[v[3]] then game.AddParticles("particles/"..v[3]..".pcf") loaded[v[3]]=true end
        PrecacheParticleSystem(v[2])
      end
    end
end)
local materials={}
local function texture(path)
    local detail="shaft_detail/"..string.GetFileFromFilename(path)
    return file.Exists("materials/"..detail..".vtf","GAME") and detail or path
end
local function skin(id)
    local g=goods.skin[id]
    if not g then return end
    if g[4] then return g[2] end
    if not materials[id] then
        materials[id]=CreateMaterial("shaft_blade_detail_"..id,"VertexLitGeneric",{["$basetexture"]=texture(g[2]),["$model"]="1",["$phong"]="1",["$phongexponent"]="18",["$phongboost"]="0.4"})
    end
    return "!"..materials[id]:GetName()
end
ShaftSkinMaterial=skin
local woodId
for id,g in ipairs(goods.skin) do
    if g[3]==18 and g[1]=="Wood" then woodId=id break end
end
local gunMaterials={}
local function gunMat(id)
    if not gunMaterials[id] then
        gunMaterials[id]=CreateMaterial("shaft_gun_detail_"..id,"VertexLitGeneric",{["$basetexture"]=texture(guns[id][2]),["$model"]="1",["$phong"]="1",["$phongexponent"]="16",["$phongboost"]="0.28"})
    end
    return "!"..gunMaterials[id]:GetName()
end
local function gunPaint(p,w,ent)
    if not IsValid(w) then return end
    local slot=slots[w:GetClass()]
    if not slot then return end
    applyModel(p,w)
    local id=selected(p,slot)
    local g=guns[id]
    if not g or g[5]~=slot then return end
    local expected=ent==w and w.WorldModel or w.ViewModel
    if ent:GetModel()==expected then return gunMat(id) end
end
function ShaftGunPanel(f,parent,ownedOnly)
    local sc=vgui.Create("DScrollPanel",parent) sc:Dock(FILL)
    local grid=vgui.Create("DIconLayout",sc) grid:Dock(TOP) grid:SetSpaceX(2) grid:SetSpaceY(1)
    local width=math.floor(((f:GetWide()-12)*0.42-21)/4)
    local eye=Material("icon16/eye.png")
    for i,data in ipairs(guns) do
        if not ownedOnly or selected(LocalPlayer(),data[5])==i then
        local id,g=i,data
        local card=grid:Add("DButton")
        card:SetText("") card:SetSize(width,119)
        if ownedOnly then card:SetTooltip(g[1]) end
        card.Paint=function(s,w,h)
            surface.SetDrawColor(s:IsHovered() and Color(29,163,162) or color_white)
            surface.DrawRect(0,0,w,89)
            if ownedOnly then
                surface.SetDrawColor(28,28,28) surface.DrawRect(0,89,w,30)
                draw.SimpleText(g[1],"S_Regular_15",5,104,Color(221,221,221),0,1)
            else
                ShaftShopCaption(s,w,h,g[1],g.price)
            end
        end
        local view=vgui.Create("DModelPanel",card)
        view:SetSize(width,89) view:SetMouseInputEnabled(false)
        view:SetModel(root.."w_"..g[3]..".mdl")
        local e=view:GetEntity()
        if IsValid(e) then
            e:SetSubMaterial(0,gunMat(id))
            local lo,hi=e:GetRenderBounds()
            local mid=(lo+hi)/2
            local size=hi-lo
            local horizontal=math.abs(size.x)>math.abs(size.y)
            local d=math.max(math.abs(size.x),math.abs(size.y),size.z*width/89)*1.48
            view:SetFOV(40) view:SetLookAt(mid)
            view:SetCamPos(mid+(horizontal and Vector(0,-d,0) or Vector(d,0,0)))
            view.LayoutEntity=function() end
        end
        card.PaintOver=function(_,w)
            if selected(LocalPlayer(),g[5])==id then
                surface.SetDrawColor(255,255,255) surface.SetMaterial(eye) surface.DrawTexturedRect(w-20,6,16,16)
            end
        end
        card.DoClick=function() RunConsoleCommand("shaft_finish",tostring(id)) end
        end
    end
end
local function paintBlade(ent,p,w)
    if not IsValid(ent) then return end
    local id=p:GetNWInt(key("skin"),0)
    local v=goods.skin[id]
    local mat
    if IsValid(w) and w.ShaftBlade then
        if w:GetClass()=="weapon_shaft_pickaxe" and (not v or v[3]~=18) and woodId then
            id=woodId v=goods.skin[id]
        end
        local b=v and ShaftBlades[v[3]]
        if b and w:GetClass()==b.class and ent:GetModel()==(ent==w and b.wm or b.vm) then mat=skin(id) end
    else
        mat=gunPaint(p,w,ent)
    end
    if mat then
        if ent:GetSubMaterial(0)~=mat then ent:SetSubMaterial(0,mat) end
        ent.ShaftSkin=mat
    elseif ent.ShaftSkin then
        if ent:GetSubMaterial(0)==ent.ShaftSkin then ent:SetSubMaterial(0,nil) end
        ent.ShaftSkin=nil
    end
end
-- The first-person entity is shared by every weapon. Scope overrides to this draw.
local function restoreVM(vm)
    if not IsValid(vm) or not vm.ShaftSkin then return end
    if vm:GetSubMaterial(0)==vm.ShaftSkin then vm:SetSubMaterial(0,vm.ShaftPrior or nil) end
    vm.ShaftSkin=nil vm.ShaftPrior=nil
end
hook.Add("PreDrawViewModel","ShaftBladeFinish",function(vm,p,w)
    restoreVM(vm)
    local old=vm:GetSubMaterial(0)
    paintBlade(vm,p,w)
    if vm.ShaftSkin and old~="" then vm.ShaftPrior=old end
end)
hook.Add("PostDrawViewModel","ShaftClearFinish",restoreVM)
hook.Add("PlayerSwitchWeapon","ShaftSwitchFinish",function(p)
    if p==LocalPlayer() then restoreVM(p:GetViewModel()) end
end)
local models,particles={},{}
local generation=0
local function clear(p)
    -- Detach ownership first. Removing a client model also fires EntityRemoved.
    local group,fx=models[p],particles[p]
    models[p],particles[p]=nil,nil
    if fx and IsValid(fx.obj) then fx.obj:StopEmission(false,true) end
    if group then
        for _,e in pairs(group) do if IsValid(e) then e:Remove() end end
    end
end
hook.Add("EntityRemoved","ShaftGearClean",clear)
local function clearAllGear()
    generation=generation+1
    for p in pairs(models) do clear(p) end
    for p in pairs(particles) do clear(p) end
end
hook.Add("ShutDown","ShaftGearShutdown",clearAllGear)
hook.Add("PreCleanupMap","ShaftGearCleanup",clearAllGear)
hook.Run("ShaftUnloadGear")
hook.Add("ShaftUnloadGear","ShaftGearReload",clearAllGear)
timer.Create("ShaftGearEffects",0.25,0,function()
    for _,p in ipairs(player.GetAll()) do
        if p:IsDormant() or not p:Alive() then
            if models[p] or particles[p] then clear(p) end
        else
        local w=p:GetActiveWeapon()
        if IsValid(w) and (w.ShaftBlade or slots[w:GetClass()]) then
            paintBlade(w,p,w)
        end
        local id=p:GetNWInt(key("fx"),0)
        if ShaftFirstPersonTarget(p) then id=0 end
        if id>0 and p~=LocalPlayer() and EyePos():DistToSqr(p:GetPos())>2500*2500 then id=0 end
        local fx=particles[p]
        if fx and (fx.id~=id or not IsValid(fx.obj) or fx.obj:IsFinished()) then
            particles[p]=nil
            if IsValid(fx.obj) then fx.obj:StopEmission(false,true) end
        end
        if id>0 and not particles[p] and goods.fx[id] then
            local obj=CreateParticleSystem(p,goods.fx[id][2],PATTACH_ABSORIGIN_FOLLOW,0,Vector(0,0,id>7 and id<=15 and 30 or 78))
            particles[p]={id=id,obj=obj}
        end
        end
    end
end)
-- PlayerDeath also fires when the mode suppresses the client ragdoll.
net.Receive("ShaftDeathFX",function()
    if not ShaftDeathEffectsEnabled then return end
    local p,at=net.ReadEntity(),net.ReadVector()
    local def=goods.deathfx[net.ReadUInt(8)]
    if not def then return end
    local epoch=generation
    timer.Simple(.1,function()
        if generation~=epoch or not IsValid(p) or p:Alive() then return end
        local rag=p:GetRagdollEntity()
        if not IsValid(rag) then
            ParticleEffect(def[2],at,angle_zero)
            return
        end
        -- A round reset can delete the ragdoll while its effect is still running.
        ParticleEffect(def[2],rag:WorldSpaceCenter(),angle_zero)
        if def[3]~="dissolve_w" then return end
        local color=rag:GetColor()
        rag:SetRenderMode(RENDERMODE_TRANSALPHA)
        local start=CurTime()
        local function fade()
            if generation~=epoch or not IsValid(rag) then return end
            local alpha=math.Clamp(1-(CurTime()-start)/1.2,0,1)
            rag:SetColor(Color(color.r,color.g,color.b,color.a*alpha))
            if alpha>0 then timer.Simple(.03,fade) end
        end
        fade()
    end)
end)
local fit={hats={12,7,0},face={7,2,-5},masks={10,2,-4},medals={4,1,-6},casehat={12,7,0}}
local function checkedFit(a)
    if not istable(a) then a={} end
    local function number(v,low,high,default)
        local n=tonumber(v)
        if not n or n~=n then return default end
        return math.Clamp(n,low,high)
    end
    local t={}
    for i=1,6 do
        local limit=i<=3 and 4 or 180
        t[i]=number(a[i],-limit,limit,0)
    end
    t[7]=number(a[7],.75,1.25,1)
    t[8]=math.floor(number(a[8],0,255,0))
    t[9]={}
    if istable(a[9]) then
        for i=1,math.min(#a[9],64) do t[9][i]=math.floor(number(a[9][i],0,255,0)) end
    end
    return t
end
local function saved(raw)
    return checkedFit(raw~="" and util.JSONToTable(raw))
end
-- The light pack lacks the two base textures. Resolve restored files even if the
-- client already cached a missing material on the previous map.
local restored={["models/highhat/highhat.mdl"]="highhat",["models/bunnyears/bunnyears.mdl"]="bunnyears"}
function ShaftHatMaterial(path)
    local name=restored[path]
    if not name or not file.Exists("materials/"..name..".vtf","GAME") then return end
    return "!"..CreateMaterial("shaft_hat_"..name,"VertexLitGeneric",{["$basetexture"]=name,["$model"]="1"}):GetName()
end
local function drawGear(p,owner,view)
    local group=models[p] or {}
    models[p]=group
    local hover=view and view.try
    for k,t in pairs(fit) do
        local id=hover and hover.slot==k and hover.index or equipped(owner,k)
        local v=item(k,id)
        local m=group[k]
        if IsValid(m) and (not v or m.gear~=v[2]) then m:Remove() m=nil group[k]=nil end
        if v then
            local path=p:GetModel()
            local bone,anchor
            if IsValid(m) and m.anchorModel==path and m.anchorItem==v then
                bone,anchor=m.anchorBone,m.eyeAnchor
            else
                if k=="medals" then
                    -- moomb/shop/cl_core.lua: chest uses Spine4, including items with a bone set.
                    bone=p:LookupBone("ValveBiped.Bip01_Spine4") or p:LookupBone("ValveBiped.Bip01_Spine2")
                elseif v[3] then
                    bone=p:LookupBone("ValveBiped.Bip01_"..v[3])
                    if not bone and v[3]=="Neck1" then bone=p:LookupBone("ValveBiped.Bip01_Head1") end
                else
                    bone=p:LookupBone("ValveBiped.Bip01_Head1")
                end
                anchor=v.eyes and p:LookupAttachment("eyes")
            end
            local eyes=anchor and anchor>0 and p:GetAttachment(anchor)
            local matrix=not eyes and bone and p:GetBoneMatrix(bone)
            if eyes or matrix then
                if not IsValid(m) then
                    m=ClientsideModel(v[2],RENDERGROUP_OPAQUE)
                    if not IsValid(m) then return end
                    m:SetNoDraw(true) m.gear=v[2] group[k]=m
                    local mat=ShaftHatMaterial(v[2])
                    if mat then m:SetSubMaterial(0,mat) end
                    local a,b=m:GetModelBounds()
                    local size=b-a
                    m.factor=math.Clamp((v[4] or t[1])/math.max(size.x,size.y,size.z,1),0.02,8)
                    m.center=(a+b)*.5
                end
                m.anchorModel,m.anchorItem,m.anchorBone,m.eyeAnchor=path,v,bone,anchor
                local raw=fitPayload(owner,p,k,id) or ""
                if m.raw~=raw then m.raw=raw m.values=saved(raw) end
                local a=view and view.adjust and view.adjust[k] or m.values
                local scale=(eyes and v.eyes.scale or m.factor)*a[7]
                if m.scale~=scale then m:SetModelScale(scale,0) m.scale=scale end
                local pos,ang
                if eyes then
                    pos,ang=LocalToWorld(Vector(v.eyes.x,0,v.eyes.z),angle_zero,eyes.Pos,eyes.Ang)
                    ang:RotateAroundAxis(ang:Right(),v.eyes.pitch)
                else
                    pos,ang=LocalToWorld(Vector(v[1]=="Усы" and -1 or t[2],t[3],k=="medals" and 3 or 0),Angle(0,-90,-90),matrix:GetTranslation(),matrix:GetAngles())
                end
                pos=pos+ang:Forward()*a[1]+ang:Right()*a[2]+ang:Up()*a[3]
                ang:RotateAroundAxis(ang:Up(),a[4])
                ang:RotateAroundAxis(ang:Right(),a[5])
                ang:RotateAroundAxis(ang:Forward(),a[6])
                if m.appliedFit~=a or a~=m.values then
                    m.appliedFit=a
                    if m:GetSkin()~=(a[8] or 0) then m:SetSkin(math.Clamp(a[8] or 0,0,math.max(m:SkinCount()-1,0))) end
                    for i=0,m:GetNumBodyGroups()-1 do
                        local n=a[9] and a[9][i+1] or 0
                        if m:GetBodygroup(i)~=n then m:SetBodygroup(i,math.Clamp(n,0,math.max(m:GetBodygroupCount(i)-1,0))) end
                    end
                end
                local off=eyes and Vector(0,0,0) or m.center*scale
                off:Rotate(ang)
                m:SetPos(pos-off) m:SetAngles(ang) m:SetupBones() m:DrawModel()
            end
        end
    end
end
hook.Add("PostPlayerDraw","ShaftGearDraw",function(p) if p:Alive() and not ShaftFirstPersonTarget(p) then drawGear(p,p) end end)
local function releaseFX(view)
    if IsValid(view.effect) then view.effect:StopEmissionAndDestroyImmediately() end
    view.effect=nil view.effectID=nil
end
function ShaftGearPreview(panel)
    local remove=panel.OnRemove
    panel.OnRemove=function(self)
        releaseFX(self)
        if IsValid(self.editor) then self.editor:Remove() end
        if remove then remove(self) end
    end
    panel.PostDrawModel=function(view,e)
        local owner=LocalPlayer()
        drawGear(e,owner,view)
        local id=view.try and view.try.fx or equipped(owner,"fx")
        local def=view.try and view.try.deathfx and goods.deathfx[id] or goods.fx[id]
        if def~=view.effectID then releaseFX(view) end
        if not def then return end
        local torso=view.try and view.try.deathfx or (id>7 and id<=15)
        local bone=e:LookupBone(torso and "ValveBiped.Bip01_Spine2" or "ValveBiped.Bip01_Head1")
        local matrix=bone and e:GetBoneMatrix(bone)
        local pos=matrix and matrix:GetTranslation() or Vector(0,0,60)
        pos=pos+Vector(0,0,torso and 0 or 9)
        if not IsValid(view.effect) then
            local fx=CreateParticleSystemNoEntity(def[2],pos)
            if not IsValid(fx) then return end
            fx:SetShouldDraw(false) fx:SetShouldSimulate(true)
            view.effect=fx view.effectID=def
        end
        if id>7 and id<=15 then pos=pos+Vector(0,math.sin(CurTime()*3)*10,math.cos(CurTime()*6)*5) end
        view.effect:SetControlPoint(0,pos)
        if view.effect:IsFinished() then view.effect:Restart() end
        view.effect:Render()
    end
end
local function copyAppearance(from,to)
    to:SetSkin(from:GetSkin())
    for i=0,to:GetNumBodyGroups()-1 do to:SetBodygroup(i,from:GetBodygroup(i)) end
end
function ShaftSetWindow(view,ent,chosen,wear)
    if IsValid(view.editor) then view.editor:MakePopup() return end
    local owner=LocalPlayer()
    local model=ent:GetModel()
    local w=vgui.Create(".CCFrame")
    view.editor=w
    w:SetSize(math.min(800,ScrW()),math.min(600,ScrH()))
    w:SetTitle("Бодигруппы и сеты") w:Center() w:MakePopup()
    local function row(parent,class,h,dock)
        local r=vgui.Create(class,parent)
        r:Dock(dock or TOP) r:SetTall(h) r:DockMargin(3,2,3,2)
        return r
    end
    local function btn(parent,title,click,dock)
        local b=row(parent,"DButton",30,dock)
        b:SetText(title) b:SetFont("S_Regular_17") b:SetTextColor(color_white)
        b.Paint=function(self,x,y)
            surface.SetDrawColor(self:IsHovered() and Color(94,130,158) or Color(50,50,50,230))
            surface.DrawRect(0,0,x,y)
        end
        b.DoClick=click
        return b
    end
    local function label(parent,text)
        local l=row(parent,"DLabel",22)
        l:SetText(text) l:SetTextColor(color_white) l:SetFont("S_Regular_17")
    end
    local left=vgui.Create("Panel",w) left:Dock(LEFT) left:SetWide(w:GetWide()*.285)
    local mid=vgui.Create("DScrollPanel",w) mid:Dock(LEFT) mid:SetWide(w:GetWide()*.27)
    local preview=vgui.Create("DModelPanel",left)
    preview:SetModel(model)
    local e=preview.Entity
    if not IsValid(e) then w:Remove() return end
    copyAppearance(ent,e)
    ShaftGearPreview(preview)
    preview.adjust={}
    local yaw,z,distance=-24,39,74
    preview:SetFOV(36)
    preview.OnMousePressed=function(self) self.drag={gui.MousePos()} self:MouseCapture(true) end
    preview.OnMouseReleased=function(self) self.drag=nil self:MouseCapture(false) end
    preview.OnMouseWheeled=function(self,d) distance=math.Clamp(distance-d*6,20,140) return true end
    preview.LayoutEntity=function(self,obj)
        if self.drag then
            local x,y=gui.MousePos()
            yaw=yaw+(x-self.drag[1])*.6 z=math.Clamp(z+(y-self.drag[2])*.1,0,90)
            self.drag={x,y}
        end
        self:SetCamPos(Vector(distance,0,z)) self:SetLookAt(Vector(0,0,z))
        self:RunAnimation() obj:SetAngles(Angle(0,yaw,0))
    end
    local function pose(name)
        local seq=e:LookupSequence(name)
        if seq<0 then seq=ShaftIdleSequence(e) end
        if seq and seq>=0 then e:ResetSequence(seq) e:SetCycle(0) end
    end
    for _,v in ipairs({{"Присед","cidle_all"},{"Ходьба","walk_all"},{"Стойка","idle_all_01"}}) do
        btn(left,v[1],function() pose(v[2]) end,BOTTOM)
    end
    pose("idle_all_01") preview:Dock(FILL)
    local ids,initial={},{}
    local originalModel=owner:GetModel()
    local function unchanged()
        if not IsValid(ent) or not IsValid(e) or not IsValid(owner) or owner:GetModel()~=originalModel or ent:GetModel()~=model then return false end
        for _,k in ipairs(wearSlots) do
            if equipped(owner,k)~=initial[k] then return false end
            if ids[k] and (not preview.loaded[k] or fitPayload(owner,e,k,ids[k])~=preview.loaded[k]) then return false end
        end
        return true
    end
    btn(w,"Применить",function()
        if not unchanged() then
            Derma_Message("Экипировка изменилась. Откройте редактор заново.","Бодигруппы","ОК") return
        end
        if next(ids) then
            net.Start("ShaftFit")
            net.WriteUInt(tonumber(util.CRC(model)),32)
            for _,k in ipairs(wearSlots) do
                net.WriteUInt(ids[k] or 0,8)
                if ids[k] then
                    local a=preview.adjust[k]
                    for i=1,7 do net.WriteInt(math.Round(a[i]*((i<4 or i==7) and 1000 or 1)),14) end
                    net.WriteUInt(a[8] or 0,8)
                    local groups=a[9] or {}
                    net.WriteUInt(math.min(#groups,64),7)
                    for i=1,math.min(#groups,64) do net.WriteUInt(groups[i],8) end
                end
            end
            net.SendToServer()
        end
        copyAppearance(e,ent)
        if chosen then wear(chosen,e) end
        w:Close()
    end,BOTTOM)
    local controls=vgui.Create("DScrollPanel",w) controls:Dock(FILL)
    local function show(k)
        controls:Clear()
        local a=preview.adjust[k]
        local obj=k=="model" and e or (models[e] or {})[k]
        label(controls,a and item(k,ids[k])[1] or "Модель")
        local function options(title,count,current,change)
            label(controls,title)
            local c=row(controls,"DComboBox",26)
            c:SetSortItems(false)
            for i=0,count-1 do c:AddChoice(tostring(i),i,i==current) end
            c.OnSelect=function(_,_,_,value) change(value) end
        end
        local count=0
        if IsValid(obj) then
            if obj:SkinCount()>1 then
                options("Скин",obj:SkinCount(),a and (a[8] or 0) or e:GetSkin(),function(n)
                    if a then a[8]=n else e:SetSkin(n) end
                end)
                count=count+1
            end
            for _,g in ipairs(obj:GetBodyGroups() or {}) do
                local index=g.id
                if g.num>1 and index<64 then
                    options(g.name,g.num,a and ((a[9] or {})[index+1] or 0) or e:GetBodygroup(index),function(n)
                        if a then
                            a[9]=a[9] or {}
                            for i=#a[9]+1,index do a[9][i]=0 end
                            a[9][index+1]=n
                        else e:SetBodygroup(index,n) end
                    end)
                    count=count+1
                end
            end
        elseif a then label(controls,"Не удалось прикрепить аксессуар") end
        if not a then
            if count==0 then label(controls,"У модели нет вариантов") end
            return
        end
        for i,name in ipairs({"Сдвиг X","Сдвиг Y","Сдвиг Z","Поворот X","Поворот Y","Поворот Z","Масштаб"}) do
            local r=row(controls,"Panel",36)
            local s=vgui.Create("DNumSlider",r)
            btn(r,"Сброс",function() s:SetValue(i==7 and 1 or 0) end,RIGHT):SetWide(58)
            s:Dock(FILL) s:SetText(name) s:SetDark(false)
            local limit=i<4 and 4 or 180
            s:SetMinMax(i==7 and .75 or -limit,i==7 and 1.25 or limit)
            s:SetDecimals((i<4 or i==7) and 3 or 0) s:SetValue(a[i])
            s.OnValueChanged=function(_,v) a[i]=math.Round(v,(i<4 or i==7) and 3 or 0) end
        end
    end
    label(mid,"Экипировка")
    btn(mid,"Модель",function() show("model") end)
    local signature=model
    preview.loaded={}
    for _,k in ipairs(wearSlots) do
        local id=equipped(owner,k)
        initial[k]=id
        local v=item(k,id)
        if model==owner:GetModel() and id>0 and v then
            local raw=fitPayload(owner,e,k,id)
            ids[k]=id preview.loaded[k]=raw
            preview.adjust[k]=saved(raw or "")
            signature=signature.."_"..k..id
            btn(mid,v[1],function() show(k) end)
        end
    end
    if model~=owner:GetModel() then label(mid,"Сначала наденьте модель") end
    label(mid,"Сеты этой экипировки")
    local path="shaft_sets_"..util.CRC(signature)..".json"
    local sets=util.JSONToTable(file.Read(path,"DATA") or "{}",false,true) or {}
    if not istable(sets) then sets={} end
    local list=row(mid,"DComboBox",28)
    local selected
    local function refresh()
        list:Clear() list:SetValue(selected or "Выбрать сет")
        for name in pairs(sets) do list:AddChoice(name) end
        file.Write(path,util.TableToJSON(sets))
    end
    for name in pairs(sets) do list:AddChoice(name) end
    list:SetValue("Выбрать сет")
    list.OnSelect=function(_,_,name)
        local set=sets[name]
        if not istable(set) or not IsValid(e) then return end
        selected=name
        e:SetSkin(math.Clamp(math.floor(tonumber(set.skin) or 0),0,math.max(0,e:SkinCount()-1)))
        local groups=istable(set.groups) and set.groups or {}
        for i=0,e:GetNumBodyGroups()-1 do
            e:SetBodygroup(i,math.Clamp(math.floor(tonumber(groups[i+1]) or 0),0,math.max(0,e:GetBodygroupCount(i)-1)))
        end
        for k in pairs(ids) do preview.adjust[k]=checkedFit(istable(set.fit) and set.fit[k]) end
        show("model")
    end
    btn(mid,"Сохранить сет",function()
        Derma_StringRequest("Сохранить сет","Название",selected or "",function(name)
            name=string.Trim(name)
            if name=="" or not IsValid(w) then return end
            if not sets[name] and table.Count(sets)>=10 then
                ShaftNotes:AddNote("Достигнут лимит по созданию сетов",NOTIFY_ERROR,4)
                return
            end
            local groups={}
            for i=0,e:GetNumBodyGroups()-1 do groups[i+1]=e:GetBodygroup(i) end
            selected=name
            sets[name]={skin=e:GetSkin(),groups=groups,fit=table.Copy(preview.adjust)}
            refresh()
        end)
    end)
    btn(mid,"Удалить сет",function()
        if not selected then return end
        Derma_Query("Удалить сет «"..selected.."»?","Сеты","Да",function()
            if IsValid(w) then sets[selected]=nil selected=nil refresh() end
        end,"Отмена")
    end)
    show("model")
end
local tint=Color(94,130,158)
-- The mounted TFA blades lie in the YZ plane, except the paired daggers.
function ShaftBladeCard(view,e,path)
    for _,b in ipairs(ShaftBlades) do
        if b.prop==path then
            local lo,hi=e:GetModelBounds()
            local size=hi-lo
            local mid=(lo+hi)*.5
            local dir=size.x<size.y and Vector(1,.12,.15) or Vector(.12,1,.15)
            if size.z<math.min(size.x,size.y) then dir=Vector(.15,.12,1) end
            view:SetLookAt(mid) view:SetCamPos(mid+dir*math.max(12,size:Length()*1.55))
            view:SetFOV(40) view:SetAmbientLight(Color(215,215,215))
            view.LayoutEntity=function(_,ent) ent:SetAngles(angle_zero) end
            return
        end
    end
    if path=="models/wep/w_pickaxe.mdl" then
        if woodId and (e:GetSubMaterial(0) or "")=="" then e:SetSubMaterial(0,skin(woodId)) end
        local lo,hi=e:GetModelBounds()
        local center=(lo+hi)*.5
        local radius=math.max(10,(hi-lo):Length()*.5)
        view:SetLookAt(center)
        view:SetCamPos(center+Vector(1,-.38,.26):GetNormalized()*radius*3.25)
        view:SetFOV(42)
        view:SetAmbientLight(Color(220,220,220))
        view.LayoutEntity=function(_,ent) ent:SetAngles(angle_zero) end
        return
    end
    local paired=path:find("knife_push",1,true)
    local a,b=e:GetRenderBounds()
    local mid=(a+b)*.5
    local angle=paired and Angle(0,0,0) or Angle(0,0,-34)
    mid:Rotate(angle)
    -- World models include a hand offset outside the visible blade.
    local curved=path:find("karambit",1,true) or path:find("widowmaker",1,true)
    if not paired then mid.z=mid.z-(b-a):Length()*(curved and .14 or .078) end
    view:SetLookAt(mid)
    view:SetCamPos(mid+(paired and Vector(0,1,0) or Vector(1,0,0))*math.max(8,(b-a):Length()*1.21))
    view:SetFOV(40)
    view:SetAmbientLight(Color(185,185,185))
    view.LayoutEntity=function(_,model) model:SetAngles(angle) end
end
local eyeIcon=Material("icon16/eye.png")
