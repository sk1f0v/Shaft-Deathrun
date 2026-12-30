-- F2: the 1280 x 720 shop shell comes from moomb.
local state
local accessorySlots={"hats","masks","face","medals"}
local tint=Color(94,130,158)
local pale=Color(205,205,205)
local bg=Color(30,30,30,246)
local function rect(x,y,w,h,c) surface.SetDrawColor(c) surface.DrawRect(x,y,w,h) end
-- moomb/shop/vgui/DShopItem.lua: the price replaces the name on hover.
function ShaftShopCaption(card,w,h,name,price)
    local info=card:IsHovered() and ("+"..(price or 0)) or name
    rect(0,h-30,w,30,Color(33,33,33,233))
    draw.SimpleText(info,"S_Light_17",5,h-15,color_white,0,1)
end
-- Share one simulation per effect within a grid, even in unstacked inventories.
local distances={103,89,49,93,78,94,90}
local heights={10,2,9,0,8,-7,6}
local function disposePreview(grid)
    for _,slot in pairs(grid.previews) do
        if IsValid(slot.pcf) then slot.pcf:StopEmissionAndDestroyImmediately() end
    end
end
local function effectPreview(card,id,w,h)
    local def=card.deathfx and ShaftGoodsCatalog.deathfx[id] or ShaftGoodsCatalog.fx[id]
    if not def then return end
    local x,y=card:LocalToScreen(0,0)
    local sc=card.previewScroll
    local _,top=sc:LocalToScreen(0,0)
    local bottom=top+sc:GetTall()
    if y+h<=top or y>=bottom then return end
    local slot=card.previewSlot
    if not IsValid(slot.pcf) then
        if (slot.retry or 0)>RealTime() then return end
        slot.retry=RealTime()+1
        slot.pcf=CreateParticleSystemNoEntity(def[2],vector_origin)
        if not IsValid(slot.pcf) then return end
        slot.pcf:SetShouldDraw(false)
        slot.pcf:SetShouldSimulate(true)
    end
    local fx=slot.pcf
    if fx:IsFinished() then fx:Restart() end
    if id>=8 and id<=15 then
        local t=CurTime()*3
        fx:SetControlPoint(0,Vector(0,math.sin(t)*24,math.cos(t*2)*7))
    end
    local distance=(distances[id] or 99)*math.max(1,w/h/1.5)
    cam.Start3D(Vector(-distance,0,heights[id] or 0),angle_zero,42,x,y,w,h,1,512)
    render.SetScissorRect(x,math.max(top,y),x+w,math.min(bottom,y+h),true)
    cam.IgnoreZ(true)
    fx:Render()
    cam.IgnoreZ(false)
    render.SetScissorRect(0,0,0,0,false)
    cam.End3D()
    if card:IsHovered() then surface.SetDrawColor(tint) surface.DrawOutlinedRect(0,0,w,h,2) end
end
ShaftCaseEffect=effectPreview
local function action(parent,name,fn,mode)
    local b=vgui.Create("DButton",parent)
    b:SetText("") b:Dock(mode or TOP) b:SetTall(40) b.DoClick=fn
    b.Paint=function(s,w,h)
        s.fade=Lerp(math.min(FrameTime()*14,1),s.fade or 0,s:IsHovered() and 1 or 0)
        if s.selected and mode then rect(0,0,w,h,tint)
        elseif s.selected then rect(0,0,3,h,tint)
        elseif s.fade>.01 then rect(0,0,w,h,Color(255,255,255,24*s.fade)) end
        draw.SimpleText(name,s.small and "S_Regular_15" or mode and "S_Regular_25" or "S_Regular_20",mode and w/2 or 10,h/2,s.selected and color_white or pale,mode and 1 or 0,1)
    end
    return b
end
local icons={{"eye","предмет экипирован"},{"group","предмет для групп"},{"user_go","предмет передаваемый"},{"key","запрещённый предмет"},{"tag","одноразовый предмет"},{"award_star_gold_1","предмет для премиума"}}
for _,v in ipairs(icons) do v[3]=Material("icon16/"..v[1]..".png") end
local function symbol(i,x,y)
    surface.SetMaterial(icons[i][3]) surface.SetDrawColor(255,255,255) surface.DrawTexturedRect(x,y,16,16)
end
local function storage()
    if IsValid(m_pnlInventory) then m_pnlInventory:Remove() end
    local f=vgui.Create(".CCFrame")
    m_pnlInventory=f
    f:SetSize(math.min(800,ScrW()),math.min(600,ScrH()))
    f:SetTitle("Хранилище") f:Center() f:MakePopup()
    local shop=m_pnlPointshop
    if IsValid(shop) then shop:SetVisible(false) end
    f.OnRemove=function()
        if IsValid(shop) then shop:SetVisible(true) shop:MakePopup() end
    end
    local filter=vgui.Create("Panel",f)
    filter:Dock(LEFT) filter:SetWide(200)
    local pager=vgui.Create("Panel",f)
    pager:Dock(BOTTOM) pager:SetTall(24)
    local sc=vgui.Create("DScrollPanel",f)
    sc:Dock(FILL) sc:DockMargin(5,0,0,0)
    local page,group=1,1
    local filters={}
    for i,name in ipairs({"Все","Pointshop"}) do
        local b=action(filter,name,function() group=i page=1 f:Refresh() end)
        b:SetTall(35) filters[i]=b
    end
    local prev=action(pager,"Пред",function() page=page-1 f:Refresh() end,LEFT)
    local nextPage=action(pager,"След",function() page=page+1 f:Refresh() end,RIGHT)
    prev.small=true nextPage.small=true prev:SetWide(44) nextPage:SetWide(44)
    local slider=vgui.Create("DNumSlider",pager)
    slider:Dock(FILL) slider:SetText("Страница") slider:SetDecimals(0)
    slider.OnValueChanged=function(_,v)
        if not f.sync and page~=math.Round(v) then page=math.Round(v) f:Refresh() end
    end
    function f:Refresh()
        local rows={}
        for _,v in ipairs(state and state.storage or {}) do
            local spec=ShaftMarket.cases[tonumber(v.c)]
            local reward=spec and spec.drops[tonumber(v.reward)]
            if group==1 or v.kind or (reward and (reward.model or reward.skin or reward.fx or reward.path)) then
                rows[#rows+1]=v
            end
        end
        local last=math.max(1,math.ceil(#rows/27))
        page=math.Clamp(page,1,last)
        for i,b in ipairs(filters) do b.selected=i==group end
        prev:SetEnabled(page>1) nextPage:SetEnabled(page<last)
        self.sync=true
        slider:SetMinMax(1,math.max(2,last)) slider:SetValue(page)
        slider:SetEnabled(last>1)
        self.sync=false
        sc:Clear()
        local grid=vgui.Create("DIconLayout",sc)
        grid:Dock(TOP) grid:SetSpaceX(1) grid:SetSpaceY(1)
        local width=math.floor((f:GetWide()-235)/3)-1
        for i=(page-1)*27+1,math.min(page*27,#rows) do
            local item=rows[i]
            local k=tonumber(item.kind)
            local b=grid:Add("DButton") b:SetSize(width,59) b:SetText("")
            b.Paint=function(s,w,h) rect(0,0,w,29,s:IsHovered() and tint or color_white) end
            local spec=ShaftMarket.cases[tonumber(item.c)]
            local reward=spec and spec.drops[tonumber(item.reward)]
            local data=reward or ShaftMarket.items[k]
            local name=data and data[1] or "Предмет"
            local path=k and ShaftMarket.model(k) or reward and (reward.path or reward.blade and ShaftBlades[reward.blade] and ShaftBlades[reward.blade].wm)
            b:SetTooltip(name)
            if path then
                local icon=vgui.Create("SpawnIcon",b)
                icon:SetSize(80,80) icon:SetPos((width-80)/2,-24)
                icon:SetModel(path) icon:SetMouseInputEnabled(false)
            else
                b.Paint=function(s,w) rect(0,0,w,29,s:IsHovered() and tint or bg) end
            end
            b.PaintOver=function(s,w,h)
                symbol(4,5,6) rect(0,29,w,30,bg)
                draw.SimpleText(name,"S_Regular_15",5,44,color_white,0,1)
            end
            b.DoClick=function()
                local menu=DermaMenu()
                menu:AddOption("В инвентарь поинтшопа",function()
                    ShaftShopRequest("store",{item=tonumber(item.id),drop=tonumber(item.drop_id),deposit=false})
                end)
                menu:Open()
            end
            b.DoRightClick=b.DoClick
        end
    end
    f:Refresh()
    ShaftShopRequest("state")
end
concommand.Add("tts_inventory_frame",storage)
hook.Add("ShaftGoods","ShaftInventoryRefresh",function(s)
    state=s
    if IsValid(m_pnlInventory) then m_pnlInventory:Refresh() end
    if IsValid(m_pnlPointshop) and m_pnlPointshop.UpdateGoods then m_pnlPointshop.UpdateGoods() end
end)
function ShaftLocalFinish(f,preview,content,side,top,bar)
    local catalogPanel=vgui.Create("DPanel",content)
    catalogPanel:Dock(FILL)
    catalogPanel.Paint=function(_,w,h) rect(0,0,w,h,bg) end
    ShaftCatalog(f,preview,catalogPanel)
    ShaftGearPreview(f.ShaftView)
    preview.Paint=function(_,w,h) rect(0,0,w,h,bg) end
    local stack=false
    local mode,category,sort=1,1,0
    local names={"Поинтшоп","TT-Shop","Инвентарь"}
    local tabs={}
    local function jump(cmd) f:Close() RunConsoleCommand(cmd) end
    local legend=vgui.Create("DPanel",preview)
    legend:Dock(BOTTOM) legend:SetTall(153)
    legend.Paint=function(_,w,h)
        draw.SimpleText("Памятка по иконкам PointShop","S_Bold_15",8,2,color_white)
        for i,v in ipairs(icons) do
            symbol(i,8,i*21+2)
            draw.SimpleText(" – "..v[2],"S_Light_17",25,i*21+2,color_white)
        end
    end
    local trade=action(preview,"Предложить трейд",function()
        local m=DermaMenu()
        local count=0
        for _,p in ipairs(player.GetHumans()) do
            if p~=LocalPlayer() then
                count=count+1
                m:AddOption(p:Nick(),function()
                    if IsValid(p) then ShaftShopRequest("invite",{who=p:SteamID64()}) end
                end)
            end
        end
        if count==0 then m:AddOption("Нет других игроков"):SetEnabled(false) end
        m:Open()
    end)
    trade.PaintOver=function(_,w,h) draw.SimpleText("▾","S_Regular_17",w-12,h/2,pale,1,1) end
    trade:Dock(BOTTOM)
    legend:SetZPos(-20)
    trade:SetZPos(-19)
    f.CatalogEdit:SetZPos(-18)
    local function layout()
        f.ShaftView.CloseUp=true
        preview:InvalidateLayout(true)
    end
    local screen=vgui.Create("DPanel",content) screen:Dock(FILL) screen.Paint=function(_,w,h) rect(0,0,w,h,bg) end
    local function menuRefresh()
        if not IsValid(f) or not IsValid(screen) or not IsValid(catalogPanel) or not IsValid(f.ShaftView) then return end
        for i,b in ipairs(tabs) do b.selected=mode==i end
        layout()
        local catalog=mode==1 and category==1
        catalogPanel:SetVisible(catalog)
        screen:SetVisible(not catalog)
        f.ShaftView.try=nil
        if not catalog and f.SyncWorn then f.SyncWorn() end
        screen:Clear()
        screen.Paint=function(_,w,h) rect(0,0,w,h,bg) end
        if catalog then return end
        if (mode==1 and category==16) or (mode==3 and category==9) then ShaftGunPanel(f,screen,mode==3) return end
        local info=state and state.tt
        if mode==2 and category==7 then ShaftMusic.inventory(screen) return end
        if mode==2 and category~=2 then
            local id=category-2
            local item=ShaftMarket.tt[id]
            if not item then
                screen.Paint=function(_,w,h)
                    rect(0,0,w,h,bg)
                    draw.SimpleText("Выбери предмет","S_Light_30",w/2,h/2-20,color_white,1,1)
                    draw.SimpleText("на панели слева","S_Light_30",w/2,h/2+20,color_white,1,1)
                end
                return
            end
            local function label(title,font,height)
                local l=vgui.Create("DLabel",screen)
                l:Dock(TOP) l:DockMargin(10,10,0,0) l:SetTall(height)
                l:SetFont(font) l:SetTextColor(color_white) l:SetText(title)
            end
            label(item.title,"S_Bold_35",40)
            label(item.price..(item.price==24 and " плюшки" or " плюшек"),"S_Light_25",30)
            label(item.trackSlot and "Загрузка треков в разделе «Твой инвентарь»" or "У предмета пока отсутствует описание :c","S_Italic_25",48)
            if not info then return end
            local owned=not item.days and not item.trackSlot and info.access
            local buy=vgui.Create(".CCButton",screen)
            buy:Dock(TOP) buy:DockMargin(10,20,10,10) buy:SetTall(40)
            buy.Font="S_Regular_20" buy.Text=owned and "В инвентарь ТТС" or "Купить"
            buy.DoClick=function()
                if owned then f.SelectPage(2,2) return end
                Derma_Query(item.title.." · списать "..item.price.." плюшек?","TT-Shop","Купить",function()
                    if item.trackSlot then ShaftMusic.edit("","slot")
                    else ShaftShopRequest("tt",{product=id}) end
                end,"Отмена")
            end

            return
        end
        local entries={}
        local function add(e)
            e.qty=tonumber(e.qty) or 1
            e.idx=#entries+1
            entries[e.idx]=e
        end
        local function gear(k,id,v)
            local blade=k=="skin" and ShaftBlades[v[3]]
            local active=function() return LocalPlayer():GetNWInt("shaft_gear_"..k)==id and (not blade or LocalPlayer():GetNWInt("shaft_blade",1)==v[3]) end
            if mode==3 and not active() then return end
            add({price=v.price,name=blade and (string.upper(blade[3]).." | "..string.upper(v[1])) or v[1],path=blade and blade.wm or k~="fx" and k~="deathfx" and v[2],
                slot=k~="skin" and k,index=id,skin=blade and id,deathfx=k=="deathfx",fx=(k=="fx" or k=="deathfx") and id,on=active,click=function() RunConsoleCommand("shaft_gear",k,active() and "0" or tostring(id)) end})
        end
        if (mode==2 and category==2) or (mode==3 and category==18) then
            if not info then return end
            local function equipment(key,name,model)
                local worn=info[key.."Worn"]
                add({name=name,path=model,on=function() return worn end,click=function()
                    ShaftShopRequest("ttwear",{item=key,on=not worn})
                end})
            end
            if info.access then equipment("radio","Бумбокс","models/props_lab/citizenradio.mdl") end
            if info.premium then equipment("camera","Камера","models/MaxOfS2D/camera.mdl") end
            if mode==2 then
                if info.premium then action(screen,"Премиум до "..os.date("%d.%m.%Y %H:%M",tonumber(info.expires)),function() f.SelectPage(2,4) end) end
                if #entries==0 then action(screen,"Твой инвентарь пуст",function() f.SelectPage(2,1) end)
                else
                    local l=vgui.Create("DLabel",screen)
                    l:Dock(TOP) l:SetTall(26) l:SetFont("S_Bold_20") l:SetTextColor(pale) l:SetText(" Прочее")
                end
            end
        elseif mode==1 and category==3 then
            for i,b in ipairs(ShaftBlades) do
                add({name=b[1],price=b.price,path=b.wm,blade=true,on=function() return LocalPlayer():GetNWInt("shaft_blade",1)==i and LocalPlayer():GetNWInt("shaft_gear_skin")==0 end,
                    click=function() RunConsoleCommand("shaft_blade",tostring(i)) end})
            end
            for i,v in ipairs(ShaftGoodsCatalog.skin) do gear("skin",i,v) end
        elseif category==2 then
            for _,k in ipairs(accessorySlots) do
                for i,v in ipairs(ShaftGoodsCatalog[k] or {}) do gear(k,i,v) end
            end
        elseif category==17 and ShaftDeathEffectsEnabled then
            for i,v in ipairs(ShaftGoodsCatalog.deathfx) do gear("deathfx",i,v) end
        elseif mode==1 and category==9 then
            for i,v in ipairs(ShaftGoodsCatalog.fx) do gear("fx",i,v) end
        end
        if mode==3 and state then
            local ownedFX={}
            for _,entry in ipairs(state.cases[1].collection) do
                local reward=ShaftMarket.cases[1].drops[tonumber(entry.reward)]
                if reward and reward.fx then ownedFX[reward.fx]=true end
            end
            local fx=LocalPlayer():GetNWInt("shaft_gear_fx",0)
            if category==3 and not ownedFX[fx] and ShaftGoodsCatalog.fx[fx] then
                gear("fx",fx,ShaftGoodsCatalog.fx[fx])
            end
            if category==2 then
                for _,g in ipairs(state.items) do
                    local k,id=tonumber(g.kind),tonumber(g.id)
                    local worn=tonumber(g.worn)==1
                    local price=0
                    for _,lot in ipairs(state.lots) do if tonumber(lot.kind)==k then price=math.max(price,tonumber(lot.price)) end end
                    add({name=ShaftMarket.items[k][1],path=ShaftMarket.model(k),slot="casehat",index=k,id=id,price=price,on=function() return worn end,click=function()
                        ShaftShopRequest("wear",{item=worn and 0 or id})
                    end})
                end
            end
            for i,r in ipairs(state.cases) do
                for _,entry in ipairs(r.collection) do
                    local reward=ShaftMarket.cases[i].drops[tonumber(entry.reward)]
                    local group=reward.fx and 3 or reward.model and 6 or (reward.skin or reward.path) and 5 or 1
                    if category==group and not reward.points then
                        local id,blade
                        if reward.path and not reward.skin then
                            for n,b in ipairs(ShaftBlades) do
                                if b.prop==reward.path then blade=n break end
                            end
                        end
                        if reward.skin then
                            for n,g in ipairs(ShaftGoodsCatalog.skin) do
                                if g[1]==reward.skin and g[3]==reward.blade then id=n break end
                            end
                        end
                        local function active()
                            if blade then return LocalPlayer():GetNWInt("shaft_blade",1)==blade and LocalPlayer():GetNWInt("shaft_gear_skin")==0 end
                            if id then return LocalPlayer():GetNWInt("shaft_gear_skin")==id end
                            if reward.fx then return LocalPlayer():GetNWInt("shaft_gear_fx")==reward.fx end
                            return reward.model and LocalPlayer():GetNWString("shaft_selected")==reward.path
                        end
                        local function equip()
                            if blade then RunConsoleCommand("shaft_blade",active() and "1" or tostring(blade))
                            elseif id then RunConsoleCommand("shaft_gear","skin",active() and "0" or tostring(id))
                            elseif reward.fx then RunConsoleCommand("shaft_gear","fx",active() and "0" or tostring(reward.fx))
                            elseif reward.model then
                                net.Start("ShaftWear") net.WriteUInt(active() and 0 or reward.model,16) net.WriteUInt(0,8) net.WriteUInt(0,7) net.SendToServer()
                            end
                        end
                        local qty=tonumber(entry.qty)
                        for j=1,(stack and 1 or math.min(qty,100)) do
                            add({name=reward[1],blade=blade,skin=id,fx=reward.fx,path=id and ShaftBlades[reward.blade].wm or reward.path,
                                drop=tonumber(entry.drop_id),model=reward.model,qty=stack and qty or j==100 and qty-99 or 1,on=active,click=equip})
                        end
                    end
                end
            end
        end
        if mode==3 then
            if stack then
                local groups,grouped={},{}
                for _,e in ipairs(entries) do
                    local key=e.name.."|"..tostring(e.path).."|"..(e.drop and "drop" or e.id and "good" or "gear")
                    if groups[key] then groups[key].qty=groups[key].qty+e.qty
                    else groups[key]=e grouped[#grouped+1]=e end
                end
                entries=grouped
            end
            table.sort(entries,function(a,b)
                if sort==1 and a.name~=b.name then return a.name<b.name end
                if sort==2 and (a.price or 0)~=(b.price or 0) then return (a.price or 0)>(b.price or 0) end
                return a.idx<b.idx
            end)
            local controls=vgui.Create("Panel",screen)
            controls:Dock(TOP) controls:SetTall(30)
            for i,title in ipairs({"По имени","По цене","Стак"}) do
                local b=action(controls,title,function()
                    if i==3 then stack=not stack else sort=sort==i and 0 or i end
                    menuRefresh()
                end,i==3 and FILL or LEFT)
                b:SetWide(math.floor((f:GetWide()*3/7-14)/3))
                b.small=true b.selected=sort==i or i==3 and stack
                if i==2 then b:SetTooltip("Цена в магазине или текущая цена на аукционе") end
            end
        end
        local sc=vgui.Create("DScrollPanel",screen) sc:Dock(FILL)
        local grid=vgui.Create("DIconLayout",sc) grid:Dock(TOP) grid:SetSpaceX(1) grid:SetSpaceY(1)
        grid.previews={}
        grid.OnRemove=disposePreview
        local cols=4
        local width=math.floor((f:GetWide()*3/7-16)/cols)-1
        local height=119
        local function resize()
            local wide=math.floor(sc:GetCanvas():GetWide()/cols)-1
            if wide<30 or wide==width then return end
            width=wide
            for _,b in ipairs(grid:GetChildren()) do
                b:SetWide(width)
                if b.photo then b.photo:SetWide(width) end
            end
            grid:InvalidateLayout(true)
        end
        local cards,first,last,previousWidth={},1,0
        sc.Think=function()
            resize()
            local y=sc:GetVBar():GetScroll()
            -- Keep one extra row on either side while scrolling.
            local a=math.max(0,math.floor(y/(height+1))-1)*cols+1
            local b=math.min(#cards,(math.ceil((y+sc:GetTall())/(height+1))+1)*cols)
            if first==a and last==b and width==previousWidth then return end
            for i=first,last do
                local c=cards[i]
                if (i<a or i>b or previousWidth~=width) and IsValid(c.photo) then
                    c.photo:Remove()
                    c.photo=nil
                end
            end
            for i=a,b do
                local c=cards[i]
                if c.makePreview and not IsValid(c.photo) then c.makePreview() end
            end
            first,last,previousWidth=a,b,width
        end
        for _,e in ipairs(entries) do
            local card=grid:Add("DButton")
            card:SetSize(width,height) card:SetText("") card.DoClick=e.click
            if mode==3 then
                card.DoRightClick=function()
                    local menu=DermaMenu()
                    if e.model then menu:AddOption("Превью предмета",function() if IsValid(f) then f.Pick(e.model) end end) end
                    if e.on and (not e.drop or e.model or e.skin or e.fx or e.blade) then
                        menu:AddOption(e.on() and "Снять" or "Надеть",e.click)
                    end
                    if e.id or e.drop then
                        menu:AddOption("В хранилище",function()
                            ShaftShopRequest("store",{item=e.id,drop=e.drop,deposit=true})
                        end)
                    end
                    menu:AddOption("Открыть хранилище",storage)
                    if e.id then menu:AddOption("Продать",function() jump("shaft_inventory") end) end
                    menu:Open()
                end
            end
            if e.slot or e.fx then
                card.OnCursorEntered=function() if IsValid(f.ShaftView) then f.ShaftView.try=e end end
                card.OnCursorExited=function()
                    if IsValid(f.ShaftView) and f.ShaftView.try==e then f.ShaftView.try=nil end
                end
            end
            if e.fx then
                card.deathfx=e.deathfx
                grid.previews[e.fx]=grid.previews[e.fx] or {}
                card.previewScroll=sc
                card.previewSlot=grid.previews[e.fx]
            end
            local label=e.name..(e.qty>1 and " ×"..e.qty or e.id and " - "..e.id or "")
            if mode~=1 then card:SetTooltip(label) end
            card.Paint=function(s,w,h)
                rect(0,0,w,h-30,e.fx and color_black or s:IsHovered() and Color(29,163,162) or e.path and color_white or color_black)
                if e.fx then
                    effectPreview(s,e.fx,w,h-30)
                elseif not e.path then draw.SimpleText(e.name,"S_Regular_15",w/2,(h-30)/2,pale,1,1) end
            end
            cards[#cards+1]=card
            if e.path then
                card.makePreview=function()
                    local hatMat=ShaftHatMaterial(e.path)
                    if hatMat or e.skin or e.blade then
                        local view=vgui.Create("DModelPanel",card)
                        view:SetSize(width,height-30) view:SetMouseInputEnabled(false) view:SetModel(e.path)
                        card.photo=view
                        local ent=view:GetEntity()
                        if IsValid(ent) then
                            if e.skin then ent:SetSubMaterial(0,ShaftSkinMaterial(e.skin)) end
                            if hatMat then
                                ent:SetSubMaterial(0,hatMat)
                                local lo,hi=ent:GetModelBounds()
                                local mid=(lo+hi)*.5
                                view:SetLookAt(mid) view:SetFOV(36)
                                view:SetCamPos(mid+Vector(1,-.5,.2)*(hi-lo):Length()*1.75)
                                view.LayoutEntity=function() end
                            else
                                ShaftBladeCard(view,ent,e.path)
                            end
                        end
                    else
                        local icon=vgui.Create("SpawnIcon",card)
                        icon:SetSize(width,width) icon:SetPos(0,math.floor((height-30-width)/2))
                        icon:SetModel(e.path) icon:SetMouseInputEnabled(false)
                        card.photo=icon
                    end
                end
            end
            card.PaintOver=function(s,w,h)
                local on=e.on and e.on()
                if mode==1 then
                    ShaftShopCaption(s,w,h,label,e.price)
                else
                    rect(0,h-30,w,30,on and Color(85,85,85) or Color(28,28,28))
                    draw.SimpleText(label,"S_Regular_15",5,h-15,pale,0,1)
                end
                symbol(e.id and 3 or 4,5,7)
                if on then symbol(1,w-21,7) end
            end
        end
    end
    local actions=vgui.Create("DScrollPanel",side)
    actions:Dock(FILL)
    f.ShaftTabs=tabs
    top.Paint=function(panel,w,h)
        rect(0,0,w,h,bg)
        if mode==2 then
            rect(0,0,w,h,Color(63,87,106))
            draw.SimpleText("Твои плюшки: "..(state and state.tt and state.tt.balance or "…"),"S_Light_25",10,h/2,color_white,0,1)
        elseif mode==3 then
            draw.SimpleText("Инвентарь сервера (свободно "..(state and state.free or "…")..")","S_Light_25",10,18,color_white)
            draw.SimpleText("Хранилище (свободно "..(state and 300-#state.storage or "…")..")","S_Regular_15",10,39,color_white)
        else
            draw.SimpleText("Твои поинты: "..LocalPlayer():GetNWInt("shaft_points",0),"S_Light_25",10,h/2,color_white,0,1)
        end
    end
    local credit=vgui.Create("DButton",top)
    f.CreditButton=credit
    credit:Dock(FILL) credit:SetText("") credit.Paint=function() end
    local selectPage
    credit.DoClick=function()
        if mode==3 then storage() return end
        if mode==1 then
            local w=vgui.Create(".CCFrame")
            w:SetSize(300,160) w:SetTitle("Передача поинтов") w:Center() w:MakePopup()
            local pick=vgui.Create("DComboBox",w)
            pick:Dock(TOP) pick:SetTall(28) pick:SetValue("Выберите игрока")
            for _,p in ipairs(player.GetHumans()) do if p~=LocalPlayer() then pick:AddChoice(p:Nick(),p:SteamID64()) end end
            local amount=vgui.Create("DNumberWang",w)
            amount:Dock(TOP) amount:SetTall(28) amount:SetMinMax(0,LocalPlayer():GetNWInt("shaft_points")) amount:SetDecimals(0)
            action(w,"Передать",function()
                local name,id=pick:GetSelected()
                local value=amount:GetValue()
                if not id or value<1 then return end
                Derma_Query("Передать "..value.." поинтов игроку "..name.."?","Передача поинтов","Да",function()
                    ShaftShopRequest("transfer",{who=id,points=value})
                    if IsValid(w) then w:Close() end
                end,"Нет")
            end)
            return
        end
    end
    selectPage=function(index,cat)
        if not IsValid(f) or not IsValid(actions) or not IsValid(credit) then return end
        credit:SetVisible(index~=2)
        mode=index category=cat
        actions:Clear()
        f.ShaftCategories={}
        if mode==2 then
            local head=vgui.Create("DPanel",actions) head:Dock(TOP) head:SetTall(40) head.Paint=function() end
            local inventory=category==2 or category==7
            for i,title in ipairs({"Магазин","Твой инвентарь"}) do
                local n=i
                local b=action(head,title,function() selectPage(2,n==2 and 7 or 1) end,n==1 and LEFT or FILL)
                b.small=true b:SetWide(math.floor(f:GetWide()*.142)) b.selected=n==(inventory and 2 or 1)
                f.ShaftCategories[n]=b
            end
            if inventory then
                local tracks=action(actions,"Мои треки",function() selectPage(2,7) end)
                tracks.selected=category==7
                local other=action(actions,"Прочее",function() selectPage(2,2) end)
                other.selected=category==2
            else
                for i,v in ipairs(ShaftMarket.tt) do
                    local id,item=i,v
                    if i==1 or i==3 then
                        local l=vgui.Create("DLabel",actions)
                        l:Dock(TOP) l:SetTall(26) l:SetFont("S_Bold_20") l:SetTextColor(pale)
                        l:SetText(i==1 and " Премиум" or " Прочие")
                    end
                    local b=action(actions,"",function() selectPage(2,id+2) end)
                    b.Paint=function(s,w,h)
                        if s:IsHovered() or category==id+2 then rect(0,0,w,h,Color(255,255,255,16)) end
                        draw.SimpleText(item.title,"S_Light_20",10,15,color_white,0,1)
                        draw.SimpleText(item.price.." "..(item.price==24 and "плюшки" or "плюшек"),"S_Light_15",10,20,pale)
                    end
                    f.ShaftCategories[i+2]=b
                end
            end
            menuRefresh()
            return
        end
        local titles=mode==1 and {[16]="Оружия",[2]="Аксессуары",[17]="Эффекты смерти",[9]="Эффекты на модель",[1]="Модели",[3]="Ножи"} or
            {[18]="Прочее",[1]="Разное",[2]="Аксессуары",[17]="Эффекты смерти",[3]="Эффекты на модель",[6]="Модели",[5]="Ножи",[9]="Оружия"}
        local order=mode==1 and {16,2,9,17,1,3} or {1,18,9,2,3,17,6,5}
        local visible={[1]=true}
        if mode==3 and state then
            visible[18]=state.tt and (state.tt.access or state.tt.premium)
            visible[2]=#state.items>0
            visible[17]=LocalPlayer():GetNWInt("shaft_gear_deathfx",0)>0
            visible[3]=LocalPlayer():GetNWInt("shaft_gear_fx",0)>0
            for _,k in ipairs(accessorySlots) do if LocalPlayer():GetNWInt("shaft_gear_"..k)>0 then visible[2]=true end end
            for _,g in ipairs(ShaftGoodsCatalog.firearms) do if LocalPlayer():GetNWInt("shaft_gear_gun_"..g[5])>0 then visible[9]=true end end
            for i,r in ipairs(state.cases) do
                for _,entry in ipairs(r.collection) do
                    local v=ShaftMarket.cases[i].drops[tonumber(entry.reward)]
                    visible[v.fx and 3 or v.model and 6 or (v.skin or v.path) and 5 or 1]=true
                end
            end
        end
        if not ShaftDeathEffectsEnabled and category==17 then category=1 end
        if mode==3 and not visible[category] then category=1 end
        for _,n in ipairs(order) do
            if (n~=17 or ShaftDeathEffectsEnabled) and (mode==1 or visible[n]) then
                local b=action(actions,titles[n],function() selectPage(mode,n) end)
                f.ShaftCategories[n]=b b.selected=category==n
            end
        end
        if mode==1 and category==1 then f.FilterModels(1) end
        menuRefresh()
    end
    for i,name in ipairs(names) do
        local n=i
        local b=action(bar,name,function() selectPage(n,n==3 and 2 or 1) end,i==3 and FILL or LEFT)
        b:SetWide(math.floor((f:GetWide()-12)*0.235)) tabs[i]=b
    end
    f.UpdateGoods=function() if mode==2 and category==7 then return end if mode==3 then selectPage(mode,category) elseif mode==2 then menuRefresh() end end
    f.SelectPage=selectPage
    selectPage(1,ShaftOpenKnives and 3 or 1)
    ShaftOpenKnives=nil
    ShaftShopRequest("state")
end

concommand.Add("shaft_knives",function()
    if IsValid(m_pnlPointshop) and m_pnlPointshop.SelectPage then
        m_pnlPointshop.SelectPage(1,3)
        m_pnlPointshop:MakePopup()
        return
    end
    ShaftOpenKnives=true
    RunConsoleCommand("tts_shop")
end)
