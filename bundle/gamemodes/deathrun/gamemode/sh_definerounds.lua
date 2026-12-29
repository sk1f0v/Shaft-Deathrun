ROUND_WAITING = 3
ROUND_PREP = 4
ROUND_PREPARING = ROUND_PREP
ROUND_ACTIVE = 5
ROUND_OVER = 6
ROUND_ENDING = ROUND_OVER

-- win constants
WIN_STALEMATE = 1
WIN_RUNNER = TEAM_RUNNER
WIN_DEATH = TEAM_DEATH

local defaultFlags = FCVAR_SERVER_CAN_EXECUTE + FCVAR_REPLICATED + FCVAR_NOTIFY + FCVAR_ARCHIVE

RoundDuration = CreateConVar("deathrun_round_duration", 60*5, defaultFlags, "How many seconds each round should last, not including preptime.")
PrepDuration = CreateConVar("deathrun_preptime_duration", 5, defaultFlags, "How many seconds preptime should go for.")
FinishDuration = CreateConVar("deathrun_finishtime_duration", 10, defaultFlags, "How many seconds to wait before starting a new round.")
DeathRatio = CreateConVar("deathrun_death_ratio", 0.15, defaultFlags, "What fraction of players are Deaths.")
RoundLimit = CreateConVar("deathrun_round_limit", 10, defaultFlags, "How many rounds to play before changing the map.")
DeathMax = CreateConVar("deathrun_max_deaths", 64, defaultFlags, "Maximum amount of players on the Death team at any given time.")

CreateConVar("deathrun_autoslay_delay", 90, defaultFlags, "How long to wait after a start of a round before slaying all the AFKs.")


-- for the round timer
-- have a shared ROUND_TIMER variable which continuously counts down each 0.2 second
-- timer going every 0.2s updating ROUND_TIMER so we have a precision of 1/5th of a second ?????
-- network each time the timer is set, but calculate the timer on server and client individually

ROUND_TIMER = ROUND_TIMER or 0

function ROUND:GetTimer() 
	return ROUND_TIMER or 0
end

timer.Create("DeathrunRoundTimerCalculate", 0.2, 0, function()
	ROUND_TIMER = ROUND_TIMER - 0.2
	if ROUND_TIMER < 0 then ROUND_TIMER = 0 end
end)

if SERVER then
	util.AddNetworkString("DeathrunSyncRoundTimer")
	util.AddNetworkString("DeathrunSendMVPs")
	function ROUND:SyncTimer()
		net.Start("DeathrunSyncRoundTimer")
		net.WriteInt( ROUND:GetTimer(), 16 )
		net.Broadcast()
	end
	function ROUND:SyncTimerPlayer( ply )
		net.Start("DeathrunSyncRoundTimer")
		net.WriteInt( ROUND:GetTimer(), 16 )
		net.Send( ply )
	end
	function ROUND:SetTimer( s )
		ROUND_TIMER = s
		ROUND:SyncTimer()
	end
else
	net.Receive("DeathrunSyncRoundTimer", function( len, ply )
		ROUND_TIMER = net.ReadInt( 16 )
	end)
end

-- Persist only within this map. The delayed vote and extension hook must
-- share the same state even if the gamemode is refreshed between them.
ROUND.ShaftProgress=ROUND.ShaftProgress or {
    played=ROUND.GetRoundsPlayed and ROUND:GetRoundsPlayed() or 0,
    waiting=ROUND:GetCurrent()==ROUND_OVER and MV and MV.Active or false
}
local progress=ROUND.ShaftProgress
hook.Add("ShaftMapExtended","ShaftResetRounds",function()
    progress.played=0
    if progress.waiting and ROUND:GetCurrent()==ROUND_OVER then
        ROUND:RoundSwitch(ROUND_WAITING)
    end
    progress.waiting=false
end)

function ROUND:GetRoundsPlayed()
	return progress.played
end

local drawTeams = SERVER and include("shaft_local/teams.lua")
-- Keep the session across Lua refreshes, never persist privileges to disk.
local upgradingSolo=SERVER and ROUND.SetShaftSolo and not ShaftSoloSession
ShaftSoloSession=ShaftSoloSession or {}
local solo=ShaftSoloSession
local function canSolo(p)
    return SERVER and IsValid(p) and p:IsPlayer() and not p:IsBot()
        and p:IsFullyAuthenticated() and p:IsSuperAdmin()
end

-- A live update from the old script loses its local owner reference.
-- Carry over only an already running, authenticated single-runner round.
if upgradingSolo and (ROUND:GetCurrent()==ROUND_ACTIVE or ROUND:GetCurrent()==ROUND_PREP) then
    local all=player.GetAll()
    if #all==1 and canSolo(all[1]) and all[1]:Team()==TEAM_RUNNER and not all[1]:ShouldStaySpectating() then
        solo.owner,solo.round=all[1],all[1]
    end
end

local function activeSolo(playing)
    if solo.owner and not canSolo(solo.owner) then solo.owner=nil end
    if #playing==1 and playing[1]==solo.owner then return solo.owner end
end

local function enoughPlayers(playing)
    return activeSolo(playing)~=nil or #playing>=2
end

local function startIfReady()
    if ROUND:GetCurrent()~=ROUND_WAITING or not enoughPlayers(player.GetAllPlaying()) then return end
    timer.Remove("DeathrunWaitingStateCheck")
    ROUND:RoundSwitch(ROUND_PREP)
end

if SERVER then
    function ROUND:SetShaftSolo(p,mode)
        if not canSolo(p) then return end
        mode=tostring(mode or "toggle")
        if mode=="" or mode=="toggle" then mode=solo.owner==p and "0" or "1" end
        if mode=="1" then
            local playing=player.GetAllPlaying()
            if #playing~=1 or playing[1]~=p then
                return p:DeathrunChatPrint("Для одиночного запуска нужно быть единственным участником игры.")
            end
            solo.owner=p
            startIfReady()
            p:DeathrunChatPrint("Одиночный запуск включён.")
        elseif mode=="0" then
            solo.owner=nil
            if solo.round and (self:GetCurrent()==ROUND_PREP or self:GetCurrent()==ROUND_ACTIVE) then
                self:RoundSwitch(ROUND_WAITING)
                startIfReady()
            end
            p:DeathrunChatPrint("Одиночный запуск выключен.")
        else
            p:DeathrunChatPrint("Укажите 1 для включения или 0 для выключения.")
        end
    end
    hook.Add("PlayerDisconnected","ShaftResetMinimum",function(p)
        if solo.owner==p then solo.owner=nil end
    end)
end

hook.Add("PlayerInitialSpawn", "DeathrunCleanupSinglePlayer", function( ply )
	ROUND:SyncTimerPlayer( ply )
	if #player.GetAll() <= 1 then
		game.CleanUpMap()
		DR:ChatBroadcast("Карта очищена.")
	end
end)
ROUND:AddState( ROUND_WAITING,
	function()
		print("Round State: WAITING")

		hook.Call("DeathrunBeginWaiting", nil )

		if SERVER then
            timer.Remove("DeathrunAutoslay")
            solo.round=nil
            ROUND:SetTimer(0)
			for k,ply in ipairs(player.GetAllPlaying()) do
				ply:StripWeapons()
				ply:StripAmmo()
				ply:SetTeam( TEAM_RUNNER )
				ply:Spawn()
			end

			timer.Create("DeathrunWaitingStateCheck", 5, 0, startIfReady)
		end

	end,
	function()
	--thinking
	end,
	function()
		print("Exiting: WAITING")
	end
)
ROUND:AddState( ROUND_PREP,
	function()
		print("Round State: PREP")
		hook.Call("DeathrunBeginPrep", nil )
		if CLIENT then
			if GetConVar("deathrun_round_cues"):GetBool() == true then
				surface.PlaySound("ui/achievement_earned.wav") -- round start cue
			end
		end

		if SERVER then

			game.CleanUpMap()

			timer.Create("ShaftRoundPreparation",PrepDuration:GetInt(),1,function()
                if ROUND:GetCurrent()~=ROUND_PREP then return end
                local current=player.GetAllPlaying()
                if not enoughPlayers(current) or solo.round~=activeSolo(current) then
                    ROUND:RoundSwitch(ROUND_WAITING)
                    startIfReady()
                    return
                end
				ROUND:RoundSwitch( ROUND_ACTIVE )
			end)

			ROUND:SetTimer( PrepDuration:GetInt() )

			local playing = player.GetAllPlaying()
            solo.round=activeSolo(playing)
            local previous = ShaftPreviousKillers or {}
            for _,ply in ipairs(playing) do
                if ply:Team()==TEAM_DEATH then previous[ply]=true end
                ply:KillSilent()
                ply:SetTeam(TEAM_RUNNER)
            end
            local deaths, runners
            deaths, runners, ShaftPreviousKillers = drawTeams(playing, DeathRatio:GetFloat(), DeathMax:GetInt(), previous)

            --now, spawn all deaths
			for k,death in ipairs( deaths ) do
				death:StripWeapons()
				death:StripAmmo()

				death:SetTeam( TEAM_DEATH )
				death:Spawn()
			end

			--now, spawn all runners
			for k,runner in ipairs( runners ) do
				runner:StripWeapons()
				runner:StripAmmo()

				runner:SetTeam( TEAM_RUNNER )
				runner:Spawn()
			end

			-- make sure nobody is dead??????
			for k,v in ipairs(player.GetAllPlaying()) do
				if not v:Alive() then
					v:Spawn()
				end
			end

		end
	end,
	function()

	end,
	function()
		print("Exiting: PREP")
        if SERVER then timer.Remove("ShaftRoundPreparation") end
	end
)
ROUND:AddState( ROUND_ACTIVE,
	function()
		print("Round State: ACTIVE")
		hook.Call("DeathrunBeginActive", nil )
		if SERVER then
			DR:ShaftSystemText("Новый раунд начался.")
			ROUND:SetTimer( GetConVarNumber("deathrun_round_duration") )

			timer.Create("DeathrunAutoslay", GetConVarNumber("deathrun_autoslay_delay") + 5, 1, function()
				for k,v in ipairs(player.GetAllPlaying()) do
					local idletime = DR:CheckIdleTime( v )
					if idletime > GetConVarNumber("deathrun_autoslay_delay") then
						net.Start("DeathrunSpectatorNotification")
						net.Send( v )
						v:ConCommand("deathrun_spectate_only 1")
					end
				end
			end)
		end
	end,
	function()
		if SERVER then
			local playing = player.GetAllPlaying()

            local ready=enoughPlayers(playing)
            local currentSolo=activeSolo(playing)
            if solo.round and solo.round==currentSolo then
                if solo.round.HasFinishedMap then ROUND:FinishRound(WIN_RUNNER)
                elseif not solo.round:Alive() then ROUND:FinishRound(WIN_DEATH)
                elseif ROUND:GetTimer()<=0 then ROUND:FinishRound(WIN_STALEMATE) end
                return
            end
            if solo.round or not ready or currentSolo then
				ROUND:RoundSwitch( ROUND_WAITING )
                startIfReady()
				return
			end
			local deaths = {}
			local runners = {}

			for k,v in ipairs( playing ) do
				if v:Alive() then
					if v:Team() == TEAM_RUNNER then
						table.insert(runners, v)
					elseif v:Team() == TEAM_DEATH then
						table.insert( deaths, v )
					end
				end
			end

			if (#deaths == 0 and #runners == 0) or ROUND:GetTimer() == 0 then
				ROUND:FinishRound( WIN_STALEMATE )
			elseif #deaths == 0 then
				ROUND:FinishRound( WIN_RUNNER )
			elseif #runners == 0 then
				ROUND:FinishRound( WIN_DEATH )
			end

		end
	end,
	function()
		print("Exiting: ACTIVE")
        if SERVER then timer.Remove("DeathrunAutoslay") end
	end
)
ROUND:AddState( ROUND_OVER,
	function()
		print("Round State: OVER")
		hook.Call("DeathrunBeginOver", nil )
		progress.played = progress.played + 1
		if SERVER then
			if not hook.Call("DeathrunShouldMapSwitch", nil, progress.played) and ( progress.played < GetConVarNumber("deathrun_round_limit") ) then
                local function roundCount(n,plural,singular)
                    local last=n%10
                    if n%100<11 or n%100>14 then
                        if last==1 then return singular.." "..n.." раунд." end
                        if last>=2 and last<=4 then return plural.." "..n.." раунда." end
                    end
                    return plural.." "..n.." раундов."
                end
                DR:ChatBroadcast(roundCount(progress.played,"Прошло","Прошёл").." "..roundCount(RoundLimit:GetInt()-progress.played,"Осталось","Остался"))
				ROUND:SetTimer(GetConVarNumber("deathrun_finishtime_duration") )
				timer.Simple(GetConVarNumber("deathrun_finishtime_duration") , function()
					if ROUND:GetCurrent()==ROUND_OVER then
                        ROUND:RoundSwitch(enoughPlayers(player.GetAllPlaying()) and ROUND_PREP or ROUND_WAITING)
                    end
				end)
			else
				DR:ShaftSystemText("Достигнут лимит раундов. Запуск голосования.")
				progress.waiting=true
                timer.Simple(3, function()
                    if not progress.waiting or ROUND:GetCurrent()~=ROUND_OVER then return end
                    if not hook.Call("DeathrunStartMapvote", nil, progress.played) then
						MV:BeginMapVote()
					end
				end)
			end
		end
	end,
	function()
	--thinking
	end,
	function()
		print("Exiting: OVER")
	end
)

if SERVER then

	hook.Add("PlayerDeath", "DeathrunMVPs", function(ply, inflictor, attacker)
		if attacker:IsPlayer() then
			attacker.KillsThisRound = attacker.KillsThisRound or 0
			if ply ~= attacker then
				attacker.KillsThisRound = attacker.KillsThisRound + 1
			end
		end
	end)

	hook.Add("DeathrunBeginActive", "DeathrunMVPs", function()
		for k,v in ipairs( player.GetAll() ) do
			v.KillsThisRound = 0
		end
	end)

	function ROUND:FinishRound( winteam )
		if self:GetCurrent()~=ROUND_ACTIVE then return end
		ROUND:RoundSwitch( ROUND_OVER )
        DR:ChatBroadcast("Раунд закончился! "..(winteam==WIN_RUNNER and "Раннеры победили!" or winteam==WIN_DEATH and "Убийцы победили!" or "Ничья!"))
		--calculate MVPs
		net.Start("DeathrunSendMVPs")

		local mvps = {}

		local mostkills = 0
		local mostkillsmvp = nil

		local players = player.GetAll()

		for k,v in ipairs( players ) do
			if v:Team() == winteam then
				if v:Alive() then
					table.insert(mvps,v:Nick().." survived the round!")
				end
				if v.KillsThisRound > mostkills then
					mostkills = v.KillsThisRound
					mostkillsmvp = v
				end
			end
		end

		if mostkillsmvp and winteam == TEAM_RUNNER then
			table.insert(mvps, mostkillsmvp:Nick().." got ".. (mostkills) ..(mostkills > 1 and " kills!" or " kill!") )
		end

		local data = {}
		data.mvps = table.Copy(mvps)
		data.duration = GetConVarNumber("deathrun_finishtime_duration")  -- how long we want to show this screen for, in seconds (temporary?)
		data.winteam = winteam

		net.WriteTable( data )
		net.Broadcast()

		hook.Call("DeathrunRoundWin", nil, winteam)

		-- compatibility
		hook.Call("OnRoundSet", nil, ROUND_OVER, winteam ~= WIN_STALEMATE and winteam or 123)
	end

	--initial round

	hook.Add("InitPostEntity", "DeathrunInitialRoundState", function()
		ROUND:RoundSwitch( ROUND_WAITING )
	end)
end

CreateConVar("deathrun_finish_balloons", "12", defaultFlags, "How many balloons to spawn when the player finishes the map?")

hook.Add("DeathrunPlayerFinishMap", "Balloons", function( ply )
	if GetConVarNumber("deathrun_finish_balloons") > 0 then
		for i = 1, GetConVarNumber("deathrun_finish_balloons") do

			local dir = Vector( math.random(-100,100),math.random(-100,100),math.random(-100,100) )
			dir:Normalize()

			local balloon = ents.Create("ent_deathrun_balloon")
			balloon:Spawn()
			balloon:SetAngles( Angle(0, math.random(-180,180), 0 ) )

			local td = {
				start = ply:GetShootPos(),
				endpos = ply:GetShootPos() + dir * 92,
				filter = ply,
				mins = balloon:OBBMins(),
				maxs = balloon:OBBMaxs(),
			}

			local tr = util.TraceHull( td )

			if tr.HitPos:Distance( td.start ) > 30 then
				balloon:SetPos( tr.HitPos )
				balloon:GetPhysicsObject():ApplyForceCenter( dir * 2.5 )
			else
				balloon:Remove()
			end

		end
	end

end)
