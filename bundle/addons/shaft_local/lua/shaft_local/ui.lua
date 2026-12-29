local models=include("shaft_local/catalog.lua")
local maps=include("shaft_local/maps.lua")
local accent=Color(94,130,158)
local light=Color(216,229,252)
local white=color_white
local function button(parent,text,action,dock)
    local b=vgui.Create(".CCButton",parent)
    b.Text=text
    b.Font="S_Regular_17"
    b:SetTall(36)
    b:Dock(dock or TOP)
    b:DockMargin(3,2,3,2)
    b.DoClick=action
    return b
end
local function frame(title,w,h)
    local f=vgui.Create(".CCFrame")
    f:SetSize(math.min(ScrW()-10,w),math.min(ScrH()-10,h))
    f:SetTitle(title)
    f:Center()
    f:MakePopup()
    return f
end
local function display(id)
    local name=string.StripExtension(string.GetFileFromFilename(models[id]))
    return string.Replace(name,"_"," ")
end
local function wear(id,ent)
    net.Start("ShaftWear")
    net.WriteUInt(id,16)
    net.WriteUInt(IsValid(ent) and ent:GetSkin() or 0,8)
    local count=IsValid(ent) and math.min(64,ent:GetNumBodyGroups()) or 0
    net.WriteUInt(count,7)
    for i=0,count-1 do net.WriteUInt(ent:GetBodygroup(i),8) end
    net.SendToServer()
end
local fav=util.JSONToTable(file.Read("shaft_favorites.json","DATA") or "{}") or {}
function ShaftCatalog(f,preview,content)
    local chosen
    local view=vgui.Create("DModelPanel",preview)
    view:Dock(FILL)
    view:SetFOV(36)
    local yaw,lift,zoom=-25,0,0
    local drag,x,y
    view.OnMousePressed=function(panel,key)
        drag=key x,y=gui.MousePos() panel:MouseCapture(true)
    end
    view.OnMouseReleased=function(panel) drag=nil panel:MouseCapture(false) end
    view.LayoutEntity=function(panel,ent)
        if drag then
            local mx,my=gui.MousePos()
            if drag==MOUSE_LEFT then
                yaw=yaw+(mx-x)*.6 lift=math.Clamp(lift+(my-y)*.09,-32,32)
            elseif drag==MOUSE_RIGHT then zoom=math.Clamp(zoom+(my-y)*.12,-15,35) end
            x,y=mx,my
        end
        if not ent.ShaftIdle then
            ent.ShaftIdle=true
            local seq=ShaftIdleSequence(ent)
            if seq then ent:ResetSequence(seq) end
        end
        panel:RunAnimation()
        ent:SetAngles(Angle(0,yaw,0))
        local lo,hi=ent:GetModelBounds()
        local height=math.Clamp(hi.z-lo.z,62,82)
        local z=lo.z+height*.79+lift
        local distance=height*1.14*math.max(1,panel:GetWide()/math.max(1,panel:GetTall()))+zoom
        panel:SetLookAt(Vector(0,0,z))
        panel:SetCamPos(Vector(distance,0,z))
    end
    local function choose(id)
        if not id then return end
        if IsValid(view.editor) then view.editor:Close() end
        chosen=id

        view:SetModel(ShaftModelPath(models[id]))
        if IsValid(view.Entity) then view.Entity:SetSkin(0) end
    end
    local edit=button(preview,"Бодигруппы и сеты",function()
        local ent=view.Entity
        if not IsValid(ent) then return end
        ShaftSetWindow(view,ent,chosen,wear)
    end,BOTTOM)
    local list=vgui.Create("DScrollPanel",content)
    list:Dock(FILL)
    local mode=1
    local star=Material("icon16/star.png")
    local function refresh()
        if not IsValid(list) then return end
        list:Clear()
        list:GetVBar():SetScroll(0)
        local grid=vgui.Create("DIconLayout",list)
        grid:Dock(TOP) grid:SetSpaceX(2) grid:SetSpaceY(1)
        local n=0
        local w=math.max(86,math.floor((f:GetWide()*3/7-36)/4))
        for i,path in ipairs(models) do
            local id=i
            local title=display(id)
            if (mode==1 or fav[path]) then
                n=n+1
                local tile=grid:Add("DButton")
                tile:SetSize(w,119) tile:SetText("")
                tile.Paint=function(b,x,y)
                    draw.RoundedBox(0,0,0,x,y,b:IsHovered() and Color(65,75,85) or Color(36,36,36))
                end
                local icon=vgui.Create("SpawnIcon",tile)
                icon:SetSize(w,w) icon:SetPos(0,math.floor((89-w)/2)) icon:SetModel(ShaftModelPath(path)) icon:SetMouseInputEnabled(false)
                tile.PaintOver=function(b,x,y)
                    ShaftShopCaption(b,x,y,title)
                    if fav[path] then
                        surface.SetMaterial(star) surface.SetDrawColor(255,255,255)
                        surface.DrawTexturedRect(5,5,16,16)
                    end
                end
                tile.DoClick=function()
                    choose(id)
                    local menu=DermaMenu()
                    menu:AddOption("Примерить",function() choose(id) end)
                    menu:AddOption("Надеть",function() if IsValid(view) then wear(id,view.Entity) end end)
                    menu:AddOption("Снять",function() wear(0) end)
                    menu:Open()
                end
            end
        end
        if n==0 then
            local empty=vgui.Create("DLabel",list)
            empty:Dock(TOP) empty:SetTall(40) empty:SetFont("S_Regular_17")
            empty:SetTextColor(color_white) empty:SetText("  Нет подходящих моделей")
        end
    end
    f.CatalogEdit=edit
    edit.Font="S_Light_20"
    f.FilterModels=function(which)
        mode=which

        refresh()
    end
    local observed=LocalPlayer():GetNWString("shaft_selected","")
    function f.SyncWorn()
        local p=LocalPlayer()
        observed=p:GetNWString("shaft_selected","")
        local id=table.KeyFromValue(models,observed)
        if id then
            if chosen~=id then choose(id) end
        else
            chosen=nil
            if not IsValid(view.Entity) or view.Entity:GetModel()~=p:GetModel() then view:SetModel(p:GetModel()) end
        end
        if IsValid(view.Entity) and view.Entity:GetModel()==p:GetModel() then
            view.Entity:SetSkin(p:GetSkin())
            for i=0,view.Entity:GetNumBodyGroups()-1 do view.Entity:SetBodygroup(i,p:GetBodygroup(i)) end
        end
    end
    local think=view.Think
    view.Think=function(self)
        if think then think(self) end
        if observed~=LocalPlayer():GetNWString("shaft_selected","") then f.SyncWorn() end
    end
    f.SyncWorn()
    f.Pick=choose
    f.ShaftView=view
end

concommand.Add("shaft_random",function()
    RunConsoleCommand("tts_shop")
    timer.Create("ShaftRoll",0.14,12,function()
        if not IsValid(m_pnlPointshop) or not m_pnlPointshop.Pick then timer.Remove("ShaftRoll") return end
        m_pnlPointshop.Pick(math.random(#models))
        surface.PlaySound("buttons/lightswitch2.wav")
    end)
end)
local nextCamera=0
local function camera()
    if RealTime()<nextCamera or gui.IsConsoleVisible() or gui.IsGameUIVisible() or LocalPlayer():IsTyping() then return end
    nextCamera=RealTime()+.35
    RunConsoleCommand("deathrun_toggle_thirdperson")
end
concommand.Add("shaft_camera",camera)
hook.Add("PlayerButtonDown","ShaftCamera",function(p,key)
    if p==LocalPlayer() and key==KEY_F3 and IsFirstTimePredicted() then camera() end
end)
hook.Add("PlayerBindPress","ShaftCamera",function(p,bind,pressed)
    if bind=="gm_showspare1" then
        if pressed then camera() end
        return true
    end
end)
local option=CreateClientConVar("shaft_tab","1",true,false)
local function window(title,buttons)
    local f=frame(title,470,math.min(#buttons*40+104,740))
    local head=vgui.Create(".CCPanel",f)
    head:Dock(TOP) head:SetTall(54)
    local avatar=vgui.Create("AvatarImage",head)
    avatar:SetSize(42,42) avatar:SetPos(6,6) avatar:SetPlayer(LocalPlayer(),64)
    head.PaintOver=function(_,w,h)
        local p=LocalPlayer()
        draw.SimpleText(p:Nick(),"S_Bold_17",58,6,white)
        draw.SimpleText(game.GetMap(),"S_Regular_15",58,29,light)
        draw.SimpleText(p:GetNWInt("shaft_points",0).." поинтов","S_Bold_17",w-12,31,light,2)
    end
    local list=vgui.Create("DScrollPanel",f)
    list:Dock(FILL)
    for _,item in ipairs(buttons) do
        local action=item[2]
        button(list,item[1],function() f:Close() action() end)
    end
    return f
end
local function run(name,arg)
    return function() if arg then RunConsoleCommand(name,arg) else RunConsoleCommand(name) end end
end
concommand.Add("shaft_maps",function() RunConsoleCommand("mapvote_list_maps") end)
local ranks={{0,"Новичок"},{5,"Боец"},{15,"Ловкач"},{30,"Финишёр"},{60,"Чемпион"},{100,"Ветеран"}}
local function rank(p)
    local wins=p:GetNWInt("shaft_wins",0)
    for i=#ranks,1,-1 do
        local r,nextRank=ranks[i],ranks[i+1]
        if wins>=r[1] then
            local pct=nextRank and 100*(wins-r[1])/(nextRank[1]-r[1]) or 100
            return r[2],string.format("%.2f%%",pct)
        end
    end
end
ShaftRank=rank
local tabBlur=Material("pp/blurscreen")

local function tabInfo(title,lines)
    local f=frame(title,480,50+40*#lines)
    for _,text in ipairs(lines) do
        local l=vgui.Create("DLabel",f) l:Dock(TOP) l:SetTall(40)
        l:SetText("   "..text) l:SetTextColor(white) l:SetFont("S_Regular_20")
    end
end
local function tabRanks()
    local lines={}
    for _,r in ipairs(ranks) do lines[#lines+1]=r[2].."    ·    побед от "..r[1] end
    tabInfo("Список рангов",lines)
end
local ruleTexts={
    "2.DR.1   Обходить ловушки с помощью багов или невидимых стен разрешается только при эффекте костей «Уменьшенная гравитация» (высокий прыжок).",
    "2.DR.2   Прожим кнопок за убийц запрещён.",
    "2.DR.3   Мониторинг запрещен",
    "2.DR.4   Запрещено тянуть раунд. Даже если есть оставшиеся живые игроки Вы обязаны проходить карту. На прохождении одной ловушки дано 30 секунд.",
    "2.DR.5   Кооперативная игра запрещена, убийца и раннер обязаны убивать друг друга.",
    "2.DR.6   Тимкилл независимо от вида убийства относят к нарушению игрового процесса, это также наказуемо.",
    "2.DR.7   Нарушение логики игрового режима, а так же помеха чьей-либо игре запрещены"
}
local rulesWindow
local function deathrunRules()
    if IsValid(rulesWindow) then rulesWindow:Remove() end
    local f=frame("Правила Deathrun   /   Архив Shaft.CC",710,540)
    rulesWindow=f
    local function pack(title,id)
        button(f,title,function() gui.OpenURL("https://steamcommunity.com/sharedfiles/filedetails/?id="..id) end,BOTTOM)
    end
    pack("Workshop   /   HD","2536703966")
    pack("Workshop   /   Стандарт","2536698778")
    local body=vgui.Create("DScrollPanel",f)
    body:Dock(FILL)
    for _,text in ipairs(ruleTexts) do
        local label=vgui.Create("DLabel",body)
        label:Dock(TOP) label:DockMargin(16,10,16,6)
        label:SetFont("S_Regular_17") label:SetTextColor(white)
        label:SetWrap(true) label:SetAutoStretchVertical(true) label:SetText(text)
    end
end
concommand.Add("shaft_rules",deathrunRules)
local function tabRules()
    tabInfo("Общие правила Shaft.CC",{
        "Относись с уважением к игрокам.",
        "Багоюз запрещён.",
        "Фонящий микрофон — гаг.",
        "Писклявый голос — гаг.",
        "Флуд в чат или микрофон — мут или гаг."})
end
hook.Add("TTS::Load","ShaftLocalRows",function(panel)
    local f=panel.Frame
    f.Paint=function(s,w,h)
        local x,y=s:LocalToScreen(0,0)
        surface.SetDrawColor(255,255,255)
        surface.SetMaterial(tabBlur)
        for i=1,3 do
            tabBlur:SetFloat("$blur",i*2.5)
            tabBlur:Recompute()
            render.UpdateScreenEffectTexture()
            surface.DrawTexturedRect(-x,-y,ScrW(),ScrH())
        end
        surface.SetDrawColor(30,30,30,140) surface.DrawRect(0,0,w,h)
        draw.SimpleText("Deathrun","S_Bold_20",10,2,white)
    end
    local function side(text,callback,bottom)
        local b=panel:AddPanel({Text=text,Font="S_Light_20",type=bottom and "DownSidebar" or "Sidebar"})
        b.DoClick=callback
        return b
    end
    local scroll=panel.ContentPanel
    local signature
    local actionsOpen=false
    local function actions()
        actionsOpen=not actionsOpen
        signature=nil
        scroll:Clear()
        if not actionsOpen then return end
        local function group(text)
            local head=vgui.Create("DLabel",scroll)
            head:Dock(TOP) head:SetTall(30) head:SetText("   "..text)
            head:SetTextColor(white) head:SetFont("S_Bold_20")
            head.Paint=function(_,w,h) surface.SetDrawColor(35,35,35,200) surface.DrawRect(0,0,w,h) end
        end
        local function setting(text,id,invert)
            local cv=GetConVar(id)
            if not cv then return end
            local b=button(scroll,"",function() RunConsoleCommand(id,cv:GetBool() and "0" or "1") end)
            b.Paint=function(s,w,h)
                local on=cv:GetBool()~= (invert==true)
                surface.SetDrawColor(255,255,255,s:IsHovered() and 28 or 8) surface.DrawRect(0,0,w,h)
                draw.SimpleText(text,"S_Light_20",12,h/2,white,0,1)
                draw.SimpleText(on and "ВКЛ" or "ВЫКЛ","S_Bold_17",w-14,h/2,on and Color(127,219,172) or Color(195,195,195),2,1)
            end
        end
        group(LocalPlayer():Nick().."    /    "..LocalPlayer():GetNWInt("shaft_points",0).." поинтов")
        setting("Вид от третьего лица","deathrun_thirdperson_enabled")
        setting("Руки модели","shaft_model_hands")
        setting("Белый стиль HUD","shaft_hud_light")
        setting("Автопрыжок","deathrun_autojump")
        setting("Показывать зоны карты","deathrun_zones_visibility")
        setting("Слушать бумбоксы","shaft_radio_listen")
        setting("Слышать только свой бумбокс","tts_avoid_boombox_play_self_only")
        group("Персонализация")
        local gender=button(scroll,"",function()
            RunConsoleCommand("shaft_gender",LocalPlayer():GetNWBool("shaft_woman",false) and "0" or "1")
        end)
        gender.Paint=function(s,w,h)
            surface.SetDrawColor(255,255,255,s:IsHovered() and 28 or 8) surface.DrawRect(0,0,w,h)
            draw.SimpleText("Пол","S_Light_20",12,h/2,white,0,1)
            draw.SimpleText(LocalPlayer():GetNWBool("shaft_woman",false) and "Женский" or "Мужской","S_Bold_17",w-14,h/2,white,2,1)
        end
        if LocalPlayer():GetNWBool("shaft_premium") then
            group("Установка тега для игрового чата")
            ShaftTagSelector(scroll)
            button(scroll,"Свой тег и цвета",run("shaft_customtag"))
            button(scroll,"Статус игрока",run("shaft_status"))
        end
        button(scroll,"Настройки прицела",function() RunConsoleCommand("shaft_july_crosshair","0") RunConsoleCommand("deathrun_open_crosshair_creator") end)
    end
    side("Мои действия",actions)
    side("Список рангов",tabRanks)
    side("Правила Deathrun",deathrunRules)
    side("Общие правила Shaft.CC",tabRules)
    local spec=GetConVar("deathrun_spectate_only")
    local toggle=side("",function() RunConsoleCommand("deathrun_spectate_only",spec:GetBool() and "0" or "1") end,true)
    toggle.Paint=function(s,w,h)
        local watching=spec:GetBool()
        local c=watching and Color(57,138,200) or Color(200,72,47)
        surface.SetDrawColor(c.r,c.g,c.b,s:IsHovered() and 215 or 145) surface.DrawRect(0,0,w,h)
        draw.SimpleText(watching and "В игроки" or "В наблюдатели","S_Light_20",w/2,h/2,white,1,1)
    end
    local teams={{"Убийца",Color(242,108,79)},{"Раннер",Color(57,138,200)},{"Spectator",Color(190,195,200)}}
    local function populate()
        if actionsOpen then return end
        local players=player.GetAll()
        local keys={}
        for _,p in ipairs(players) do keys[#keys+1]=p:EntIndex().."/"..p:Team() end
        local current=table.concat(keys,",")
        if signature==current then return end
        signature=current
        scroll:Clear()
        local z=0
        for i,group in ipairs(teams) do
            local label,col=group[1],group[2]
            local title=vgui.Create("DPanel",scroll)
            z=z+1 title:SetZPos(z) title:Dock(TOP) title:SetTall(30)
            title.Paint=function(_,w,h)
                surface.SetDrawColor(35,35,35,200) surface.DrawRect(0,0,w,h)
                draw.SimpleText(label,"S_Bold_20",w/2,h/2,col,1,1)
            end
            for _,v in ipairs(players) do
                local p=v
                local idx=p:Team()==TEAM_DEATH and 1 or p:Team()==TEAM_RUNNER and 2 or 3
                if idx==i then
                    local row=panel:AddPanel({type="ply",parent=scroll,ply=p,Text="",tall=40})
                    z=z+1 row:SetZPos(z) row:Dock(TOP)
                    local avatar=vgui.Create("AvatarImage",row)
                    avatar:SetPos(0,0) avatar:SetSize(40,40) avatar:SetPlayer(p,64) avatar:SetMouseInputEnabled(false)
                    row.PaintOver=function(s,w,h)
                        if not IsValid(p) then return end
                        local title,progress=rank(p)
                        local parts=ShaftTagParts(p)
                        if not parts then parts=ShaftStatusParts(p,p:GetNWString("shaft_status",""),Color(243,195,70)) end
                        local x,y=s:LocalToScreen(0,0)
                        render.SetScissorRect(x+43,y,x+w-175,y+h,true)
                        draw.SimpleText(p:Nick(),"S_Light_20",50,0,white)
                        if not p:GetNWBool("shaft_mute") and not p:GetNWBool("ulx_muted") and not ShaftTextMuted(p) then ShaftDrawParts(parts,"S_Regular_17",50,19,0) end
                        render.SetScissorRect(0,0,0,0,false)
                        draw.SimpleText(title,"S_Light_15",w-100,3,white,1)
                        draw.SimpleText(progress,"S_Light_15",w-100,19,Color(197,201,206),1)
                        if s:IsHovered() or p:IsMuted() then
                            draw.SimpleText(p:IsMuted() and "Мут" or p:Ping().." мс","S_Regular_15",w-32,20,white,2,1)
                        end
                    end
                    if p~=LocalPlayer() and not p:IsBot() then
                        -- Murder cl_scoreboard_param.lua: text and voice are independent.
                        local function control(text)
                            local b=vgui.Create("DButton",row)
                            b:SetText("") b:SetWide(10) b:Dock(RIGHT)
                            local function muted()
                                if text then return ShaftTextMuted(p) end
                                return p:IsMuted()
                            end
                            b.Paint=function(_,w,h)
                                if not IsValid(p) then return end
                                surface.SetDrawColor(muted() and Color(232,12,41) or Color(24,123,41))
                                surface.DrawRect(0,0,w,h)
                            end
                            b.DoClick=function()
                                if not IsValid(p) then return end
                                local mute=not muted()
                                local msg
                                if text then
                                    cookie.Set("shaft_mute_text_"..p:SteamID64(),mute and "1" or "0")
                                    msg=mute and "Вы персонально отключили текстовый чат для " or "Вы персонально включили текстовый чат для "
                                else
                                    p:SetMuted(mute)
                                    msg=mute and "Вы персонально отключили голосовой чат для " or "Вы персонально включили голосовой чат для "
                                end
                                ShaftNotes:AddNote(msg..p:Nick(),NOTIFY_HINT,3)
                            end
                            return b
                        end
                        local voice=control(false)
                        control(true)
                        row.DoClick=voice.DoClick
                    end
                end
            end
        end
    end
    populate()
    local update=0
    f.Think=function()
        if RealTime()>update then update=RealTime()+0.35 populate() end
    end
    gui.EnableScreenClicker(true)
    f.OnRemove=function() gui.EnableScreenClicker(false) end
end)
hook.Add("InitPostEntity","ShaftLocalHUD",function()
    if not cookie.GetString("shaft_tab_2022",nil) then
        RunConsoleCommand("shaft_tab","1")
        cookie.Set("shaft_tab_2022","1")
    end
end)

-- Shaft local profile, pointshop and opt-in global chat
local function profile()
    local p=LocalPlayer()
    local function value(k) return p:GetNWInt("shaft_"..k,0) end
    local f=frame("Shaft.CC   /   Профиль и поинтшоп",590,245)
    local head=vgui.Create("DPanel",f)
    head:Dock(TOP)
    head:SetTall(118)
    head.Paint=function(_,w,h)
        draw.RoundedBox(0,0,0,w,h,Color(35,35,35,230))
        draw.RoundedBox(0,0,0,w,40,Color(95,133,197))
        draw.SimpleText(p:Nick(),"S_Bold_20",14,12,white)
        draw.SimpleText(value("points").." поинтов","S_Bold_20",w-14,12,light,2)
        draw.SimpleText("Победы   "..value("wins").."     Финиши   "..value("finishes").."     Время   "..value("minutes").." мин","S_Regular_17",14,48,white)
        draw.SimpleText("Устранения   "..value("kills").."     Смерти   "..value("deaths"),"S_Regular_17",14,78,light)
    end
    if LocalPlayer():GetNWBool("shaft_premium") then button(f,"Теги в чате",function() f:Close() RunConsoleCommand("shaft_tags") end,BOTTOM) end
    local sc=vgui.Create("DScrollPanel",f)
    sc:Dock(FILL)
    button(sc,"Модели и избранное",function() f:Close() RunConsoleCommand("tts_shop") end)
end
concommand.Add("shaft_profile",profile)
local chatBox
local function chatRequest(body)
    net.Start("ShaftChat")
    net.WriteBool(body~=nil)
    if body then net.WriteString(body) end
    net.SendToServer()
end
net.Receive("ShaftChat",function()
    local raw=net.ReadString()
    if not IsValid(chatBox) or chatBox.last==raw then return end
    chatBox.last=raw
    local area=chatBox.area
    area:SetText("")
    for _,line in ipairs(util.JSONToTable(raw) or {}) do
        area:InsertColorChange(164,202,230,255)
        area:AppendText(os.date("%H:%M",line.time).."   "..line.name.."\n")
        area:InsertColorChange(248,250,255,255)
        area:AppendText(line.body.."\n\n")
    end
    area:GotoTextEnd()
end)
local function openChat()
    if IsValid(chatBox) then chatBox:Close() return end
    chatBox=frame("Общий чат   /   Сервер и локальный сайт",620,500)
    local row=vgui.Create("DPanel",chatBox)
    row:SetTall(42)
    row:Dock(BOTTOM)
    local inputBox=vgui.Create("DTextEntry",row)
    inputBox:Dock(FILL)
    inputBox:SetPlaceholderText("Сообщение для общего чата")
    inputBox:SetFont("S_Regular_17")
    local function send()
        local msg=string.Trim(inputBox:GetValue())
        if #msg==0 then return end
        if #msg>480 then ShaftNotes:AddNote("Сократите сообщение до 480 байт",1,3) return end
        if (chatBox.nextSend or 0)>RealTime() then return end
        chatBox.nextSend=RealTime()+1.1
        chatRequest(msg)
        inputBox:SetText("")
        inputBox:RequestFocus()
    end
    inputBox.OnEnter=send
    button(row,"Отправить",send,RIGHT):SetWide(125)
    local area=vgui.Create("RichText",chatBox)
    area:Dock(FILL)
    area.PerformLayout=function(s) s:SetFontInternal("S_Regular_17") end
    chatBox.area=area
    inputBox:RequestFocus()
    chatRequest()
    timer.Create("ShaftChatRead",2,0,function()
        if not IsValid(chatBox) then timer.Remove("ShaftChatRead") return end
        chatRequest()
    end)
end
concommand.Add("shaft_chat",openChat)
hook.Add("PlayerButtonDown","ShaftChatKey",function(p,key)
    if p==LocalPlayer() and key==KEY_P and IsFirstTimePredicted() and not gui.IsGameUIVisible() and not IsValid(vgui.GetKeyboardFocus()) and not p:IsTyping() then openChat() end
end)
