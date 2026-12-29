local function validText(t,limit)
    return #t<=128 and not t:find("%c") and (utf8.len(t) or 999)<=limit
end
if SERVER then
    util.AddNetworkString("ShaftStyle")
    local function store(p,k,v)
        p:SetPData(k,v)
        p:SetNWString(k,v)
    end
    local function selectTag(p,id)
        if id~="" and (id~="private.local" or p:GetNWString("shaft_tag1","")..p:GetNWString("shaft_tag2","")=="") then return end
        store(p,"tag_id",id)
    end
    concommand.Add("shaft_select_tag",function(p,_,args)
        if not IsValid(p) or not p.ShaftProfile or (p.ShaftPremiumUntil or 0)<=os.time() or (p.NextTag or 0)>CurTime() then return end
        p.NextTag=CurTime()+0.3
        local id=args[1]=="none" and "" or args[1]
        if p:GetNWString("tag_id","")==id then return end
        selectTag(p,id)
        if p:GetNWString("tag_id","")==id then ShaftNotify(p,"Тег обновлен",0,3) end
    end)
    function ShaftRefreshStyle(p,enabled)
        p:SetNWBool("shaft_premium",enabled)
        for _,k in ipairs({"shaft_tag1","shaft_tag2","shaft_tag_rgb","shaft_status","shaft_status_rgb"}) do
            p:SetNWString(k,enabled and p:GetPData(k,"") or "")
        end
        local has=p:GetNWString("shaft_tag1","")..p:GetNWString("shaft_tag2","")~=""
        p:SetNWString("tag_id",has and p:GetPData("tag_id","private.local") or "")
    end
    net.Receive("ShaftStyle",function(bits,p)
        if bits>2700 or not p.ShaftProfile or (p.ShaftPremiumUntil or 0)<=os.time() or (p.NextStyle or 0)>CurTime() then return end
        p.NextStyle=CurTime()+0.4
        local tag=net.ReadBool()
        local a,b,rgb=net.ReadString(),net.ReadString(),net.ReadString()
        if #rgb~=(tag and 36 or 12) or not rgb:match("^%x+$") then return end
        if not validText(a,tag and 6 or 48) or not validText(b,tag and 6 or 0) then return end
        if tag and (utf8.len(a)+utf8.len(b)>6 or (a..b):find("[%[%]]")) then return end
        if string.Trim(a..b)=="" then a,b="",""
        elseif p:GetNWBool("shaft_mute") or p:GetNWBool("ulx_muted") then return end
        if tag then
            store(p,"shaft_tag1",a) store(p,"shaft_tag2",b) store(p,"shaft_tag_rgb",rgb)
            selectTag(p,a..b~="" and "private.local" or "")
        else
            store(p,"shaft_status",a) store(p,"shaft_status_rgb",rgb)
        end
        if a..b~="" then
            net.Start("ShaftStyle") net.WriteBool(tag) net.Send(p)
        end
    end)
    return
end

net.Receive("ShaftStyle",function()
    chat.AddText(Color(100,255,100),net.ReadBool() and "Тег установлен" or "Статус установлен")
end)
local function canStyle()
    if LocalPlayer():GetNWBool("shaft_premium") then return true end
    return false
end
function ShaftTagSelector(parent)
    if not canStyle() then return end
    local p=LocalPlayer()
    local box=vgui.Create("DComboBox",parent)
    box:Dock(TOP) box:DockMargin(5,5,5,5) box:SetTall(30)
    box:SetSortItems(false)
    local function refresh()
        local owned=p:GetNWString("shaft_tag1","")..p:GetNWString("shaft_tag2","")
        local active=p:GetNWString("tag_id","")
        if box.current==active and box.owned==owned then return end
        box.current,box.owned=active,owned
        box:Clear()
        box:AddChoice("Без тега","none",active=="")
        if owned~="" then box:AddChoice("(private) "..owned,"private.local",active=="private.local") end
    end
    refresh()
    box.OnSelect=function(_,_,_,id)
        if (id=="none" and "" or id)~=box.current then RunConsoleCommand("shaft_select_tag",id) end
    end
    local old=box.Think
    box.Think=function(self) if old then old(self) end refresh() end
end
concommand.Add("shaft_tags",function()
    if not canStyle() then return end
    local f=vgui.Create(".CCFrame")
    f:SetSize(math.min(410,ScrW()-10),125)
    f:SetTitle("Установка тега для игрового чата") f:Center() f:MakePopup()
    ShaftTagSelector(f)
    local custom=vgui.Create(".CCButton",f)
    custom:Dock(TOP) custom:SetTall(40) custom.Font="S_Regular_17" custom.Text="Свой тег и цвета"
    custom.DoClick=function() f:Close() RunConsoleCommand("shaft_customtag") end
end)

-- Shaft Economy/Tag.php interpolates each text segment independently.
local function palette(rgb,tag)
    local n=tag and 6 or 2
    if #rgb~=6*n or not rgb:match("^%x+$") then rgb=tag and "F9BB4BF25493A2D8FF559AFFEEEEEEEEEEEE" or "285582702370" end
    local colors={}
    for i=1,n do
        local j=i*6-5
        colors[i]=Color(tonumber(rgb:sub(j,j+1),16),tonumber(rgb:sub(j+2,j+3),16),tonumber(rgb:sub(j+4,j+5),16))
    end
    return colors
end
local function gradient(out,text,a,b)
    if text=="" then return end
    local n=utf8.len(text) or 0
    if n<=1 or (a.r==b.r and a.g==b.g and a.b==b.b) then
        out[#out+1]=a out[#out+1]=text return
    end
    local i=0
    for _,code in utf8.codes(text) do
        local t=i/(n-1)
        out[#out+1]=Color(math.Round(Lerp(t,a.r,b.r)),math.Round(Lerp(t,a.g,b.g)),math.Round(Lerp(t,a.b,b.b)))
        out[#out+1]=utf8.char(code)
        i=i+1
    end
end
local function parts(a,b,c,tag)
    local out={}
    if tag then out={c[5],"["} end
    gradient(out,a,c[1],c[2])
    if tag then
        gradient(out,b,c[3],c[4])
        out[#out+1]=c[6] out[#out+1]="]"
    end
    return out
end
function ShaftTagParts(p)
    if p:GetNWString("tag_id","")~="private.local" then return end
    local a,b=p:GetNWString("shaft_tag1",""),p:GetNWString("shaft_tag2","")
    if a..b~="" then return parts(a,b,palette(p:GetNWString("shaft_tag_rgb",""),true),true) end
end
function ShaftStatusParts(p,text,fallback)
    local rgb=p:GetNWString("shaft_status_rgb","")
    if rgb=="" then return {fallback,text} end
    return parts(text,"",palette(rgb,false),false)
end
function ShaftDrawParts(data,font,x,y,align)
    for i=1,#data,2 do
        local w=draw.SimpleText(data[i+1],font,x,y,data[i],0,align)
        x=x+w
    end
end
function ShaftTextMuted(p)
    return cookie.GetNumber("shaft_mute_text_"..p:SteamID64(),0)==1
end
hook.Add("OnPlayerChat","Shaft.Tags",function(p,msg,teamOnly,dead)
    if IsValid(p) and ShaftTextMuted(p) then return true end
    if not IsValid(p) or p:GetNWBool("shaft_mute") or p:GetNWBool("ulx_muted") then return end
    local tag=ShaftTagParts(p)
    if not tag then return end
    local out={}
    if dead then out={Color(255,30,40),"*DEAD* "} end
    if teamOnly then out[#out+1]=Color(30,160,40) out[#out+1]="(TEAM) " end
    for _,part in ipairs(tag) do out[#out+1]=part end
    out[#out+1]=" " out[#out+1]=p out[#out+1]=color_white out[#out+1]=": "..string.Trim(msg)
    chat.AddText(unpack(out))
    return true
end)

local function editor(tag)
    if not canStyle() then return end
    local p=LocalPlayer()
    local colors=palette(p:GetNWString(tag and "shaft_tag_rgb" or "shaft_status_rgb",""),tag)
    local frame=vgui.Create(".CCFrame")
    frame:SetTitle(tag and "Установка тега" or "Статус игрока")
    frame:SetSize(math.min(500,ScrW()-12),math.min(440,ScrH()-12))
    frame:Center() frame:MakePopup()
    local width=frame:GetWide()-24
    local function entry(x,w,key,hint)
        local e=vgui.Create("DTextEntry",frame)
        e:SetPos(x,38) e:SetSize(w,30) e:SetFont("S_Regular_17")
        e:SetValue(p:GetNWString(key,"")) e:SetPlaceholderText(hint) e:SetUpdateOnType(true)
        return e
    end
    local a=entry(12,tag and width/2-3 or width,tag and "shaft_tag1" or "shaft_status",tag and "Первая часть" or "До 48 символов")
    local b=tag and entry(15+width/2,width/2-3,"shaft_tag2","Вторая часть") or nil
    local submitted=false
    local function validation(text)
        if string.Trim(text)=="" then return "Поле не может быть пустым" end
        if not validText(text,tag and 6 or 48) then
            return tag and "Максимум 6 символов на обе части" or "Сократите статус"
        end
        if tag and text:find("[%[%]]") then return "Скобки добавляются автоматически" end
    end
    local preview=vgui.Create("DPanel",frame)
    preview:SetPos(12,75) preview:SetSize(width,42)
    preview.Paint=function(_,w,h)
        surface.SetDrawColor(tag and Color(26,26,26) or Color(232,232,232)) surface.DrawRect(0,0,w,h)
        local s,t=a:GetValue(),b and b:GetValue() or ""
        local err=validation(s..t)
        if not submitted and string.Trim(s..t)=="" then
            draw.SimpleText(tag and "До 6 символов на обе части" or "Предпросмотр","S_Regular_17",8,h/2,Color(140,140,140),0,1)
        elseif err then
            draw.SimpleText(err,"S_Regular_17",8,h/2,Color(221,77,66),0,1)
        else ShaftDrawParts(parts(s,t,colors,tag),"S_Regular_17",8,h/2,1) end
    end
    local active=1
    local mixer=vgui.Create("DColorMixer",frame)
    mixer:SetPos(12,168) mixer:SetSize(width,frame:GetTall()-265)
    mixer:SetPalette(false) mixer:SetAlphaBar(false) mixer:SetWangs(false)
    mixer:SetColor(colors[1])
    mixer.ValueChanged=function(_,col) colors[active]=Color(col.r,col.g,col.b) end
    local names=tag and {"1 от","1 до","2 от","2 до","[","]"} or {"Начало","Конец"}
    for i,name in ipairs(names) do
        local idx=i
        local sw=vgui.Create("DButton",frame)
        sw:SetPos(12+(i-1)*width/#names,124) sw:SetSize(width/#names-2,36) sw:SetText("")
        sw.Paint=function(_,w,h)
            local c=colors[idx]
            surface.SetDrawColor(c) surface.DrawRect(0,0,w,h)
            draw.SimpleText(name,"S_Regular_17",w/2,h/2,c.r*0.3+c.g*0.59+c.b*0.11>145 and color_black or color_white,1,1)
            if active==idx then surface.SetDrawColor(255,255,255) surface.DrawOutlinedRect(0,0,w,h,2) end
        end
        sw.DoClick=function() active=idx mixer:SetColor(colors[idx]) end
    end
    local function action(text,x,y,w,fn)
        local btn=vgui.Create(".CCButton",frame)
        btn:SetPos(x,frame:GetTall()-y) btn:SetSize(w,36) btn.Text=text btn.Font="S_Regular_17" btn.DoClick=fn
    end
    action("Один цвет для всего текста",12,87,width,function()
        local c=colors[active]
        for i=1,tag and 4 or 2 do colors[i]=c end
    end)
    local function save(clear)
        local s=clear and "" or a:GetValue()
        local t=not clear and b and b:GetValue() or ""
        if not clear and validation(s..t) then
            submitted=true
            a:RequestFocus()
            return
        end
        local rgb=""
        for _,c in ipairs(colors) do rgb=rgb..string.format("%02x%02x%02x",c.r,c.g,c.b) end
        net.Start("ShaftStyle") net.WriteBool(tag) net.WriteString(s) net.WriteString(t) net.WriteString(rgb) net.SendToServer()
        frame:Close()
    end
    action("Удалить",12,45,width/2-3,function() save(true) end)
    action("Сохранить",15+width/2,45,width/2-3,function() save(false) end)
    a:RequestFocus()
end
concommand.Add("shaft_customtag",function() editor(true) end)
concommand.Add("shaft_status",function() editor(false) end)
