if SERVER then AddCSLuaFile("shaft_local/music.lua") AddCSLuaFile("shaft_local/music_shop.lua") end
local music=include("shaft_local/music.lua")
if CLIENT then include("shaft_local/music_shop.lua") end
local class="weapon_shaft_boombox"
local model="models/props_lab/citizenradio.mdl"
local function active(p)
    local w=p:GetActiveWeapon()
    return IsValid(w) and w:GetClass()==class
end
local swep={Base="weapon_base",PrintName="BoomBox",Slot=5,SlotPos=2,Spawnable=false,DrawAmmo=false,DrawCrosshair=false,
    ViewModel="models/weapons/c_rpg.mdl",WorldModel=model,UseHands=false,
    Primary={Ammo="none",ClipSize=-1,DefaultClip=-1,Automatic=false},
    Secondary={Ammo="none",ClipSize=-1,DefaultClip=-1,Automatic=false}}
function swep:Initialize() self:SetHoldType("rpg") end
function swep:PrimaryAttack()
    self:SetNextPrimaryFire(CurTime()+0.5)
    if CLIENT and IsFirstTimePredicted() then RunConsoleCommand("tts_boombox_run") end
end
function swep:SecondaryAttack()
    self:SetNextSecondaryFire(CurTime()+0.4)
    if CLIENT and IsFirstTimePredicted() then RunConsoleCommand("shaft_radio","pause") end
end
function swep:Reload()
    if CLIENT and IsFirstTimePredicted() and self:GetOwner():KeyPressed(IN_RELOAD) then RunConsoleCommand("shaft_radio","volume") end
end
local channels={}
local function elapsed(p)
    return p:GetNWBool("bb_hold") and p:GetNWFloat("bb_at",0) or math.max(0,CurTime()-p:GetNWFloat("bb_start",0))
end
if CLIENT then
    local function drawRadio(w,center,ang,width)
        if not IsValid(w.radio) then
            local m=ClientsideModel(model,RENDERGROUP_OTHER)
            if not IsValid(m) then return end
            m:SetNoDraw(true)
            local lo,hi=m:GetRenderBounds()
            local scale=width/math.max(hi.y-lo.y,1)
            m:SetModelScale(scale,0)
            m.offset=(lo+hi)*0.5*scale
            m.depth=(hi.x-lo.x)*0.5*scale
            w.radio=m
        end
        local m=w.radio
        local off=Vector(m.offset.x,m.offset.y,m.offset.z)
        off:Rotate(ang)
        m:SetPos(center-off) m:SetAngles(ang)
        m:SetupBones() m:DrawModel()
        return m.depth
    end
    function swep:OnRemove()
        if IsValid(self.box) then self.box:Remove() end
        if IsValid(self.radio) then self.radio:Remove() end
    end
    function swep:PreDrawViewModel() render.SetBlend(0) end
    function swep:PostDrawViewModel(vm,owner)
        render.SetBlend(1)
        local p=self:GetOwner()
        if not IsValid(p) then return end
        local bone=vm:LookupBone("base")
        local m=bone and vm:GetBoneMatrix(bone)
        if not m then return end
        local a=m:GetAngles()
        local at=m:GetTranslation()-a:Forward()*5.561+a:Right()*7.835-a:Up()*2.845
        a:RotateAroundAxis(a:Right(),15)
        a:RotateAroundAxis(a:Forward(),-90)
        if not IsValid(self.box) then
            self.box=ClientsideModel(model,RENDERGROUP_OTHER)
            if not IsValid(self.box) then return end
            self.box:SetNoDraw(true)
        end
        self.box:SetPos(at) self.box:SetAngles(a) self.box:SetupBones() self.box:DrawModel()
        local ch=channels[p] and channels[p].sound
        if not IsValid(ch) then return end
        local bars=Angle(a.p,a.y,a.r)
        bars:RotateAroundAxis(bars:Right(),90)
        bars:RotateAroundAxis(bars:Forward(),90)
        local bands={}
        ch:FFT(bands,FFT_8192)
        cam.IgnoreZ(true)
        cam.Start3D2D(at+a:Forward()*8.55+a:Right()*11.835,bars,0.02)
        surface.SetDrawColor(255,255,255)
        self.peaks=self.peaks or {}
        for i=1,64 do
            local peak=math.Clamp((bands[i] or 0)*5000,2,150)
            self.peaks[i]=Lerp(math.min(1,FrameTime()*30),self.peaks[i] or 0,peak)
            surface.DrawRect(110+(i-1)*10,5,7,self.peaks[i])
        end
        cam.End3D2D()
        local text=Angle(a.p,a.y,a.r)
        text:RotateAroundAxis(text:Up(),-50)
        text:RotateAroundAxis(text:Right(),180)
        text:RotateAroundAxis(text:Forward(),-90)
        cam.Start3D2D(at+a:Forward()*13+a:Right()*4.835+a:Up()*11,text,0.02)
        local hold=p:GetNWBool("bb_hold")
        draw.SimpleText(hold and "[ПКМ] Now paused" or "[ПКМ] Now played","S_Bold_40",0,0,hold and color_white or Color(94,130,158))
        local vol=p:GetNWInt("bb_volume",100)
        draw.SimpleText("[R] VOLUME: "..vol.."%","S_Bold_40",0,40,color_white)
        surface.SetFont("S_Bold_40")
        surface.SetDrawColor(255,255,255)
        surface.DrawRect(0,80,surface.GetTextSize("[R] VOLUME: 100%")*vol/100,10)
        draw.SimpleText(p:GetNWString("bb_title",""),"S_Bold_30",0,100,color_white)
        draw.SimpleText("by "..p:GetNWString("bb_author",""),"S_Bold_20",0,130,color_white)
        cam.End3D2D()
        cam.IgnoreZ(false)
    end
    function swep:DrawWorldModel()
        local p=self:GetOwner()
        if not IsValid(p) then self:DrawModel() return end
        local bone=p:LookupBone("ValveBiped.Bip01_R_Hand")
        if not bone then return end
        local pos=p:GetBonePosition(bone)
        drawRadio(self,pos,Angle(0,p:EyeAngles().y,0),17)
    end
end
weapons.Register(swep,class)
if SERVER then
    local function stop(p)
        p:SetNWString("bb_id","") p:SetNWBool("bb_hold",false)
    end
    local function control(p,op,id)
        if op=="stop" then stop(p) return end
        if not p:Alive() or p:GetNWBool("shaft_gag") or p:Team()==TEAM_GHOST then
            return
        end
        if (op=="take" or op=="play") and (not ShaftRadioAccess or not ShaftRadioAccess(p)) then
            return
        end
        if op=="take" then
            if not p:HasWeapon(class) then p:Give(class) end
            p:SelectWeapon(class) return
        end
        if not p:HasWeapon(class) then return end
        if op=="volume" then
            local v=p:GetNWInt("bb_volume",100)-25
            p:SetNWInt("bb_volume",v<25 and 100 or v)
        elseif op=="play" and isstring(id) and #id<=10 and id:match("^%d+$") then
            if not music.prepare(p,id) then return end
            p:SetNWInt("bb_volume",100)
            p:SetNWFloat("bb_start",CurTime()) p:SetNWBool("bb_hold",false)
            p:SetNWString("bb_id",id) p:SetNWInt("bb_rev",p:GetNWInt("bb_rev",0)+1)
        elseif op=="pause" and p:GetNWString("bb_id","")~="" then
            local hold=p:GetNWBool("bb_hold")
            if hold then p:SetNWFloat("bb_start",CurTime()-elapsed(p)) else p:SetNWFloat("bb_at",elapsed(p)) end
            p:SetNWBool("bb_hold",not hold)
        end
    end
    concommand.Add("shaft_radio",function(p,_,args)
        if not IsValid(p) or not p:IsFullyAuthenticated() or (p.bbNext or 0)>CurTime() then return end
        p.bbNext=CurTime()+0.12
        control(p,args[1],args[2])
    end)
    hook.Add("PlayerDeath","ShaftRadioOff",stop)
    timer.Create("ShaftRadioGuard",0.5,0,function()
        for _,p in ipairs(player.GetHumans()) do
            if p:GetNWString("bb_id","")~="" and (not p:Alive() or not p:HasWeapon(class) or p:GetNWBool("shaft_gag")) then stop(p) end
        end
    end)
    return
end
local selfOnly=CreateClientConVar("tts_avoid_boombox_play_self_only","0",true,false)
local enabled=CreateClientConVar("shaft_radio_listen","1",true,false)
local function cmd(op,id) RunConsoleCommand("shaft_radio",op,id or "") end
local function discard(p)
    local s=channels[p]
    if s and IsValid(s.sound) then s.sound:Stop() end
    channels[p]=nil
end
hook.Add("EntityRemoved","ShaftRadioClear",discard)
hook.Add("InitPostEntity","ShaftMusicInitialAccess",function() music.list() end)
local function play(p)
    local id=p:GetNWString("bb_id","")
    local rev=p:GetNWInt("bb_rev",0)
    if (music.available and not music.available[id]) or not enabled:GetBool() or (selfOnly:GetBool() and p~=LocalPlayer()) or id=="" or (p~=LocalPlayer() and EyePos():DistToSqr(p:EyePos())>750^2) or p:IsDormant() or (p~=LocalPlayer() and p:IsMuted()) then discard(p) return end
    local c=channels[p]
    if c and c.retryAt and c.id==id and c.rev==rev and CurTime()>=c.retryAt then
        discard(p)
        c=nil
    end
    if not c or c.rev~=rev or c.id~=id then
        discard(p)
        c={rev=rev,id=id}
        channels[p]=c
        music.get(id,function(path)
            if not IsValid(p) or channels[p]~=c then return end
            if not path then
                channels[p]=nil
                if p==LocalPlayer() then cmd("stop") end
                return
            end
            sound.PlayFile(path,"noplay noblock",function(ch,err,why)
            if not IsValid(p) or channels[p]~=c then if IsValid(ch) then ch:Stop() end return end
            if not IsValid(ch) then
                if p==LocalPlayer() then
                    print("BoomBox: "..tostring(why))
                    cmd("stop")
                else
                    c.retryAt=CurTime()+10
                end
                return
            end
            c.sound=ch
            end)
        end)
        return
    end
    local ch=c.sound
    if not IsValid(ch) then return end
    local t=elapsed(p)
    if ch:GetLength()>0 and t>=ch:GetLength() then
        if not c.ended and p==LocalPlayer() then cmd("stop") end
        c.ended=true ch:Stop() return
    end
    local dist=EyePos():Distance(p:EyePos())
    local gain=math.Clamp((750-dist)/550,0,1)
    ch:SetVolume(p:GetNWInt("bb_volume",100)/100*gain)
    if math.abs(t-ch:GetTime())>0.6 then ch:SetTime(t) end
    if p:GetNWBool("bb_hold") then
        if ch:GetState()==GMOD_CHANNEL_PLAYING then ch:Pause() end
    elseif ch:GetState()~=GMOD_CHANNEL_PLAYING then ch:Play() end
end
timer.Create("ShaftRadioPlayback",0.15,0,function()
    for _,p in ipairs(player.GetHumans()) do play(p) end
end)
local frame
local function open()
    if IsValid(frame) then frame:Remove() end
    music.list()
    local me=LocalPlayer()
    if not active(me) then cmd("take") end
    frame=vgui.Create(".CCFrame")
    frame:SetTitle("Трек-лист")
    local k=math.Clamp(ScrH()/1080,0.66,1.5)
    local width,height=math.Round(300*k),math.Round(400*k)
    frame:SetSize(width,height) frame:Center() frame:MakePopup()
    local current=frame
    frame.OnRemove=function() if current==frame then music.refresh=nil end end
    local tab,page=1,1
    local function button(parent,text,x,y,w,h,fn)
        local b=vgui.Create(".CCButton",parent)
        b:SetPos(x,y) b:SetSize(w,h) b:SetBorders(false)
        b.LerpedColor=Color(94,130,158)
        b.Font=k<0.85 and "S_Regular_10" or "S_Regular_15"
        b.Text=text b.DoClick=fn
        return b
    end
    local row=math.Round(20*k)
    local top=math.max(20,math.Round(30*k))
    local inner=width-8
    local foot=height-row-4
    local list=vgui.Create("DScrollPanel",frame)
    list:SetPos(4,top+2*row+5) list:SetSize(inner,foot-top-2*row-8)
    local search=vgui.Create("DTextEntry",frame)
    search:SetPos(4,top+row+2) search:SetSize(inner-52*k,row)
    search:SetFont(k<0.85 and "S_Regular_10" or "S_Regular_15")
    search:SetPaintBackground(false) search:SetTextColor(color_white)
    search:SetPlaceholderText("Название или автор")
    local indicator=button(frame,"",4+40*k,foot,inner-80*k,row,function() end)
    local function fold(str)
        return string.lower(str):gsub("[\208][\144-\175]",function(pair)
            return utf8.char(utf8.codepoint(pair)+32)
        end):gsub("Ё","ё")
    end
    local function refresh()
        if not IsValid(list) then return end
        list:Clear() list:GetVBar():SetScroll(0)
        local entries={}
        local query=fold(search:GetValue())
        for _,t in ipairs(music.rows) do
            local title=t.name.." ( "..t.author.." )"
            if (tab==1 and t.public or tab==2 and t.shared or tab==3 and t.fav or tab==4 and t.mine)
                and string.find(fold(title),query,1,true) then
                entries[#entries+1]={t.id,title,t}
            end
        end
        page=math.Clamp(page,1,math.max(1,math.ceil(#entries/20)))
        indicator.Text="Страница: "..page
        if #entries==0 then
            local empty=button(list,"Список пуст",0,0,inner,28,function() end)
            empty:SetTooltip("Серверная библиотека · garrysmod/data/shaft_music")
        end
        for i=20*(page-1)+1,math.min(page*20,#entries) do
            local id,title,t=unpack(entries[i])
            local b=button(list,title,0,0,inner,25*k,function()
                music.selected=id
                music.get(id,function(path)
                    if music.selected~=id then return end
                    if path then cmd("play",id) else ShaftNotes:AddNote("Не удалось загрузить трек",1,4) end
                end)
            end)
            b:Dock(TOP) b:SetTooltip(title)
            b.Think=function(v)
                v.Active=me:GetNWString("bb_id","")==id
                local n=music.progress(id)
                v.Text=n and (n.."%  "..title) or title
            end
            b.DoRightClick=function()
                local menu=DermaMenu()
                menu:AddOption(t.fav and "Из избранного" or "В избранное",function() music.edit(id,"favorite") end)
                if t.mine then
                    menu:AddOption("Изменить трек",function() music.manage(t) end)
                end
                menu:AddOption("Стоп",function() music.selected=nil cmd("stop") end)
                menu:Open()
            end
        end
    end
    for i,title in ipairs({"Общие","Поделились","Избранное","Мои"}) do
        local n=i
        local b=button(frame,title,4+(n-1)*inner/4,top,inner/4,row,function() tab=n page=1 refresh() end)
        b.Think=function(v) v.Active=tab==n end
    end
    music.refresh=refresh
    local function find() music.list() page=1 refresh() end
    button(frame,"Поиск",4+inner-50*k,top+row+2,50*k,row,find)
    search.OnEnter=find
    button(frame,"Пред",4,foot,40*k,row,function() page=page-1 refresh() end)
    button(frame,"След",4+inner-40*k,foot,40*k,row,function() page=page+1 refresh() end)
    indicator.DoClick=function()
        local menu=DermaMenu()
        menu:AddOption("Обновить библиотеку",function() RunConsoleCommand("shaft_music_reload") music.list() end)
        menu:AddOption("Пауза / Старт",function() cmd("pause") end)
        menu:AddOption("Стоп",function() music.selected=nil cmd("stop") end)
        menu:AddOption(enabled:GetBool() and "Выключить звук" or "Включить звук",function()
            RunConsoleCommand("shaft_radio_listen",enabled:GetBool() and "0" or "1")
        end)
        menu:Open()
    end
    refresh()
end
concommand.Add("tts_boombox_run",open)
concommand.Add("shaft_boombox",open)
