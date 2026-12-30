include("sh_mapvote.lua")
-- Shaft Minigames / Prop Hunt layout on Deathrun's mapvote protocol.
MV.Nominations={}
MV.Active=false
MV.VotingMapsNoVotes={}
MV.VotingMapList={}
local function rect(w,h,c)
    surface.SetDrawColor(c)
    surface.DrawRect(0,0,w,h)
end
local dark=Color(24,24,24,215)
local leader=Color(204,76,86)
local function row(parent,name,action)
    local b=vgui.Create("DButton",parent)
    b:Dock(TOP) b:DockMargin(4,0,4,4) b:SetTall(24)
    b:SetText("")
    b.Paint=function(s,w,h)
        rect(w,h,s.leading and leader or s:IsHovered() and Color(80,80,80) or dark)
        draw.SimpleText(name,"S_Regular_17",7,h/2,color_white,0,1)
        draw.SimpleText(s.count or "","S_Regular_17",w-8,h/2,color_white,2,1)
    end
    b.DoClick=action
    return b
end
function MV:OpenFullMapList(maps)
    if IsValid(self.menu) then self.menu:Remove() end
    local f=vgui.Create(".CCFrame")
    self.menu=f
    f:SetSize(math.min(500,ScrW()-20),math.min(620,ScrH()-20))
    f:SetTitle("Предложить карту   /   "..game.GetMap())
    f:Center() f:MakePopup()
    local search=vgui.Create("DTextEntry",f)
    search:Dock(TOP) search:DockMargin(4,4,4,6)
    search:SetPlaceholderText("Поиск по названию карты")
    local rtv=row(f,"Голосовать за смену карты   ·   !rtv",function()
        RunConsoleCommand("mapvote_rtv") f:Close()
    end)
    rtv:Dock(BOTTOM)
    local scroll=vgui.Create("DScrollPanel",f)
    scroll:Dock(FILL)
    table.sort(maps)
    function f:RefreshMaps()
        scroll:Clear()
        for _,map in ipairs(maps) do
            if map~=game.GetMap() and map:lower():find(search:GetValue():lower(),1,true) then
                local b=row(scroll,map,function() RunConsoleCommand("mapvote_nominate_map",map) end)
                if table.HasValue(MV.Nominations,map) then b.count="Предложена" end
            end
        end
    end
    search.OnValueChange=function() f:RefreshMaps() end
    f:RefreshMaps()
end
net.Receive("MapvoteSendAllMaps",function() MV:OpenFullMapList(net.ReadTable().maps) end)
net.Receive("MapvoteSyncNominations",function()
    MV.Nominations=net.ReadTable()
    if IsValid(MV.menu) then MV.menu:RefreshMaps() end
end)
function MV:OpenVotingPanel()
    if IsValid(self.VotingPanelDerma) then self.VotingPanelDerma:Remove() end
    local f=vgui.Create("DPanel")
    self.VotingPanelDerma=f
    f:DockPadding(0,29,0,0)
    f.Paint=function(_,w,h)
        rect(w,h,Color(20,20,20,140)) rect(w,25,color_black)
        draw.SimpleText("Голосование - "..string.ToMinutesSeconds(math.ceil(self.TimeLeft)),"S_Regular_17",8,12,color_white,0,1)
    end
end
function MV:RefreshVotingPanel()
    local f=self.VotingPanelDerma
    if not IsValid(f) then return end
    if not self.Active then f:Remove() self.VotingPanelDerma=nil return end
    local maps=table.GetKeys(self.VotingMapList)
    table.RemoveByValue(maps,game.GetMap())
    table.sort(maps)
    local signature=table.concat(maps,"|").."#"..tostring(self.VotingMapList[game.GetMap()]~=nil)
    local reuse=f.signature==signature
    if not reuse then
        f:Clear()
        f.rows={}
        f.signature=signature
    end
    self.VotingMapsNoVotes={}
    local high=0
    for _,count in pairs(self.VotingMapList) do high=math.max(high,count) end
    local function add(i,map,label)
        self.VotingMapsNoVotes[i]=map
        local b=f.rows[i]
        if not IsValid(b) then
            b=row(f,i..".   "..label,function() RunConsoleCommand("mapvote_vote",map) end)
            f.rows[i]=b
        end
        b.count=self.VotingMapList[map]
        b.leading=high>0 and b.count==high
    end
    for i,map in ipairs(maps) do add(i,map,map) end
    if self.VotingMapList[game.GetMap()] then add(9,game.GetMap(),"Продолжить играть на этой карте") end
    f:SetSize(math.min(376,ScrW()-8),29+28*table.Count(self.VotingMapList))
    f:SetPos(4,math.floor((ScrH()-f:GetTall())/2))
end
hook.Add("OnScreenSizeChanged","ShaftVoteLayout",function()
    if MV.Active and IsValid(MV.VotingPanelDerma) then MV:RefreshVotingPanel() end
end)
net.Receive("MapvoteUpdateMapList",function()
    MV.VotingMapList=net.ReadTable()
    MV:RefreshVotingPanel()
end)
local down={}
net.Receive("MapvoteSetActive",function()
    MV.Active=tobool(net.ReadBit())
    MV.VotingMapList=net.ReadTable()
    MV.TimeLeft=net.ReadFloat()
    MV.deadline=CurTime()+MV.TimeLeft
    if MV.Active then
        for i=1,9 do down[i]=input.IsKeyDown(KEY_1+i-1) or input.IsKeyDown(KEY_PAD_1+i-1) end
        MV.nextKey,MV.lastKey=nil,nil
        MV:OpenVotingPanel()
    end
    MV:RefreshVotingPanel()
end)
-- PlayerBindPress consumes slot commands before the weapon selector.
-- Raw key edges also cover unbound keys and a visible scoreboard cursor.
local typing=false
hook.Add("StartChat","ShaftVoteChat",function() typing=true end)
hook.Add("FinishChat","ShaftVoteChat",function() typing=false end)
local function vote(i)
    if not MV.Active or MV.TimeLeft<=0 or typing or gui.IsGameUIVisible() or gui.IsConsoleVisible() then return end
    local focus=vgui.GetKeyboardFocus()
    if IsValid(focus) and focus.GetValue then return end
    local map=MV.VotingMapsNoVotes[i]
    if not map then return end
    if MV.lastKey~=i or (MV.nextKey or 0)<=RealTime() then
        MV.lastKey=i MV.nextKey=RealTime()+.18
        RunConsoleCommand("mapvote_vote",map)
    end
    return true
end
hook.Add("PlayerBindPress","ShaftVoteSlots",function(_,bind,pressed)
    if not MV.Active or not pressed then return end
    local i=tonumber(bind:match("^slot([1-9])$"))
    if i then return vote(i) end
end)
hook.Add("PlayerButtonDown","ShaftVoteNumbers",function(p,key)
    if not MV.Active or p~=LocalPlayer() or not IsFirstTimePredicted() then return end
    if key>=KEY_1 and key<=KEY_9 then vote(key-KEY_1+1)
    elseif key>=KEY_PAD_1 and key<=KEY_PAD_9 then vote(key-KEY_PAD_1+1) end
end)
hook.Add("Think","MapvoteReceiveKeys",function()
    if not MV.Active then return end
    MV.TimeLeft=math.max(0,MV.deadline-CurTime())
    if MV.TimeLeft<=0 then MV.Active=false MV:RefreshVotingPanel() return end
    for i=1,9 do
        local held=input.IsKeyDown(KEY_1+i-1) or input.IsKeyDown(KEY_PAD_1+i-1)
        if held and not down[i] then vote(i) end
        down[i]=held
    end
end)
