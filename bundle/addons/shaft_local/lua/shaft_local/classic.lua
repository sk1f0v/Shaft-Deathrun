-- Deathrun, July 2021. Sizes measured at 1920 x 1080.
if SERVER then

    concommand.Add("shaft_setstatus",function(p,_,args)
        if not IsValid(p) or (p.ShaftPremiumUntil or 0)<=os.time() or not p:IsFullyAuthenticated() or (p.ShaftNextStatus or 0)>CurTime() then return end
        local v=string.Trim(utf8.force(args[1] or ""):gsub("%c"," "))
        if #v>128 or utf8.len(v)>48 or (v~="" and (p:GetNWBool("shaft_mute") or p:GetNWBool("ulx_muted"))) then return end
        p.ShaftNextStatus=CurTime()+1
        p:SetPData("shaft_status",v)
        p:SetNWString("shaft_status",v)
    end)
    return
end

net.Receive("ShaftPresence",function()
    local id,nick,text=net.ReadString(),net.ReadString(),net.ReadString()
    chat.AddText(DR.Colors.Text.Clouds,"[",DR.Colors.Text.Turq,"DEATHRUN",DR.Colors.Text.Clouds,"][",
        Color(69,165,216),id,color_white,"] ",Color(231,180,195),nick,color_white,text)
end)
net.Receive("ShaftNewYearGift",function()
    local nick,item=net.ReadString(),net.ReadString()
    local verb=net.ReadBool() and " получила " or " получил "
    local blue=Color(11,53,114)
    chat.AddText(color_white,"[",blue,"SYSTEM",color_white,"] ",blue,nick,
        color_white,verb,blue,item,color_white," в качестве подарка на Новый Год")
end)
net.Receive("ShaftKillReward",function()
    notification.AddLegacy(net.ReadString(),NOTIFY_HINT,5)
end)

local blue,red,paper=Color(57,138,200),Color(242,108,79),Color(245,247,253,213)
local lidi=(function()
-- SPDX-License-Identifier: GPL-3.0-only
-- Adapted for Shaft Deathrun from totor13x/shaft-cc-gmod-murder,
-- gamemode/cl_hudlidi.lua @ 64c793aeb4a179b2760521fc540f2157761876fe.
-- No Murder role, event, inventory or round dependencies.
local H={}
local glass=Color(255,255,255,150)
local carbon=Color(28,28,28)
local function rect(x,y,w,h,c)
    surface.SetDrawColor(c)
    surface.DrawRect(math.Round(x),math.Round(y),math.Round(w),math.Round(h))
end
local function label(s,font,x,y,c)
    draw.SimpleText(s,font,x,y,c,1,1)
end
function H.fonts(k)
    local function create(name,size,weight)
        surface.CreateFont(name,{font="Default",size=math.Round(size*k),weight=weight,antialias=true,extended=true})
    end
    create("ShaftLiDiClock",20,800)
    create("ShaftLiDiDate",13,500)
    create("ShaftLiDiHealth",48,800)
    create("ShaftLiDiSmall",13,700)
end
function H.clock(k,mid,top,c,bright,remaining,me)
    local x=mid-35*k
    local bg=bright and glass or carbon
    local fg=bright and color_white or c
    rect(x,top,70*k,25*k,bg)
    label(remaining,"ShaftLiDiClock",mid,top+12*k,c)
    rect(x,top+25*k,70*k,30*k,bright and c or carbon)
    local now=os.time()
    label(os.date("%H:%M",now),"ShaftLiDiClock",mid,top+33.5*k,fg)
    label(os.date("%d.%m.%Y",now),"ShaftLiDiDate",mid,top+47*k,fg)
    local muted=me:GetNWBool("shaft_mute") or me:GetNWBool("ulx_muted")
    local gagged=me:GetNWBool("shaft_gag") or me:GetNWBool("ulx_gagged")
    if muted or gagged then
        local msg=muted and (gagged and "Чат и микрофон отключены" or "Чат отключён") or "Микрофон отключён"
        rect(0,0,ScrW(),20*k,glass)
        label(msg,"ShaftLiDiSmall",mid,9*k,Color(148,0,0))
    end
end
function H.vitals(k,x,y,c,bright,p,speed,fit)
    local bg=bright and glass or carbon
    local alive=p:Alive() and p:GetObserverMode()==OBS_MODE_NONE
        and p:Team()~=TEAM_SPECTATOR and p:Team()~=TEAM_GHOST
    local hp=alive and math.max(0,p:Health()) or 0
    local fill=math.min(hp,100)
    local nickFont=k==1 and "Default" or "ShaftLiDiSmall"
    rect(x,y,200*k,16*k,bg)
    draw.SimpleText(fit(p:Nick(),nickFont,192*k),nickFont,x+4*k,y+8*k,c,0,1)
    rect(x,y+16*k,200*k,50*k,bright and glass or Color(28,28,28,150))
    rect(x+(100-fill)*k,y+16*k,2*fill*k,50*k,bright and c or carbon)
    draw.SimpleTextOutlined(hp,"ShaftLiDiHealth",x+100*k,y+39*k,bright and hp>0 and color_white or c,1,1,1,bright and c or carbon)
    surface.SetFont("ShaftLiDiClock")
    local w=math.max(40*k,surface.GetTextSize(speed)+6*k)
    rect((ScrW()-w)/2,y+36*k,w,27*k,bg)
    label(speed,"ShaftLiDiClock",ScrW()/2,y+48*k,c)
end
-- LiDi pickup panel. Team colour replaces the Murder role colour.
local pickup,started
function H.pick(w)
    if w.ShaftBlade then return true end
    local name=w:GetPrintName()
    if not name or name=="" then name=w:GetClass() end
    pickup=language.GetPhrase(name)
    started=CurTime()
    return true
end
function H.notice(k,c,fit)
    if not pickup then return end
    local frames=math.max(0,CurTime()-started-2.1)*60
    if frames>=300 then pickup=nil return end
    local font="ShaftLiDiClock"
    local prefix="ПОДОБРАН "
    surface.SetFont(font)
    local width=surface.GetTextSize(prefix)
    local x,y=ScrW()-460*k,ScrH()-50*k
    local tint=ColorAlpha(c,math.floor(255-frames*.8))
    rect(x,y,200*k,25*k,Color(255,255,255,math.floor(150-frames*.5)))
    draw.SimpleText(prefix,font,x+5*k,y+12*k,tint,0,1)
    draw.SimpleText(fit(pickup,font,188*k-width),font,x+width+7*k,y+12*k,tint,0,1)
end
return H

end)()
local lightStyle=CreateClientConVar("shaft_hud_light","0",true,false,"White HUD",0,1)
local reticle=CreateClientConVar("shaft_july_crosshair","1",true,false)
local function speedValue(v,water)
    return string.format("%.1f",math.floor(v/(water and 25 or 5))/10)
end
local ink,white=Color(35,38,44),color_white
local function box(x,y,w,h,c)
    surface.SetDrawColor(c)
    surface.DrawRect(math.Round(x),math.Round(y),math.Round(w),math.Round(h))
end
local function fit(v,font,w)
    surface.SetFont(font)
    if surface.GetTextSize(v)<=w then return v end
    local low,high,best=0,(utf8.len(v) or 0)-1,""
    while low<=high do
        local n=math.floor((low+high)/2)
        local s=v:sub(1,utf8.offset(v,n+1)-1).."…"
        if surface.GetTextSize(s)<=w then best=s low=n+1 else high=n-1 end
    end
    return best
end
local function center(s,font,x,y,c)
    draw.SimpleText(s,font,x,y,c,1,1)
end
local k
local function rebuild()
    k=math.Clamp(math.min(ScrH()/900,ScrW()/1366),0.65,1)
    lidi.fonts(k)
end

rebuild()
hook.Add("OnScreenSizeChanged","ShaftSize",rebuild)

local function roundClock(phase,remaining)
    local seconds=phase==ROUND_WAITING and 0 or math.max(0,math.ceil(remaining-0.001))
    return string.format("%02d:%02d",math.floor(seconds/60),seconds%60)
end
local function classicActive()
    return GetConVar("deathrun_hud_theme"):GetInt()==4
end
hook.Add("HUDWeaponPickedUp","ShaftBladeNotice",function(w)
    if classicActive() and IsValid(w) then return lidi.pick(w) end
end)
local function shade(p)
    return p:Team()==TEAM_DEATH and red or blue
end
-- Shaft Murder cl_hud.lua hides ammunition, leaving slot selection to the engine.
hook.Add("HUDAmmoPickedUp","ShaftQuietAmmo",function() return true end)
hook.Add("HUDShouldDraw","ShaftWeaponHUD",function(name)
    if name=="CHudDeathNotice" or name=="CHudHistoryResource" or name=="CHudAmmo" or name=="CHudSecondaryAmmo" then return false end
end)
-- Remove the former picker when updating a running client.
hook.Remove("PlayerBindPress","ShaftSelectWeapon")
hook.Remove("CreateMove","ShaftConfirmWeapon")
hook.Remove("HUDPaint","ShaftDrawWeapons")

local function targetLabels()
    local me=LocalPlayer()
    local viewed=me:GetObserverTarget()
    local origin=EyePos()
    local skip={me}
    if IsValid(viewed) then skip[#skip+1]=viewed end
    local trace=util.TraceLine({start=origin,endpos=origin+EyeAngles():Forward()*4096,filter=skip,mask=MASK_SHOT})
    local target=trace.Entity
    if IsValid(target) and target:IsPlayer() and target:Alive() and target:Team()~=TEAM_GHOST then
        local hp=math.Round(100*target:Health()/math.max(1,target:GetMaxHealth()))
        draw.SimpleTextOutlined(target:Nick().." - "..hp.."%","S_Bold_20",ScrW()/2,ScrH()/2+17,shade(target),1,1,1,Color(0,0,0,65))
    end
    for _,p in ipairs(player.GetAll()) do
        if p~=me and p~=viewed and p:Alive() and (p:Team()==TEAM_RUNNER or p:Team()==TEAM_DEATH) and not p:IsDormant() then
            local head=p:EyePos()
            local pos=head:ToScreen()
            local d=origin:Distance(head)
            if pos.visible and d<750 then
                local tr=util.TraceLine({start=origin,endpos=head,filter=skip,mask=MASK_VISIBLE})
                if not tr.Hit or tr.Entity==p then
                    local alpha=255*math.Clamp((750-d)/550,0,1)
                    local col=shade(p)
                    local function label(t,font,y,c)
                        draw.SimpleText(t,font,pos.x+1,pos.y+y+1,Color(0,0,0,alpha*.65),1,1)
                        draw.SimpleText(t,font,pos.x,pos.y+y,Color(c.r,c.g,c.b,alpha),1,1)
                    end
                    label(p:Nick(),"S_Regular_23",-47,white)
                    label("Ранг: "..ShaftRank(p),"S_Regular_20",-29,white)
                    label(p:Team()==TEAM_DEATH and "Убийца" or "Раннер","S_Bold_15",-13,col)
                end
            end
        end
    end
end
local voices={}
local function startVoice(p)
    if not classicActive() or not IsValid(p) then return end
    if IsValid(voices[p]) then voices[p].untilTime=nil return true end
    local row=vgui.Create("DPanel")
    voices[p]=row
    row:ParentToHUD() row:SetSize(250,28) row:SetPos(ScrW()-300,ScrH()-128)
    row:SetMouseInputEnabled(false)
    local avatar=vgui.Create("AvatarImage",row)
    avatar:SetSize(32,32) avatar:SetPlayer(p,32)
    row.Paint=function(_,w,h)
        if not IsValid(p) then return end
        box(32,0,w-32,h,shade(p))
        draw.SimpleText(fit(p:Nick()..(p:GetNWBool("IsLisen") and " (без звука)" or ""),"S_Regular_20",w-40),"S_Regular_20",36,14,white,0,1)
    end
    return true
end
hook.Add("PlayerStartVoice","ShaftTalk",startVoice)
hook.Add("PlayerEndVoice","ShaftTalk",function(p)
    if IsValid(voices[p]) then voices[p].untilTime=RealTime()+0.7 return true end
end)
hook.Add("Think","ShaftTalk",function()
    local n=0
    for p,row in pairs(voices) do
        local remain=IsValid(row) and row.untilTime and row.untilTime-RealTime() or 1
        if not IsValid(p) or not IsValid(row) or remain<=0 or not classicActive() then
            if IsValid(row) then row:Remove() end
            voices[p]=nil
        else
            row:SetAlpha(math.Clamp(remain*255/0.7,0,255))
            row:SetPos(ScrW()-300,ScrH()-128-30*n)
            n=n+1
        end
    end
end)
local function hud()
    local me=LocalPlayer()
    local p=me:GetObserverTarget()
    if not IsValid(p) or not p:IsPlayer() then p=me end
    local c=p:Team()==TEAM_DEATH and red or blue
    local bright=lightStyle:GetBool()
    local margin=math.Round(50*k)
    local x,y=margin,ScrH()-116*k
    local mid=ScrW()/2
    lidi.vitals(k,x,y,c,bright,p,speedValue(p:GetVelocity():Length2D(),p:WaterLevel()>=3),fit)
    if p==me then lidi.notice(k,c,fit) end
    local top=math.Round(36*k)
    if p~=me then
        draw.SimpleText("Набл.: "..p:Nick(),"S_Bold_35",ScrW()-35,top,white,2)
    end
    local watching={}
    local statuses={}
    for _,v in ipairs(player.GetAll()) do
        if me:Alive() and v:GetObserverTarget()==me then table.insert(watching,v:Nick()) end
        local msg=v:GetNWString("shaft_status","")
        if msg~="" and not v:GetNWBool("shaft_mute") and not v:GetNWBool("ulx_muted") and not ShaftTextMuted(v) then
            table.insert(statuses,{v:Nick()..": "..msg,v:Team()==TEAM_DEATH and red or ink,v})
        end
    end
    if #watching>0 then
        local right=ScrW()-35-200
        box(right,top,200,20,c)
        draw.SimpleText("Наблюдатели","S_Bold_15",right+4,top+10,white,0,1)
        for i,nick in ipairs(watching) do
            box(right,top+i*20,200,20,paper)
            center(fit(nick,"S_Regular_15",194),"S_Regular_15",right+100,top+i*20+10,c)
        end
    end
    top=math.Round(36*k)
    if ROUND:GetCurrent()==ROUND_OVER then return end
    if #statuses>0 then
        local w=math.min(270,mid-margin-44)
        box(x,top,w,20,c)
        draw.SimpleText("Статусы игроков","S_Bold_15",x+4,top+10,white,0,1)
        for i,v in ipairs(statuses) do
            box(x,top+20+(i-1)*18,w,18,paper)
            local prefix=fit(v[3]:Nick()..": ","S_Bold_15",w*0.52)
            local dx=draw.SimpleText(prefix,"S_Bold_15",x+4,top+11+i*18,v[2],0,1)
            local msg=fit(v[3]:GetNWString("shaft_status",""),"S_Bold_15",w-8-dx)
            ShaftDrawParts(ShaftStatusParts(v[3],msg,v[2]),"S_Bold_15",x+4+dx,top+11+i*18,1)
        end
    end
    lidi.clock(k,mid,top,c,bright,roundClock(ROUND:GetCurrent(),ROUND:GetTimer()),me)

end
local function results(id,rows)
    local c=id==TEAM_DEATH and red or blue
    local title=id==TEAM_RUNNER and "РАННЕРЫ ПОБЕДИЛИ!" or id==TEAM_DEATH and "УБИЙЦЫ ПОБЕДИЛИ!" or "НИЧЬЯ!"
    local m=ScrW()/2
    local w=math.min(628,ScrW()-20)
    box(m-w/2,24,w,88,c)
    draw.SimpleTextOutlined(title,"S_ExtraBold_50",m,68,white,1,1,1,Color(0,0,0,80))
    if not rows or #rows==0 then return end
    box(m-w/2,116,w,24,paper)
    center("САМЫЕ ЦЕННЫЕ ИГРОКИ","S_Regular_20",m,128,c)
    for i,str in ipairs(rows) do
        local label=str:gsub(" survived the round!$"," остался живым!"):gsub(" got (%d+) kills?!$"," — устранений: %1")
        box(m-w/2,116+i*28,w,24,c)
        center(fit(label,"S_Regular_20",w-12),"S_Regular_20",m,128+i*28,white)
    end
end
local function installHUD()
    if not DR or not DR.AddCustomHUD or not DR.HUDDrawFunctions or not GetConVar("deathrun_hud_theme") then return end
    DR:AddCustomHUD(4,hud,function() end)
    local stage="PostDrawTranslucentRenderables"
    local stats=hook.GetTable()[stage] and hook.GetTable()[stage].statsdisplay
    if stats and stats~=DR.ShaftStatsWrapper then
        DR.ShaftStatsWrapper=function(...)
            if classicActive() then return end
            return stats(...)
        end
        hook.Add(stage,"statsdisplay",DR.ShaftStatsWrapper)
    end
    DR.ShaftOriginalTargets=DR.ShaftOriginalTargets or DR.DrawTargetID
    function DR:DrawTargetID()
        if classicActive() then return targetLabels() end
        return self:ShaftOriginalTargets()
    end
    DR.ShaftCrosshair=DR.ShaftCrosshair or DR.DrawCrosshair
    function DR:DrawCrosshair(x,y)
        if GetConVar("deathrun_hud_theme"):GetInt()~=4 or not reticle:GetBool() then
            return self:ShaftCrosshair(x,y)
        end
        local w=math.max(1,math.Round(2*k))
        local c=Color(195,10,20)
        box(x-7*k,y-w/2,14*k,w,c)
        box(x-w/2,y-7*k,w,14*k,c)
    end
    DR.ShaftOldWinners=DR.ShaftOldWinners or DR.DrawWinners
    function DR:DrawWinners(id,rows,...)
        if GetConVar("deathrun_hud_theme"):GetInt()==4 then return results(id,rows) end
        return self:ShaftOldWinners(id,rows,...)
    end
    if not classicActive() then
        RunConsoleCommand("deathrun_hud_theme","4")
    end
end
hook.Add("InitPostEntity","ShaftArchive",installHUD)
-- cl_hud.lua rebuilds DR.HUDDrawFunctions during Lua refresh, without InitPostEntity.
hook.Add("OnReloaded","ShaftArchive",function()
    timer.Simple(0,installHUD)
end)
if IsValid(LocalPlayer()) then timer.Simple(0,installHUD) end
-- Keep the last server response across client-only Lua reloads on this map.
local cached=ZONE and ZONE.ShaftRecords
if cached and cached.map~=game.GetMap() then cached=nil end
local fastest,personal=cached and cached.rows or {},cached and cached.best or 0
net.Receive("ShaftMapNine",function()
    fastest={}
    for i=1,net.ReadUInt(4) do
        fastest[i]={net.ReadString(),net.ReadUInt(32)}
    end
    personal=net.ReadUInt(32)
    if ZONE then ZONE.ShaftRecords={map=game.GetMap(),rows=fastest,best=personal} end
end)
local function raceTime(cs)
    if cs==0 then return "--:--:--" end
    return string.format("%02d:%02d:%02d",math.floor(cs/6000),math.floor(cs/100)%60,cs%100)
end
local pink,shadow,panel=Color(236,174,204),Color(0,0,0,155),Color(34,34,34)
-- Double resolution for the oblique view of the board.
for _,face in ipairs({"ExtraBold","Regular","Bold"}) do
    surface.CreateFont("ShaftRecords"..face,{
        font="OpenSans-"..face.."-ShaftIM",size=face=="ExtraBold" and 95 or 96,extended=true,antialias=true
    })
end
local function boardText(s,font,x,y,c,align,slant)
    if slant then
        local m=Matrix()
        m:SetField(1,2,-.10)
        m:SetField(1,4,y*.10)
        cam.PushModelMatrix(m,true)
    end
    draw.SimpleText(s,font,x+4,y+4,shadow,align,1)
    draw.SimpleText(s,font,x,y,c,align,1)
    if slant then cam.PopModelMatrix() end
end
local lastRows,labels,bestLabel
local function board()
    if lastRows~=fastest then
        lastRows,labels,bestLabel=fastest,{},raceTime(personal)
        for i,row in ipairs(fastest) do
            labels[i]={fit(i..". "..row[1],"ShaftRecordsRegular",1240),raceTime(row[2])}
        end
    end
    box(-840,-1660,1680,1660,panel)
    boardText("ТОП 9 РЕКОРДОВ","ShaftRecordsExtraBold",0,-1570,white,1)
    if #fastest==0 then boardText("Пока нет результатов","ShaftRecordsRegular",0,-830,white,1) end
    for i,row in ipairs(labels) do
        local y=-1430+138*(i-1)
        boardText(row[1],"ShaftRecordsRegular",-828,y,white,0)
        boardText(row[2],"ShaftRecordsRegular",826,y,pink,2)
    end
    boardText("Ваш лучший результат","ShaftRecordsBold",-830,-108,white,0,true)
    boardText(bestLabel,"ShaftRecordsBold",826,-108,pink,2)
end
-- Map overrides affect placement only.
local boardSites={
    deathrun_undertale_v1=Vector(-1456,-4928,168),
    deathrun_solar_v3_1=Vector(-944,-604,27),
    deathrun_snowdream=Vector(301,-432,7961),
    deathrun_pool_final1=Vector(-112,-1376,72),
    deathrun_docks_v1=Vector(740,6480,95)
}
local boardCache=setmetatable({},{__mode="k"})
local BOARD_SCALE=.06424
local BOARD_HEIGHT=1660*BOARD_SCALE
local function drawBoard(anchor)
    -- Rotate around the fixed bottom centre, even within 24 units.
    local dir=EyePos()-anchor
    if dir:Length2DSqr()<.01 then return end
    cam.Start3D2D(anchor,Angle(0,dir:Angle().y+90,90),BOARD_SCALE)
    board()
    cam.End3D2D()
end
-- The stock wireframe material can draw opaque lines regardless of vertex alpha.
local edgeMaterial=CreateMaterial("shaft_finish_edges","UnlitGeneric",{
    ["$basetexture"]="color/white",["$translucent"]="1",
    ["$vertexcolor"]="1",["$vertexalpha"]="1",["$ignorez"]="0"
})
local edgePairs={1,2,2,3,3,4,4,1,5,6,6,7,7,8,8,5,1,5,2,6,3,7,4,8}
local function drawFinishEdges(lo,hi,eye,cached)
    local nearest=Vector(math.Clamp(eye.x,lo.x,hi.x),math.Clamp(eye.y,lo.y,hi.y),math.Clamp(eye.z,lo.z,hi.z))
    local t=math.Clamp(1-eye:Distance(nearest)/300,0,1)
    local opacity=math.Round(44*t*t*(3-2*t))
    if opacity<=0 then return end
    local corners=cached.corners or {
        lo,Vector(hi.x,lo.y,lo.z),Vector(hi.x,hi.y,lo.z),Vector(lo.x,hi.y,lo.z),
        Vector(lo.x,lo.y,hi.z),Vector(hi.x,lo.y,hi.z),hi,Vector(lo.x,hi.y,hi.z)
    }
    cached.corners=corners
    render.SetMaterial(edgeMaterial)
    mesh.Begin(MATERIAL_LINES,12)
    for _,i in ipairs(edgePairs) do
        mesh.Position(corners[i])
        mesh.Color(255,255,255,opacity)
        mesh.AdvanceVertex()
    end
    mesh.End()
end
hook.Add("ShaftDrawFinish","ShaftGate",function(z,alpha)
    if alpha<=0 then return true end
    local lo,hi=VectorMinMax(z.pos1,z.pos2)
    local origin=(lo+hi)*.5
    local cached=boardCache[z]
    if not cached or cached.lo~=lo or cached.hi~=hi or cached.manual~=z.shaftBoard then
        cached={lo=lo,hi=hi,manual=z.shaftBoard,anchor=z.shaftBoard}
        boardCache[z]=cached
    end
    drawFinishEdges(lo,hi,EyePos(),cached)
    if cached.anchor then drawBoard(cached.anchor) return true end
    local site=not z.shaftCustom and boardSites[game.GetMap()]
    if site and site:DistToSqr(origin)>=160*160 then site=nil end
    local anchor=site and Vector(site.x,site.y,site.z) or Vector(origin.x,origin.y,lo.z+54)
    -- Preserve the existing overhead clearance where possible, lowering only the base.
    local gap=site and 3 or 3+BOARD_HEIGHT*.25
    local ceiling=util.TraceLine({start=anchor,endpos=anchor+Vector(0,0,BOARD_HEIGHT+gap),mask=MASK_SOLID_BRUSHONLY})
    if ceiling.Hit then
        local base=ceiling.HitPos.z-BOARD_HEIGHT
        local preferred=math.max(lo.z+33,base-gap)
        anchor.z=math.max(lo.z+1,math.min(anchor.z,preferred,base-3))
    end
    cached.anchor=anchor
    drawBoard(anchor)
    return true
end)
-- The No Stone choice room is separated from the finish by a teleport.
-- Display only. This never registers a second finish.
local choiceMaps={deathrun_no_stone_retextured=true,deathrun_no_stone_rete_v2_1=true,deathrun_no_stone_rete_v3_1=true}
if choiceMaps[game.GetMap()] then
    local room=Vector(14300,-10669,118)
    hook.Add("PostDrawTranslucentRenderables","ShaftChoiceRecords",function(depth,sky)
        if depth or sky or EyePos():DistToSqr(room)>1000000 then return end
        if not GetConVar("deathrun_zones_visibility"):GetBool() then return end
        for _,z in pairs(ZONE.zones or {}) do
            if z.type=="end" and not z.shaftCustom then drawBoard(room) return end
        end
    end)
end
local balloons={}
local palette={blue,red,Color(255,210,40),Color(97,218,127),Color(211,114,255)}
local function clearParty()
    for _,b in ipairs(balloons) do if IsValid(b.model) then b.model:Remove() end end
    balloons={}
end
local function launch(pos,count)
    for i=1,count do
        local model=ClientsideModel("models/maxofs2d/balloon_classic.mdl",RENDERGROUP_OPAQUE)
        if IsValid(model) then
            local angle=2*math.pi*i/count
            local dir=Vector(math.cos(angle),math.sin(angle),0)
            local start=pos+dir*38+Vector(0,0,22)
            model:SetPos(start)
            model:SetColor(palette[(i-1)%#palette+1])
            model:SetSkin((i-1)%4)
            model:SetModelScale(.8,0)
            table.insert(balloons,{model=model,start=start,dir=dir,time=CurTime(),speed=math.Rand(47,78),phase=angle})
        end
    end
end
hook.Add("DeathrunRoundWin","ShaftParty",function(teamID)
    clearParty()
    if teamID~=TEAM_RUNNER and teamID~=TEAM_DEATH then return end
    local winners={}
    for _,p in ipairs(team.GetPlayers(teamID)) do
        if p:Alive() then table.insert(winners,p) end
    end
    for _,p in ipairs(winners) do
        launch(p:GetPos(),math.Clamp(math.floor(36/#winners),2,10))
    end
end)
hook.Add("Think","ShaftFloat",function()
    for i=#balloons,1,-1 do
        local b=balloons[i]
        local t=CurTime()-b.time
        if t>4.5 or not IsValid(b.model) then
            if IsValid(b.model) then b.model:Remove() end
            table.remove(balloons,i)
        else
            local wave=math.sin(2*t+b.phase)
            b.model:SetPos(b.start+b.dir*(16*t+wave*5)+Vector(0,0,b.speed*t+4*t*t))
            b.model:SetAngles(Angle(wave*7,b.phase*57+12*t,0))
            if t>4 then b.model:SetModelScale(.8*(4.5-t)*2,0) end
        end
    end
end)
hook.Add("DeathrunBeginPrep","ShaftClearParty",clearParty)
hook.Add("ShutDown","ShaftClearParty",clearParty)


