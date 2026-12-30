local M=ShaftMarket
local S,F,body,tab,preview,last,buttons,balance
local white=color_white
local blue=Color(155,211,246)
local gold=Color(255,206,126)
local render,show
local chooser,detail,selected
local function send(op,d)
    d=d or {} d.op=op
    net.Start("ShaftMarketRequest") net.WriteString(util.TableToJSON(d)) net.SendToServer()
end
ShaftShopRequest=send
local function btn(parent,text,action,w)
    local b=vgui.Create(".CCButton",parent)
    b:Dock(w and LEFT or TOP) b:DockMargin(3,2,3,2)
    b:SetTall(38) if w then b:SetWide(w) end
    b.Text=text b.Font="S_Regular_17" b.DoClick=action
    return b
end
local function line(text,color,h,where)
    local l=vgui.Create("DLabel",where or body)
    l:Dock(TOP) l:DockMargin(12,2,6,2) l:SetTall(h or 30)
    l:SetTextColor(color or white) l:SetFont("S_Regular_17") l:SetText(text)
    return l
end
local function row(h)
    local r=vgui.Create("DPanel",body)
    r:Dock(TOP) r:SetTall(h or 54) r:DockMargin(4,2,4,2)
    r.Paint=function(_,w,t) draw.RoundedBox(3,0,0,w,t,Color(255,255,255,12)) end
    return r
end
local function ask(text,yes)
    Derma_Query(text,"Shaft.CC","Подтвердить",yes,"Отмена")
end
local function amount(title,hint,n,cb)
    Derma_StringRequest(title,hint,tostring(n),function(val)
        if not val:match("^%d+$") or not tonumber(val) then ShaftNotes:AddNote("Введите целое число",1,3) return end
        cb(tonumber(val))
    end,"Далее","Отмена")
end
local function title(g) return M.items[tonumber(g.kind)][1].."  #"..g.id end
local function model(panel,k)
    panel:SetModel(M.model(tonumber(k)))
    local ent=panel.Entity
    if not IsValid(ent) then return end
    local a,b=ent:GetRenderBounds()
    local center=(a+b)/2
    local size=math.max(6,(b-a):Length())
    panel:SetFOV(40) panel:SetLookAt(center) panel:SetCamPos(center+Vector(size*1.4,size*0.4,size*0.32))
    panel.LayoutEntity=function(_,e) e:SetAngles(Angle(0,15,0)) end
end
local function icon(r,k)
    local v=vgui.Create("DModelPanel",r)
    v:Dock(LEFT) v:SetWide(66) model(v,k) return v
end
local function cases()
    line("Кейс аксессуаров     /     Кейсы: "..S.bag.box.."     Ключи: "..S.bag.key,blue,38)
    local r=row(66)
    btn(r,"Кейс   ·   8",function() ask("Купить кейс за 8 поинтов?",function() send("buy",{kind="box"}) end) end,135)
    btn(r,"Ключ   ·   4",function() ask("Купить ключ за 4 поинта?",function() send("buy",{kind="key"}) end) end,135)
    local open=btn(r,"Открыть кейс",function() ask("Потратить 1 кейс и 1 ключ?",function() send("open") end) end,166)
    open:SetDisabled(tonumber(S.bag.box)<1 or tonumber(S.bag.key)<1)
    preview=vgui.Create("DModelPanel",body)
    preview:Dock(TOP) preview:SetTall(128)
    model(preview,last and last.kind or 1)
    local info=line(last and ("Выпало: "..title(last)) or "Нажмите на предмет для просмотра",gold)
    line("Что может выпасть   ·   шанс одного открытия",blue)
    for i=1,#M.items,2 do
        local pair=row(49)
        for n=i,i+1 do
            local k=n
            btn(pair,M.items[k][1].."   "..M.items[k][3].."%",function()
                model(preview,k) info:SetText(M.items[k][1])
            end,math.floor((F:GetWide()-264)/2))
        end
    end
end
local function forSale(g)
    amount("Выставить на аукцион",title(g).."  ·  начальная цена в поинтах",10,function(cost)
        local function post(seconds)
            ask("Выставить "..title(g).." за "..cost.." поинтов на "..(seconds/60).." мин?",function()
                send("list",{item=g.id,price=cost,duration=seconds})
            end)
        end
        Derma_Query("Срок торгов","Аукцион","5 минут",function() post(300) end,"1 час",function() post(3600) end,"Сутки",function() post(86400) end,"Отмена")
    end)
end
local function inventory()
    line("Инвентарь   /   "..#S.items,blue,40)
    if #S.items==0 then line("Откройте кейс или сделайте ставку на аукционе.") end
    for _,v in ipairs(S.items) do
        local g=v
        local r=row(70) icon(r,g.kind)
        btn(r,title(g),function() end,205)
        local on=tonumber(g.worn)==1
        btn(r,on and "Снять" or "Надеть",function() send("wear",{item=on and 0 or g.id}) end,100)
        btn(r,"На аукцион",function() forSale(g) end,134)
    end
    line("История операций",blue)
    for _,e in ipairs(S.events) do line(os.date("%H:%M",tonumber(e.stamp)).."   "..e.note) end
end
local function auction()
    line("Аукцион   /   "..#S.lots.." лотов",blue,36)
    line("Ставка резервируется до перебития или окончания торгов.")
    btn(body,"Обновить лоты",function() send("state") end)
    if #S.lots==0 then line("Нет лотов. Выставить предмет можно из инвентаря.",gold) end
    for _,v in ipairs(S.lots) do
        local l=v
        local min=tonumber(l.price)+(l.buyer=="" and 0 or 1)
        line("№"..l.id.."   "..l.nick.."   /   до "..os.date("%d.%m %H:%M:%S",tonumber(l.expires)),blue)
        local r=row(66) icon(r,l.kind)
        btn(r,title({kind=l.kind,id=l.good}),function() end,198)
        btn(r,l.price.." п.",function() end,85)
        if l.seller==S.uid then
            if l.buyer=="" then btn(r,"Снять лот",function() ask("Вернуть предмет?",function() send("withdraw",{id=l.id}) end) end,140)
            else btn(r,"Есть ставка",function() end,140):SetDisabled(true) end
        elseif l.buyer==S.uid then btn(r,"Вы лидируете",function() end,140):SetDisabled(true)
        else btn(r,"Ставка",function()
            amount("Ставка №"..l.id,"Минимум "..min.." поинтов",min,function(n)
                ask("Зарезервировать "..n.." поинтов?",function() send("bid",{id=l.id,price=n}) end)
            end)
        end,140) end
    end
end
local function trades()
    local t=S.trade
    if not t then
        line("Предложить обмен",blue)
        local count=0
        for _,v in ipairs(S.players) do
            local p=v
            if p.id~=S.uid then count=count+1 btn(body,p.name,function() send("invite",{who=p.id}) end) end
        end
        if count==0 then line("Для обмена нужен второй игрок на сервере.",gold) end
        return
    end
    line("Обмен   /   "..t.peer,blue)
    local function request(op,data)
        data=data or {} data.id=t.id data.rev=t.rev send(op,data)
    end
    btn(body,"Отменить обмен",function() request("cancel") end)
    if not t.active then
        if t.incoming then btn(body,"Принять предложение",function() request("accept") end)
        else line("Ожидание ответа…") end
        return
    end
    local offers=row(232)
    local function summary(name,x,side)
        local pane=vgui.Create("DScrollPanel",offers)
        pane:Dock(side) pane:SetWide(math.floor((F:GetWide()-242)/2))
        pane:DockMargin(2,0,2,0)
        line(name.."  ·  "..x.points.." п.",white,28,pane)
        line(x.ready and "Подтверждено" or "Ожидание",x.ready and Color(130,218,167) or gold,24,pane)
        for _,g in ipairs(x.goods) do
            local item=vgui.Create("DPanel",pane)
            item:Dock(TOP) item:SetTall(52) item.Paint=function() end
            icon(item,g.kind)
            line(title(g),white,42,item)
        end
        if #x.goods==0 then line("Нет предметов",blue,36,pane) end
    end
    summary("Вы отдаёте",t.mine,LEFT) summary("Вы получаете",t.theirs,FILL)
    btn(body,"Изменить сумму",function()
        amount("Обмен","Поинты к передаче",t.mine.points,function(n) request("offer",{items=t.mine.items,points=n}) end)
    end)
    btn(body,t.mine.ready and "Вы подтвердили" or "Подтвердить обмен",function()
        ask("Передать предметы и поинты на показанных условиях?",function() request("ready") end)
    end):SetDisabled(t.mine.ready==true)
    btn(body,"Сообщение участнику",function()
        Derma_StringRequest("Обмен","Текст","",function(text) request("say",{text=text}) end)
    end)
    for _,s in ipairs(t.chat) do line(s) end
    line("Предметы для обмена   ·   до 8",gold)
    for _,v in ipairs(S.items) do
        local g=v
        local id=tonumber(g.id)
        local has=table.HasValue(t.mine.items,id)
        btn(body,(has and "−   " or "+   ")..title(g),function()
            local ids=table.Copy(t.mine.items)
            if has then table.RemoveByValue(ids,id) else table.insert(ids,id) end
            request("offer",{items=ids,points=t.mine.points})
        end)
    end
end
local function administration()
    if not S.admin then line("Требуется доступ владельца") return end
    local function command(cmd,p,value)
        local label=M.admin[cmd].."   "..(p and p.name or "").."   "..tostring(value or "")
        ask(label.."?",function() send("admin",{cmd=cmd,who=p and p.id,value=value}) end)
    end
    line("Управление сервером",blue)
    btn(body,"Объявление",function()
        Derma_StringRequest("Объявление","Текст сообщения","",function(text) command("announce",nil,text) end)
    end)
    btn(body,"Сменить карту",function()
        local menu=DermaMenu()
        for _,name in ipairs(include("shaft_local/maps.lua")) do
            local map=name
            menu:AddOption(map,function() command("map",nil,map) end)
        end
        menu:Open()
    end)
    line("Игроки   ·   нажмите для действий",blue)
    for _,v in ipairs(S.players) do
        local p=v
        btn(body,p.name.."   /   "..p.hp.." HP   ·   "..p.ping.." мс",function()
            local menu=DermaMenu()
            for _,k in ipairs({"heal","respawn","freeze","unfreeze","bring","goto_player","mute","unmute","gag","ungag","kick","ban"}) do
                local cmd=k
                menu:AddOption(M.admin[cmd],function()
                    command(cmd,p)
                end)
            end
            menu:Open()
        end)
    end
    for _,v in ipairs(S.bans or {}) do
        local p={name=v.nick,id=v.uid}
        btn(body,"Снять бан   /   "..p.name,function() command("unban",p) end)
    end
    line("Журнал действий",gold)
    for _,e in ipairs(S.audit) do line(os.date("%d.%m %H:%M",tonumber(e.stamp)).."   "..e.note) end
end
local pages={cases,inventory,trades,auction,administration}
local names={"Аксессуары","Инвентарь","Обмен","Аукцион","Админка"}
render=function()
    if not IsValid(F) or not S then return end
    if tab==5 and not S.admin then tab=1 end
    balance:SetText(S.points.." поинтов")
    for i,b in ipairs(buttons) do b.Active=i==tab end
    buttons[5]:SetVisible(S.admin)
    buttons[3].Text=S.trade and "Обмен  •" or "Обмен"
    local pos=IsValid(body) and body:GetVBar():GetScroll() or 0
    if IsValid(body) then body:Remove() end
    body=vgui.Create("DScrollPanel",F) body:Dock(FILL)
    pages[tab]()
    local current=body
    timer.Simple(0,function() if IsValid(current) then current:GetVBar():SetScroll(pos) end end)
end
show=function(i)
    if IsValid(chooser) then chooser:Remove() end
    if IsValid(detail) then detail:Remove() end
    if IsValid(F) and S and S.trade and S.trade.active and F.tradeId==S.trade.id then
        F:MakePopup()
        tab=3
        render()
        return
    end
    if IsValid(F) then F:Remove() end
    tab=i
    F=vgui.Create(".CCFrame")
    F:SetSize(math.min(1280,ScrW()-12),math.min(720,ScrH()-12))
    F:Center() F:SetTitle("Shaft.CC   /   Предметы и обмен") F:MakePopup()
    local nav=vgui.Create(".CCPanel",F) nav:Dock(LEFT) nav:SetWide(190) nav:DockMargin(0,0,8,0)
    btn(nav,"К списку кейсов",function() F:Close() RunConsoleCommand("shaft_cases") end)
    balance=line("Загрузка…",white,36,nav)
    buttons={}
    for idx,name in ipairs(names) do
        local n=idx
        buttons[n]=btn(nav,name,function()
            tab=n
            if IsValid(body) then body:GetVBar():SetScroll(0) end
            render() send("state")
        end)
    end
    buttons[5]:SetVisible(false)
    btn(nav,"Модели",function() F:Close() RunConsoleCommand("tts_shop") end)
    btn(nav,"Профиль",function() F:Close() RunConsoleCommand("shaft_profile") end)
    render() send("state")
end
-- Measure the actual mounted Open Sans face, including Cyrillic glyphs.
local function caseText(text,font,width)
    surface.SetFont(font)
    if surface.GetTextSize(text)<=width then return text end
    local suffix="…"
    local function prefix(n) return text:sub(1,(utf8.offset(text,n+1) or (#text+1))-1) end
    local lo,hi=0,utf8.len(text) or 0
    while lo<hi do
        local n=math.ceil((lo+hi)/2)
        if surface.GetTextSize(prefix(n)..suffix)<=width then lo=n else hi=n-1 end
    end
    return (lo>0 and prefix(lo) or "")..suffix
end
local function caseButton(parent,x,y,w,h,label,fn,font)
    local b=vgui.Create("DButton",parent)
    b:SetPos(math.Round(x),math.Round(y)) b:SetSize(math.Round(w),math.Round(h)) b:SetText("") b.DoClick=fn
    font=font or "S_Bold_20"
    surface.SetFont(font)
    if surface.GetTextSize(label)>w-6 then
        font="S_Bold_15"
    end
    b.Paint=function(s,w,h)
        if h>=65 or s:IsHovered() then
            surface.SetDrawColor(255,255,255,s:IsHovered() and 34 or 14) surface.DrawRect(0,0,w,h)
        end
        local cx,cy=math.floor(w/2),math.floor(h/2)
        local fg=s:IsHovered() and white or Color(208,208,208)
        if not s.hint then draw.SimpleText(label,font,cx,cy,fg,1,1) return end
        surface.SetFont(font)
        local _,line=surface.GetTextSize(label)
        surface.SetFont("S_Light_15")
        local _,hint=surface.GetTextSize(s.hint)
        local top=math.floor((h-line-hint)/2)
        draw.SimpleText(label,font,cx,top,fg,1,0)
        draw.SimpleText(s.hint,"S_Light_15",cx,top+line,Color(190,190,190),1,0)
    end
    return b
end
local function countName(n,one,few,many)
    n=tonumber(n) or 0
    if n%100>=11 and n%100<=14 then return many end
    if n%10==1 then return one end
    return n%10>=2 and n%10<=4 and few or many
end

-- Shaft moomb cl_roulette + RouletteController. Keep only the visible cards alive.
local function caseArt(card,drop)
    if drop.fx then return end
    local blade=drop.blade and ShaftBlades[drop.blade]
    local path=blade and blade.wm or drop.path
    -- Let the client load the model even on the first spin before it is cached.
    if not path then return end
    local v=vgui.Create("DModelPanel",card)
    v:SetPos(0,19) v:SetSize(150,131) v:SetMouseInputEnabled(false)
    v:SetModel(path)
    local e=v:GetEntity()
    if not IsValid(e) or e:GetModel()=="models/error.mdl" then
        v:Remove()
        local label=vgui.Create("DLabel",card)
        label:SetPos(0,19) label:SetSize(150,131) label:SetContentAlignment(5)
        label:SetTextColor(color_black) label:SetText("Модель недоступна")
        return
    end
    if blade then
        for id,skin in ipairs(ShaftGoodsCatalog.skin) do
            if skin[1]==drop.skin and skin[3]==drop.blade then e:SetSubMaterial(0,ShaftSkinMaterial(id)) break end
        end
        ShaftBladeCard(v,e,path)
    elseif not drop.model then
        local a,b=e:GetModelBounds()
        local mid=(a+b)*.5
        v:SetFOV(40) v:SetLookAt(mid)
        v:SetCamPos(mid+Vector(.1,.05,1)*math.max(15,(b-a):Length()*1.7))
        v.LayoutEntity=function(_,ent) ent:SetAngles(angle_zero) end
    else
        local a,b=e:GetRenderBounds()
        local mid=(a+b)*.5
        v:SetFOV(35) v:SetLookAt(mid)
        v:SetCamPos(mid+Vector(1,.35,.08)*math.max(8,(b-a):Length()*1.55))
        v.LayoutEntity=function(_,ent) ent:SetAngles(Angle(0,0,0)) end
    end
end
local function reel(parent,spec,spin,x,height,done,width)
    local panel=vgui.Create("DPanel",parent)
    panel:SetPos(x,30) panel:SetSize(spin and 150 or width or 150,height)
    panel.Paint=function() end
    if not spin then
        panel.Paint=function(_,w,h) surface.SetDrawColor(47,47,47) surface.DrawRect(0,0,w,h) end
        return
    end
    local list=spin.items
    table.insert(list,10,spin.selected)
    local offset=(#list-1)*40
    local goal=160*10-height/2+math.random(16,134)
    local cover=150
    local visible={}
    local function cardAt(i)
        local d=spec.drops[list[i]]
        local card=vgui.Create("DPanel",panel)
        card:SetSize(150,150)
        local caption=caseText(d[1],"S_Light_15",140)
        if caption~=d[1] then card:SetTooltip(d[1]) end
        local color=d.points and (d.points>=5000 and Color(56,109,158) or Color(17,149,157))
            or (d.path or d.blade or d.fx) and Color(173,0,161) or Color(56,109,158)
        card.previewScroll=panel card.previewSlot={}
        card.OnRemove=function(s)
            local fx=s.previewSlot.pcf
            if IsValid(fx) then fx:StopEmissionAndDestroyImmediately() end
        end
        card.Paint=function(s,w,h)
            surface.SetDrawColor(color) surface.DrawRect(0,0,w,h)
            if d.path or d.blade or d.fx then
                surface.SetDrawColor(d.fx and color_black or Color(200,200,200)) surface.DrawRect(0,19,w,h-19)
            end
            if d.fx and ShaftCaseEffect then ShaftCaseEffect(s,d.fx,w,h) end
            draw.SimpleText(caption,"S_Light_15",5,10,color_white,0,1)
        end
        caseArt(card,d)
        return card
    end
    panel.PaintOver=function(_,w,h)
        surface.SetDrawColor(0,129,0,150) surface.DrawRect(0,h/2-1,w,2)
        surface.SetDrawColor(50,50,50) surface.DrawRect(0,0,cover,h)
    end
    panel.Think=function(self)
        local dt=math.min(FrameTime(),.1)
        offset=Lerp(.8*dt,offset,goal)
        cover=Lerp(1.2*dt,cover,0)
        local stopped=offset<goal+10
        local first=math.max(1,math.floor(offset/160))
        local last=math.min(#list,math.ceil((offset+height)/160))
        for i,v in pairs(visible) do
            if i<first or i>last then v:Remove() visible[i]=nil end
        end
        for i=first,last do
            local card=visible[i] or cardAt(i)
            visible[i]=card
            card:SetPos(0,math.Round(i*160-offset))
        end
        if stopped then
            cover=0 self.Think=nil done()
        end
    end
end
local function fastResult(spin)
    local f=vgui.Create(".CCFrame")
    f:SetSize(math.min(420,ScrW()-10),math.min(400,ScrH()-10)) f:SetTitle("Результат") f:Center() f:MakePopup()
    local sc=vgui.Create("DScrollPanel",f) sc:Dock(FILL)
    local counts={}
    for _,id in ipairs(spin.items) do counts[id]=(counts[id] or 0)+1 end
    for id,d in ipairs(M.cases[spin.caseId].drops) do
        if counts[id] then
            local l=vgui.Create("DLabel",sc) l:Dock(TOP) l:SetTall(40)
            l:SetTextColor(color_white) l:SetFont("S_Light_20") l:SetContentAlignment(5)
            local suffix=" - x"..counts[id]
            surface.SetFont("S_Light_20")
            local suffixWidth=surface.GetTextSize(suffix)
            l:SetText(caseText(d[1],"S_Light_20",f:GetWide()-40-suffixWidth)..suffix)
            l:SetTooltip(d[1]..suffix)
        end
    end
end
local function caseDetail(i,spin)
    if not S or not S.cases then send("state") return end
    if IsValid(detail) then detail:Remove() end
    selected=i
    local spec,r=M.cases[i],S.cases[i]
    local f=vgui.Create(".CCFrame") detail=f
    local basePaint=f.Paint
    f.Paint=function(self,w,h)
        basePaint(self,w,h)
        surface.SetDrawColor(26,26,26,158)
        surface.DrawRect(0,25,w,h-25)
    end
    local w,h=math.min(1280,ScrW()-10),math.min(720,ScrH()-10)
    f:SetSize(w,h) f:Center() f:SetTitle("Кейс: "..spec.name) f:MakePopup()
    -- Reference at 1280: history 250, controls 550, drops 250, reel 195.
    local reelWidth=math.Clamp(w-1085,150,195)
    local available=w-reelWidth-35
    local mid=2*math.floor(available*550/2100)
    local side=math.floor((available-mid)/2)
    local x=side+15
    local sy=(h-36)/684
    local compact=mid<440 or h<610
    local actionFont=compact and "S_Bold_17" or "S_Bold_20"
    local function scroll(x,width)
        local list=vgui.Create("DScrollPanel",f)
        list:SetPos(x,30) list:SetSize(width,h-36)
        return list
    end
    surface.SetFont("S_Light_15")
    local _,line=surface.GetTextSize("Ду 09:59")
    local rowHeight=math.max(32,line*2+2)
    local function pair(parent,name,sub)
        local b=vgui.Create("DPanel",parent)
        b:Dock(TOP) b:SetTall(rowHeight)
        local lastWidth,title,info
        b.Paint=function(s,w,h)
            if lastWidth~=w then
                title=caseText(name,"S_Light_15",w-16)
                info=caseText(sub,"S_Light_15",w-16)
                s:SetTooltip((title~=name or info~=sub) and (name.."\n"..sub) or nil)
                lastWidth=w
            end
            draw.SimpleText(title,"S_Light_15",10,1,Color(235,190,190),0,0)
            draw.SimpleText(info,"S_Light_15",10,1+line,Color(190,190,190),0,0)
        end
    end
    local history=scroll(10,side)
    local function historyRows()
        history:Clear()
        local rows=S.cases[i].history
        if #rows==0 then pair(history,"История открытий","Пока нет открытых кейсов") end
        for index,v in ipairs(rows) do
            if not f.spinning or index>1 then
                pair(history,spec.drops[tonumber(v.reward)][1],os.date("%Y-%m-%d %H:%M:%S",tonumber(v.stamp)))
            end
        end
    end
    f.spinning=spin~=nil
    historyRows()
    local right=x+mid+5
    local drops=scroll(right,side)
    local display={}
    for j,v in ipairs(spec.drops) do display[j]=j end
    if i==3 or i==4 then
        table.sort(display,function(a,b)
            local x,y=spec.drops[a][2],spec.drops[b][2]
            return x>y or (x==y and a<b)
        end)
    end
    for _,j in ipairs(display) do
        local v=spec.drops[j]
        pair(drops,v[1],string.format("%.3f%%",100*v[2]/spec.total))
    end
    reel(f,spec,spin,w-(spin and 150 or reelWidth)-5,h-36,function()
        f.spinning=false
        historyRows()
        ShaftNotes:AddNote("Получено — "..spec.drops[spin.selected][1],NOTIFY_GENERIC,4)
        if f.deferred then caseDetail(i) end
    end,reelWidth)
    local function run(action,k,fields)
        if f.spinning or (f.pending or 0)>RealTime() then return end
        if action=="open" then f.pending=RealTime()+2 end
        local d=fields or {} d.c=i d.kind=k d.action=action send("archive",d)
    end
    local function at(dx,y,width,height,text,fn,font)
        local top=math.Round(sy*y)
        return caseButton(f,x+dx,30+top,width,math.Round(sy*(y+height))-top,text,fn or function() end,font or actionFont)
    end
    at(0,0,mid,25,"Твои поинты: "..S.points,nil,"S_Regular_20")
    for j,key in ipairs({"key","box"}) do
        local k=key
        local dx=(j-1)*mid/2
        local name=k=="key" and "КЛЮЧ" or "КЕЙС"
        local col=vgui.Create("DPanel",f)
        col:SetPos(x+dx,30+math.Round(40*sy)) col:SetSize(mid/2,math.Round(132*sy))
        col.Paint=function(_,w,h)
            draw.SimpleText(r[k],compact and "S_Bold_60" or "S_Bold_80",math.floor(w/2),math.Round(h*0.34),white,1,1)
            draw.SimpleText(k=="key" and countName(r[k],"ключ","ключа","ключей") or countName(r[k],"кейс","кейса","кейсов"),compact and "S_Light_23" or "S_Light_30",math.floor(w/2),math.Round(h*0.81),white,1,1)
        end
        local buy=at(dx,200,mid/2,52,"КУПИТЬ "..name.." (150)",function() run("buy",k) end)
        buy.DoRightClick=function() run("buy",k,{five=true}) end
        local bundle="5 "..(k=="key" and "ключей" or "кейсов").." (750)"
        surface.SetFont("S_Light_15")
        buy.hint="Нажми ПКМ, чтобы купить "..bundle
        if surface.GetTextSize(buy.hint)>mid/2-8 then buy.hint="ПКМ: "..bundle end
        at(dx,277,mid/2,46,"ПРОДАТЬ "..name.." (1)",function() run("sell",k) end)
        at(dx,340,mid/2,46,"ПОДАРИТЬ "..name,function()
            local menu=DermaMenu()
            for _,v in ipairs(S.players) do
                local uid=v.id
                if uid~=S.uid then menu:AddOption(v.name,function() run("give",k,{who=uid}) end) end
            end
            if #S.players<2 then menu:AddOption("Других игроков нет") end
            menu:Open()
        end)
    end
    local n=math.min(50,tonumber(r.key),tonumber(r.box))
    at(0,400,mid,i==1 and 205 or 120,"ОТКРЫТЬ",function() run("open") end,compact and "S_Bold_60" or "S_Bold_80")
    if i~=1 then
        at(0,525,mid,80,"FAST ALL ("..n..")",function()
            run("open",nil,{all=true})
        end,compact and "S_Bold_40" or "S_Bold_60")
    end
    if i==2 then
        at(mid/2,614,mid/2,38,"Создать ключ",function()
            ask("Потратить 5 единиц мусора и 1 кусок металла на ключ?",function() run("craft") end)
        end,"S_Regular_17")
    end
    at(0,614,i==2 and mid/2 or mid,38,"К списку кейсов",function() f:Close() RunConsoleCommand("shaft_cases") end,"S_Regular_17")
end
local function caseList()
    if IsValid(F) then F:Remove() end
    if IsValid(detail) then detail:Remove() end
    if IsValid(chooser) then chooser:Remove() end
    local f=vgui.Create(".CCFrame") chooser=f
    f:SetTitle("Кейсы") f:SetSize(math.min(ScrW()-10,800),math.min(ScrH()-10,500)) f:Center() f:MakePopup()
    for i,c in ipairs(M.cases) do
        local n,title=i,c.name
        local b=caseButton(f,5,29+(n-1)*40,f:GetWide()-10,40,"",function()
            if not S or not S.cases then send("state") return end
            f:Close() caseDetail(n)
        end)
        b.Paint=function(s,w,h)
            if s:IsHovered() then surface.SetDrawColor(255,255,255,21) surface.DrawRect(0,0,w,h) end
            local start=10
            if n==1 then
                local width=draw.SimpleText("PREMIUM","S_Bold_20",start,20,Color(125,183,202),0,1)
                start=start+width+6
            end
            draw.SimpleText("КЕЙС: "..title,"S_Bold_20",start,20,white,0,1)
            draw.SimpleText("ОТКРЫТЬ МЕНЮ","S_Regular_23",w-28,20,Color(200,200,200),2,1)
        end
    end
    local foot=vgui.Create("DPanel",f)
    foot:Dock(BOTTOM) foot:SetTall(40) foot.Paint=function() end
    local function links()
        foot:Clear()
        local names={"Аксессуары","Инвентарь","Обмен","Аукцион"}
        if S and S.admin then names[5]="Управление" end
        for i,name in ipairs(names) do
            local idx=i
            local b=btn(foot,name,function() f:Close() show(idx) end,math.floor((f:GetWide()-12)/#names)-6)
            b.Font="S_Light_20"
        end
    end
    links()
    f.RefreshLinks=links
    send("state")
end
local prompt
local function tradePrompt(trade)
    if IsValid(prompt) then prompt:Remove() end
    if not trade or not trade.incoming or trade.active then return end
  local s = ScrW()/1.5
  prompt = vgui.Create( ".CCPanel" )
  prompt:SetSize( s, 20)
  prompt:SetPos( s/2 - s/2/2, ScrH()-20)  
  prompt.Time = CurTime()
  prompt.Nick = trade.peer
  local _p = prompt.Paint 
  prompt.Paint = function(s,w,h)
    _p(s,w,h)
    local rounded = math.Round((s.Time + 9) - CurTime() )
    draw.SimpleText('Тебе пришел запрос на обмен от ' .. s.Nick .. ' (' .. rounded .. '). Принять - 9, Отклонить - 0', 'S_Light_20', w/2, h/2, Color(255,255,255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
  end
    prompt.Think=function(panel)
        if CurTime()>panel.Time+9 or not S.trade or S.trade.id~=trade.id or S.trade.active then panel:Remove() return end
        if MV and MV.Active then panel:Remove() end
    end
end
local function replyTrade(op)
    local focus=vgui.GetKeyboardFocus()
    if IsValid(focus) and focus:GetClassName()=="TextEntry" then return end
    if not IsValid(prompt) or not prompt:IsVisible() or (MV and MV.Active) or gui.IsGameUIVisible() or gui.IsConsoleVisible() or LocalPlayer():IsTyping() then return end
    local t=S and S.trade
    if not t or not t.incoming or t.active then return end
    send(op,{id=t.id,rev=t.rev})
    prompt:Remove()
    return true
end
hook.Add("PlayerBindPress","ShaftTradeSlots",function(_,bind,pressed)
    if not pressed then return end
    if bind=="slot9" then return replyTrade("accept") end
    if bind=="slot10" then return replyTrade("cancel") end
end)
hook.Add("PlayerButtonDown","ShaftTradeReply",function(p,key)
    if p~=LocalPlayer() or not IsFirstTimePredicted() then return end
    if key==KEY_9 then replyTrade("accept") elseif key==KEY_0 then replyTrade("cancel") end
end)
net.Receive("ShaftMarketState",function()
    local data=net.ReadData(net.ReadUInt(16))
    local nextState=util.JSONToTable(util.Decompress(data))
    if not nextState then return end
    if not S or (S.trade and S.trade.id)~=(nextState.trade and nextState.trade.id) or (nextState.trade and nextState.trade.active) then
        tradePrompt(nextState.trade)
    end
    local trade=nextState.trade
    local opening=trade and trade.active and not (S and S.trade and S.trade.active and S.trade.id==trade.id)
    S=nextState
    if opening then
        show(3)
        local frame,id=F,trade.id
        frame.tradeId=id
        frame.OnClose=function()
            if S and S.trade and S.trade.id==id then send("cancel",{id=id}) end
        end
    end
    if IsValid(chooser) then chooser.RefreshLinks() end
    local spin=S.spin
    local animate=spin and not spin.all and IsValid(detail) and spin.caseId==selected
    if IsValid(detail) and S.cases then
        if detail.spinning then
            detail.deferred=true
        else
            caseDetail(selected,animate and spin or nil)
        end
    end
    if spin and spin.all then fastResult(spin) end
    hook.Run("ShaftGoods",S)
    if S.msg and not animate and not (spin and spin.all) then
        ShaftNotes:AddNote(S.msg,S.failed and NOTIFY_ERROR or NOTIFY_GENERIC,S.duration or 3)
    end
    if S.prize then last=S.prize end
    render()
    if S.prize and IsValid(preview) and tab==1 then
        local v=preview
        timer.Create("ShaftCaseRoll",0.09,15,function()
            if not IsValid(v) then timer.Remove("ShaftCaseRoll") return end
            local done=timer.RepsLeft("ShaftCaseRoll")==0
            model(v,done and last.kind or math.random(#M.items))
            if done then ShaftNotes:AddNote("Получено: "..title(last),0,5) end
        end)
    end
end)
for i,name in ipairs({"shaft_cases","shaft_inventory","shaft_trade","shaft_auction","shaft_admin"}) do
    local n=i
    concommand.Add(name,function() if n==1 then caseList() else show(n) end end)
end
if not concommand.GetTable().unbox then concommand.Add("unbox",caseList) end
