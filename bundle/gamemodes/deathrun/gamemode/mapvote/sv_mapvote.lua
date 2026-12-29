util.AddNetworkString("ShaftSystemText")
function DR:ShaftSystemText(msg,recipient)
    net.Start("ShaftSystemText")
    net.WriteString(msg)
    if recipient then net.Send(recipient) else net.Broadcast() end
end
local previousVote=MV
include("sh_mapvote.lua")
util.AddNetworkString("MapvoteUpdateMapList")
util.AddNetworkString("MapvoteSendAllMaps")
util.AddNetworkString("MapvoteSetActive")
util.AddNetworkString("MapvoteSyncNominations")

MV.MapList = {}
MV.Players = {} -- store each player's vote - {Player, Map}
MV.PlayerNominations = {}
MV.Nominations = {}

MV.Active = false
MV.TimeLeft = MV.VotingTime

MV.LoadTime = CurTime()
if previousVote and previousVote.LoadTime then
    for _,k in ipairs({"LoadTime","Active","TimeLeft","Changing","MapList","Players","Nominations","PlayerNominations"}) do
        if previousVote[k]~=nil then MV[k]=previousVote[k] end
    end
end

local defaultFlags = FCVAR_SERVER_CAN_EXECUTE + FCVAR_REPLICATED + FCVAR_NOTIFY + FCVAR_ARCHIVE

if not file.Exists("map_statistics.txt", "DATA") then
	file.Write("map_statistics.txt","[]")
end

MV.MapStats = util.JSONToTable( file.Read("map_statistics.txt", "DATA") )

hook.Add("DeathrunBeginPrep", "RecordMapStats", function() -- increment stats by 1 each time a round is played on the map
	local map = game.GetMap()
	MV.MapStats[map] = MV.MapStats[map] or #player.GetAllPlaying()
	MV.MapStats[map] = MV.MapStats[map] + #player.GetAllPlaying()
	file.Write("map_statistics.txt", util.TableToJSON( MV.MapStats ) )
end)

--commands
concommand.Add("mapvote_list_maps", function(ply, cmd, args)

	if DR:CanAccessCommand(ply, cmd) then

		net.Start("MapvoteSendAllMaps")
		net.WriteTable({
			maps = MV:GetGoodMaps(),
			action = "openlist"
		})
		net.Send( ply )

	end

end)

DR:AddChatCommand("nominate", function( ply )
	ply:ConCommand( "mapvote_list_maps" )
end)
DR:AddChatCommandAlias("nominate", "maps")

function MV:SyncMapList()
	net.Start( "MapvoteUpdateMapList" )
	net.WriteTable( MV.MapList )
	net.Broadcast()
end

function MV:GetGoodMaps()
    local pool=include("shaft_local/maps.lua")
    local good={}
    for _,name in ipairs(pool) do
        if file.Exists("maps/"..name..".bsp","GAME") then good[#good+1]=name end
    end
    return good
end

function MV:UpdateMapVote()

	net.Start("MapvoteUpdateMapList")
	net.WriteTable( MV.MapList )
	net.Broadcast()
end

function MV:BeginMapVote()
    if self.Active or self.Changing then return end
    local available=self:GetGoodMaps()
    local extend=table.HasValue(available,game.GetMap())
    table.RemoveByValue(available,game.GetMap())
    self.Players={}
    self.MapList={}
    local function add(map)
        if table.Count(self.MapList)>=math.min(8,self.MaxMaps) then return end
        if table.HasValue(available,map) then self.MapList[map]=0 end
    end
    for _,map in ipairs(self.Nominations) do add(map) end
    table.Shuffle(available)
    for _,map in ipairs(available) do add(map) end
    if extend then self.MapList[game.GetMap()]=0 end
    self.Active=true
    self.TimeLeft=self.VotingTime
    self:SendBallot()
end

function MV:SendBallot(ply)
    net.Start("MapvoteSetActive")
    net.WriteBit(self.Active)
    net.WriteTable(self.Active and self.MapList or {})
    net.WriteFloat(self.TimeLeft)
    if ply then net.Send(ply) else net.Broadcast() end
end

hook.Add("PlayerInitialSpawn","ShaftVoteJoin",function(ply)
    if MV.Active then MV:SendBallot(ply) end
end)

function MV:StopMapVote()
    self.Active=false
    self.TimeLeft=0
    self:SendBallot()
end

function MV:Winner()
    local best,choices=0,{}
    for map,n in pairs(self.MapList) do
        if n>best then choices={} best=n end
        if n==best and (n>0 or map~=game.GetMap()) then table.insert(choices,map) end
    end
    if #choices==0 then return game.GetMap() end
    return table.Random(choices)
end

function MV:FinishMapVote()
    if not self.Active then return end
    local win=self:Winner()
    self:StopMapVote()
    if win==game.GetMap() then
        self.Players,self.PlayerNominations,self.Nominations={},{},{}
        self.LoadTime=CurTime()
        for _,p in ipairs(player.GetAll()) do p.WantsRTV=false end
        net.Start("MapvoteSyncNominations")
        net.WriteTable({})
        net.Broadcast()
        hook.Run("ShaftMapExtended")
        DR:ShaftSystemText("Выбрано продолжение игры на данной карте.")
        return
    end
    self.Changing=true
    DR:ShaftSystemText("Выбрана карта "..win..". Смена через 5 секунд.")
    timer.Simple(5,function() DR:ShaftSystemText("Смена карты...") RunConsoleCommand("changelevel",win) end)
end

timer.Create("MapvoteCountdownTimer", 0.2, 0, function()
	if MV.Active == true then
		MV.TimeLeft = MV.TimeLeft - 0.2
		if MV.TimeLeft < 0 then
			MV:FinishMapVote()
		end
	end
end)

concommand.Add("mapvote_begin_mapvote", function(ply, cmd, args)

	if DR:CanAccessCommand(ply, cmd) then

		if not hook.Call("DeathrunStartMapvote", nil, ROUND:GetRoundsPlayed()) then
			MV:BeginMapVote()
		end

	end
end)

function MV:CastVote(uid,map)
    if not self.Active or (map and self.MapList[map]==nil) then return false end
    local old=self.Players[uid]
    if old==map then return true end
    if old then self.MapList[old]=self.MapList[old]-1 end
    self.Players[uid]=map
    if map then self.MapList[map]=self.MapList[map]+1 end
    self:UpdateMapVote()
    return true
end

local function voter(p)
    return p:IsBot() and "bot:"..p:UserID() or p:SteamID()
end
hook.Add("PlayerDisconnected","ShaftVoteLeave",function(ply)
    local id=voter(ply)
    MV:CastVote(id,nil)
    if MV.PlayerNominations[id] then
        MV.PlayerNominations[id]=nil
        MV.Nominations={}
        for _,map in pairs(MV.PlayerNominations) do
            if not table.HasValue(MV.Nominations,map) then table.insert(MV.Nominations,map) end
        end
        net.Start("MapvoteSyncNominations")
        net.WriteTable(MV.Nominations)
        net.Broadcast()
    end
end)

concommand.Add("mapvote_vote",function(ply,cmd,args)
    if not IsValid(ply) or not MV.Active or not DR:CanAccessCommand(ply,cmd) then return end
    if not args[1] or not MV:CastVote(voter(ply),args[1]) then
        DR:ShaftSystemText("Выберите карту.",ply)
    end
end)

concommand.Add("mapvote_nominate_map", function(ply, cmd, args)

	if DR:CanAccessCommand(ply, cmd) then
		if args[1] then
			local nom = args[1]


			if not ply.LastNom or ply.LastNom + 1 < CurTime() then
					
				if not table.HasValue( MV:GetGoodMaps(), nom ) then
					DR:ShaftSystemText("Такая карта в маппуле отсутствует.",ply)
					return
				end

				if nom == game.GetMap() then
					DR:ShaftSystemText("Нельзя выдвинуть карту, на которой вы играете.",ply)
					return
				end

				MV.PlayerNominations[voter(ply)] = nom

				MV.Nominations = {}
				for k,v in pairs( MV.PlayerNominations ) do
					if not table.HasValue( MV.Nominations, v ) then
						table.insert( MV.Nominations, v )
					end
				end
        
				ply.LastNom = CurTime()

				DR:ShaftSystemText(ply:Nick()..(ply:GetNWBool("shaft_woman") and " выдвинула " or " выдвинул ")..nom.." для голосования!")

				net.Start("MapvoteSyncNominations")
				net.WriteTable( MV.Nominations )
				net.Broadcast()

			else
				DR:ShaftSystemText("Подождите 1 секунду прежде чем выдвинуть новую карту.",ply)
			end
		end
	end

end)

-- RTV Features

local RTVRatio = CreateConVar("mapvote_rtv_ratio", 0.5, defaultFlags, "The ratio between votes and players in order to initiate a mapvote.")

function MV:CheckRTV( suppress )

	if MV.Active then return end

	local votes = 0
	local humans = player.GetHumans()
	local numplayers = #humans
	if numplayers==0 then return end

	for k,v in ipairs(humans) do
		v.WantsRTV = v.WantsRTV or false
		if v.WantsRTV == true then
			votes = votes + 1
		end
	end

	local ratio = votes/numplayers
	if ratio > RTVRatio:GetFloat() then
		if not hook.Call("DeathrunStartMapvote", nil, ROUND:GetRoundsPlayed()) then
			MV:BeginMapVote()
		end
		DR:ShaftSystemText("Предел голосов достигнут. Запуск голосования")
	else

		local needed = math.floor(RTVRatio:GetFloat() * numplayers) - votes + 1
		if not suppress then
			DR:ShaftSystemText(tostring(needed).." осталось для того чтобы сменить карту. Введите !rtv чтобы проголосовать.")
		end
	end

end

local function requestRTV(p)
    if not IsValid(p) or p:IsBot() then return end
    local now=CurTime()
    -- The normal chat dispatcher and the plain-text fallback may both fire.
    if (p.ShaftNextRTV or 0)>now then return end
    p.ShaftNextRTV=now+0.5
    if not DR:CanAccessCommand(p,"mapvote_rtv") then
        return p:DeathrunChatPrint("Нет доступа к голосованию.")
    end
    if MV.Changing then return p:DeathrunChatPrint("Карта уже меняется.") end
    if MV.Active then
        MV:SendBallot(p)
        return p:DeathrunChatPrint("Голосование уже идёт.")
    end
    local wait=math.ceil(MV.LoadTime+60-now)
    if wait>0 then
        return p:DeathrunChatPrint("Голосование за смену карты будет доступно через "..wait.." сек.")
    end
    local repeated=p.WantsRTV
    p.WantsRTV=true
    MV:CheckRTV(repeated)
    if repeated and not MV.Active then p:DeathrunChatPrint("Ваш голос уже учтён.") end
end

concommand.Add("mapvote_rtv",requestRTV)
DR:AddChatCommand("rtv",requestRTV)
hook.Add("PlayerSay","CheckRTVChat",function(ply,text)
    local command=text:lower():match("^%s*([!/]?rtv)%s*$")
    if command then
        requestRTV(ply)
        if command=="/rtv" then return "" end
    elseif text=="nominate" or text=="maps" then
        ply:ConCommand("mapvote_list_maps")
    end
end)
