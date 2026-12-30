if CLIENT then
    function ShaftFirstPersonTarget(p)
        local viewer=LocalPlayer()
        return IsValid(viewer) and (viewer==p and not viewer:ShouldDrawLocalPlayer()
            or viewer:GetObserverMode()==OBS_MODE_IN_EYE and viewer:GetObserverTarget()==p)
    end
end
-- Only models already mounted in the local content pack are referenced here.
local root="models/weapons/tfa_csgo/"
ShaftBlades={
    {"Тактический нож","ct_knife","default_ct"},
    {"Нож-бабочка","knife_butterfly","butterfly"},
    {"Керамбит","knife_karam","karambit"},
    {"Flip","knife_flip","flip"},
    {"Штык-нож","knife_bayonet","bayonet"},
    {"М9","knife_m9_bay","m9"},
    {"Охотничий нож","knife_tactical","tactical"},
    {"Боуи","knife_survival_bowie","bowie"},
    {"Фальшион","knife_falchion_advanced","falchion"},
    {"Стилет","knife_stiletto","stiletto"},
    {"Складной нож","knife_gypsy_jackknife","gypsy_jackknife"},
    {"Тычковые ножи","knife_push","push"},
    {"Коготь","knife_widowmaker","widowmaker"},
    {"Медвежий нож","knife_ursus","ursus"},
    {"Крюк","knife_gut","gut"},
    {"Полевой нож","t_knife","default_t"},
    {"Эбонитовый клинок","ebony","ebony"},
    {"Кирка","pickaxe","pickaxe","wep/pickaxe","wep/w_pickaxe"},
    {"Серп","sickle","sickle","mar/sickle","mar/w_sickle"},
    {"Тройной кинжал","tri","tri","marquis/wep/tri","marquis/wep/w_tri"},
    {"Sci-Fi","scifi","scifi","marquis/wep/scifi","marquis/wep/w_scifi"},
    {"Vorpal Blade","vorpal","vorpal","weapons/v_csgo_vorpalblade","weapons/w_csgo_vorpalblade"},
    {"Vorpal Blade DLC","vorpaldlc","vorpaldlc","weapons/v_csgo_vorpalbladedlc","weapons/w_csgo_vorpalbladedlc"},
    {"Beastlord","ct_knife","beastlord",prop="models/kuma96/2b/beastlord/beastlord.mdl"},
    {"Bejeweled Blade","ct_knife","bejeweledblade",prop="models/deika/bejeweledblade.mdl"},
    {"Оружие стража","ct_knife","cardguardweapon",prop="models/cardguardweapon.mdl"},
    {"Коса палача","ct_knife","exeuctionerscythe",prop="models/exeuctionerscythe.mdl"},
    {"Hobby Horse A","ct_knife","hobbyhorsea",prop="models/hobbyhorsea.mdl"},
    {"Hobby Horse B","ct_knife","hobbyhorseb",prop="models/hobbyhorseb.mdl"},
    {"Hobby Horse C","ct_knife","hobbyhorsec",prop="models/hobbyhorsec.mdl"},
    {"Hobby Horse D","ct_knife","hobbyhorsed",prop="models/hobbyhorsed.mdl"},
    {"Hobby Horse DLC","ct_knife","hobbyhorsedlc",prop="models/hobbyhorsedlc.mdl"},
    {"Hobby Horse Hysteria","ct_knife","hobbyhorsehys",prop="models/hobbyhorsehys.mdl"},
    {"Infinity Blade","ct_knife","infinity_bladeog",prop="models/gonzo/ibswords/infinity_bladeog/infinity_bladeog.mdl"},
    {"Infinity Daggers","ct_knife","infinity_daggers",prop="models/gonzo/ibswords/infinity_daggers/infinity_daggers.mdl"},
    {"Infinity Edge","ct_knife","infinity_edge",prop="models/gonzo/ibswords/infinity_edge/infinity_edge.mdl"},
    {"Infinity Swords","ct_knife","infinity_swords",prop="models/gonzo/ibswords/infinity_swords/infinity_swords.mdl"},
    {"Ronok the Axe","ct_knife","ronoktheaxe",prop="models/weapon/ronoktheaxe.mdl"},
    {"Меч Сиррис","ct_knife","sirris_sword",prop="models/weapons/sirris_sword.mdl"},
    {"Solus Greatsword","ct_knife","solusgreatsword",prop="models/weapon/solusgreatsword.mdl"},
    {"Меч Кристин","ct_knife","sword",prop="models/player/dewobedil/christine/props/sword.mdl"},
    {"Virtuous Contract","ct_knife","virtuouscontract",prop="models/kuma96/2b/virtuouscontract/virtuouscontract.mdl"},
    {"V Sword","ct_knife","vsword",prop="models/epangelmatikes/vsword/vsword.mdl"},
    {"Wasp Sword","ct_knife","waspsword",prop="models/waspsword.mdl"},
    {"Custom | Xenoblade Pyra Sword","ct_knife","pyrasword",prop="models/pacagma/xenoblade_chronicles_2/pyra/sword.mdl"},
    {"Dark Master Sword","ct_knife","darkmastersword",prop="models/darkmastersword/darkmastersword3.mdl"},

}
-- View and world transforms from Shaft Murder VElements / WElements.
-- Entries with grip use a local handle position measured on the mesh.
local grips={
    beastlord={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={15,0,-6,0,0,0,1,1,1},world={2.596,6.5,-10,-90,180,90,0.9,0.9,0.9}},
    bejeweledblade={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={4,0.5,0,0,180,0,1,1,1},world={3.5,1.5,0,90,90,0,1,1,1}},
    cardguardweapon={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={11,0,0,0,90,90,1,1,1},world={-3,0,-25,180,180,0,1,1,1}},
    exeuctionerscythe={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={0,0,0,-90,0,0,1,1,1},world={3,1,0,180,-90,0,1,1,1}},
    hobbyhorsea={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={0,0,0,0,90,90,1,1,1},world={3,1,-10,180,180,0,1,1,1}},
    hobbyhorseb={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={0,0,0,0,90,90,1,1,1},world={3,1,-10,180,180,0,1,1,1}},
    hobbyhorsec={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={-1,0,-0.2,0,90,90,1,1,1},world={3,1,-5,180,180,0,1,1,1}},
    hobbyhorsed={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={-1,0,-0.2,0,90,90,1,1,1},world={3,1,-5,180,180,0,1,1,1}},
    hobbyhorsedlc={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={0,0,0,0,90,90,1,1,1},world={3,1,-5,180,180,0,1,1,1}},
    hobbyhorsehys={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=77,view={-1,0,-0.2,0,90,90,1,1,1},world={3,1,-5,180,180,0,1,1,1}},
    infinity_daggers={bone="v_weapon.knife",vm="models/weapons/v_csgo_vorpalblade.mdl",fov=68,view={0.5,-3.5,0,0,-90,90,1,1,1},world={3,1.5,-4,90,-90,0,1,1,1}},
    sirris_sword={bone="v_weapon.knife",vm="models/weapons/tfa_csgo/c_knife_survival_bowie_anim.mdl",fov=68,view={-2.2,-8.5,0.5,0,-90,90,0.75,1,1},world={2,3,-12,90,90,0,1,1,1}},
    sword={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={35,0,0,90,0,0,1,1,1.5},world={2.76,1.1,-32,0,-90,0,1,1,1.5}},
    virtuouscontract={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={8,0,-6,0,0,0,1,1,1},world={2.596,6.5,-4,-90,180,90,0.9,0.9,0.9}},
    vsword={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={12,0.5,0,90,90,0,0.5,0.5,0.5},world={3.5,1.5,-9,180,90,-90,0.6,0.6,0.6}},
    infinity_bladeog={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,0,0,1,1,1},world={3,1,0,-90,90,0,1,1,1},grip={-23,-0.85,0.56}},
    infinity_edge={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,0,0,1,1,1},world={3,1,0,-90,90,0,1,1,1},grip={-10,-0.35,0.65}},
    infinity_swords={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,180,0,1,1,1},world={3,1,0,90,90,0,1,1,1},grip={6,0,0.45}},
    ronoktheaxe={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,90,0,1,1,1},world={3,1,0,0,90,90,1,1,1},grip={-0.6,4,0}},
    solusgreatsword={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,90,0,0.72,0.72,0.72},world={3,1,0,0,90,90,0.72,0.72,0.72},grip={0.55,27,0.3}},
    pyrasword={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,180,0,1,1,1},world={3,1,0,90,90,0,1,1,1},grip={3,0,0}},
    darkmastersword={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={24,0.5,0,0,180,0,1.5,1.5,1.5},world={3.5,1.5,-20,90,90,0,1.5,1.5,1.5}},
    waspsword={bone="EbonyBlade",vm="models/weapons/c_ebonyblade.mdl",fov=75,view={0,0,0,0,90,90,1,1,1},world={3,1,0,180,180,0,1,1,1},grip={0,0,0.3}},
}
-- Inherit the standard CS knife icon from weapon_knife.
for i,b in ipairs(ShaftBlades) do
    b.class="weapon_shaft_"..b[3]
    b.vm=root.."c_"..b[2].."_anim.mdl"
    b.wm=root.."w_knife_"..b[3]..".mdl"
    local profile=grips[b[3]]
    if b.prop then
        b.vm=profile.vm
        b.wm=b.prop
    elseif b[4] then
        b.vm="models/"..b[4]..".mdl"
        b.wm="models/"..b[5]..".mdl"
    elseif b[3]=="ebony" then
        b.vm="models/weapons/c_ebonyblade.mdl"
        b.wm="models/weapons/w_ebonyblade.mdl"
    end
    local w={Base="weapon_knife",PrintName=b[1],ViewModel=b.vm,WorldModel=b.wm,
        UseHands=true,Spawnable=false,ViewModelFOV=profile and profile.fov or 68,HoldType="knife",ShaftBlade=true}
    w.ShaftTranslate=not b[4] and b[3]~="ebony" and (not profile or profile.vm:find("tfa_csgo",1,true)~=nil)
    w.ShaftSlash=w.ShaftTranslate or b[3]=="vorpaldlc" or b[3]=="infinity_daggers"
    if b.prop and CLIENT then
        local path=b.prop
        local function drawProp(self,owner,first)
            local bone=owner:LookupBone(first and profile.bone or "ValveBiped.Bip01_R_Hand")
            local matrix=bone and owner:GetBoneMatrix(bone)
            if not matrix then return false end
            local model=self.ShaftProp
            if not IsValid(model) then
                model=ClientsideModel(path,RENDERGROUP_OPAQUE)
                if not IsValid(model) then return false end
                self.ShaftProp=model
                model:SetNoDraw(true)
                self:CallOnRemove("ShaftProp",function() if IsValid(model) then model:Remove() end end)
            end
            local t=first and profile.view or profile.world
            local ang=matrix:GetAngles()
            local at=matrix:GetTranslation()+ang:Forward()*t[1]+ang:Right()*t[2]+ang:Up()*t[3]
            ang:RotateAroundAxis(ang:Up(),t[5])
            ang:RotateAroundAxis(ang:Right(),t[4])
            ang:RotateAroundAxis(ang:Forward(),t[6])
            if model.transform~=t then
                local scale=Matrix()
                scale:Scale(Vector(t[7],t[8],t[9]))
                model:EnableMatrix("RenderMultiply",scale)
                model.transform=t
            end
            local g=profile.grip
            if g then
                local offset=Vector(g[1]*t[7],g[2]*t[8],g[3]*t[9])
                offset:Rotate(ang)
                at=at-offset
            end
            model:SetPos(at) model:SetAngles(ang)
            model:SetupBones() model:DrawModel()
            return true
        end
        function w:PreDrawViewModel(vm)
            if vm:LookupBone(profile.bone) then
                self.ShaftOldBlend=render.GetBlend()
                render.SetBlend(0)
            end
        end
        function w:ShaftDrawGrip(vm) drawProp(self,vm,true) end
        function w:DrawWorldModel()
            local p=self:GetOwner()
            if IsValid(p) and ShaftFirstPersonTarget(p) then return end
            if not IsValid(p) or not drawProp(self,p,false) then self:DrawModel() end
        end
    end
    if CLIENT and b.prop then w.DrawWorldModelTranslucent=w.DrawWorldModel end
    weapons.Register(w,b.class)
end
if CLIENT then
    local enabled=CreateClientConVar("shaft_model_hands","1",true,false,"Показывать руки модели от первого лица",0,1)
    -- Restore blending before GM:PostDrawViewModel draws hands.
    hook.Add("PostDrawViewModel","ShaftGrip",function(vm,p,w)
        if not IsValid(w) or not w.ShaftOldBlend then return end
        render.SetBlend(w.ShaftOldBlend)
        w.ShaftOldBlend=nil
        w:ShaftDrawGrip(vm)
    end)
    local adapter,arms
    local function releaseHands()
        local oldArms,oldAdapter=arms,adapter
        arms,adapter=nil,nil
        if IsValid(oldArms) then oldArms:Remove() end
        if IsValid(oldAdapter) then oldAdapter:Remove() end
    end
    hook.Run("ShaftReleaseHands")
    hook.Add("ShaftReleaseHands","ShaftHandsRefresh",releaseHands)
    hook.Add("PreCleanupMap","ShaftHandsCleanup",releaseHands)
    hook.Add("ShutDown","ShaftHandsShutdown",releaseHands)
    -- Some meshes (including Alice) weight the palm to Anim_Attachment_LH.
    -- Collapsing that bone with the torso pulls the hand behind the camera.
    local function armBone(name)
        name=name:lower()
        if name:match("anim_attachment_[lr]h$") then return true end
        local part=name:match("bip01_[lr]_(.+)")
        return part and (part:find("arm") or part:find("hand") or part:find("finger")
            or part=="wrist" or part=="ulna" or part=="elbow" or part=="shoulder")
    end
    local function hideBody(ent,count)
        local hidden=ent.ShaftHidden
        if not hidden then
            hidden={}
            for i=0,count-1 do
                if not armBone(ent:GetBoneName(i)) then
                    hidden[#hidden+1]=i
                end
            end
            ent.ShaftHidden=hidden
        end
        for _,i in ipairs(hidden) do
            local m=ent:GetBoneMatrix(i)
            if m then
                m:SetScale(vector_origin)
                m:SetTranslation(EyePos()-EyeAngles():Forward()*25)
                ent:SetBoneMatrix(i,m)
            end
        end
    end
    local function attach(child,parent)
        child:SetNoDraw(true)
        child:SetParent(parent)
        child:SetLocalPos(vector_origin)
        child:SetLocalAngles(angle_zero)
        child:AddEffects(EF_BONEMERGE)
    end
    hook.Add("PreDrawPlayerHands","ShaftKnifeHands",function(h,vm,p,w)
        if not IsValid(w) or not IsValid(vm) or not IsValid(h) then return end
        if p:GetObserverMode()==OBS_MODE_CHASE or p:GetObserverMode()==OBS_MODE_ROAMING then return true end
        local custom=enabled:GetBool()
        local body=custom and p:Alive() and ShaftNeedsArms(p:GetModel()) and p:LookupBone("ValveBiped.Bip01_R_Hand") and p:LookupBone("ValveBiped.Bip01_L_Hand")
        if custom and not body and not w.ShaftTranslate then return end
        local parent=vm
        if w.ShaftTranslate then
            if not IsValid(adapter) then adapter=ClientsideModel(root.."c_hands_translator.mdl") end
            if not IsValid(adapter) then return end
            if adapter:GetParent()~=vm then attach(adapter,vm) end
            adapter:SetupBones()
            parent=adapter
        end
        local path=body and p:GetModel() or custom and h:GetModel() or "models/weapons/c_arms_citizen.mdl"
        if IsValid(arms) and arms:GetModel()~=path then arms:Remove() arms=nil end
        if not IsValid(arms) then
            arms=ClientsideModel(path)
            if body and IsValid(arms) then
                arms:AddCallback("BuildBonePositions",hideBody)
            end
        end
        if not IsValid(arms) then return end
        if arms:GetParent()~=parent then attach(arms,parent) end
        local source=body and p or h
        arms:SetSkin(custom and source:GetSkin() or 0)
        for i=0,arms:GetNumBodyGroups()-1 do arms:SetBodygroup(i,custom and source:GetBodygroup(i) or 0) end
        arms:SetupBones()
        arms:DrawModel()
        return true
    end)
    return
end
local function equip(p)
    if not IsValid(p) or not p:Alive() or (p:Team()~=TEAM_RUNNER and p:Team()~=TEAM_DEATH) then return end
    local id=tonumber(p:GetPData("shaft_blade","1")) or 1
    local b=ShaftBlades[id] or ShaftBlades[1]
    p:SetNWInt("shaft_blade",id)
    for _,wep in ipairs(p:GetWeapons()) do
        local k=wep:GetClass()
        if k=="weapon_crowbar" or k=="weapon_knife" or (wep.ShaftBlade and k~=b.class) then p:StripWeapon(k) end
    end
    if not p:HasWeapon(b.class) then p:Give(b.class) end
    if p:HasWeapon(b.class) then p:SelectWeapon(b.class)
    else p:Give("weapon_knife") p:SelectWeapon("weapon_knife") end
end
hook.Add("PlayerCanPickupWeapon","ShaftNoBar",function(p,w)
    if w:GetClass()=="weapon_crowbar" then return false end
end)
hook.Add("DeathrunPlayerLoadout","ShaftBlades",function(p)
    timer.Simple(0.1,function() equip(p) end)
end)
function ShaftSelectBlade(p,id)
    if not IsValid(p) or not ShaftBlades[id] or (p.BladeNext or 0)>CurTime() then return false end
    p.BladeNext=CurTime()+0.25
    p:SetPData("shaft_blade",id)
    p:SetNWInt("shaft_blade",id)
    equip(p)
    return true
end
concommand.Add("shaft_blade",function(p,_,args)
    if ShaftSelectBlade(p,tonumber(args[1])) then
        p:SetPData("shaft_gear_skin",0)
        p:SetNWInt("shaft_gear_skin",0)
    end
end)
