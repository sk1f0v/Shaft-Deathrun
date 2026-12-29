include("sh_zone.lua")

function ZONE:Save()

	local map = game.GetMap()
	local path = "deathrun/zones/"..map..".txt"

	local manual={}
    for name,z in pairs(self.zones) do
        if not string.StartWith(name,"shaft_auto_") then manual[name]=z end
    end
    local json = util.TableToJSON(manual)
	file.Write( path, json )

	print("Zones were saved.")

end

function ZONE:Load()

	local map = game.GetMap()
	local path = "deathrun/zones/"..map..".txt"

	if not file.Exists("deathrun/zones", "DATA") then
		file.CreateDir("deathrun/zones")
	end

	if not file.Exists( path, "DATA" ) then
		file.Write( path, "{}" )
	end

	local json = file.Read(path,"DATA")
	local tab = util.JSONToTable( json ) or {}

	self.zones = table.Copy( tab )

	print("Zones were loaded.")

end

if not ZONE.zones then ZONE:Load() end

function ZONE:Create( name, pos1, pos2, color, type, force )

	if not istable(self.zones[name]) or next(self.zones[name]) == nil or force then -- empty table
		self.zones[name] = {}

		self.zones[name].pos1 = pos1
		self.zones[name].pos2 = pos2
		self.zones[name].color = color
		self.zones[name].type = type

		self:Save()

		return true
	end

	return false

end

function ZONE:ZoneData( name )
	return self.zones[name] or false
end

function ZONE:GetPlayerInZone( name )
	return ply.InZones and ply.InZones[name]
end

function ZONE:GetPlayerInZoneType( ply, t )
	for k,v in pairs( ply.InZones or {} ) do
		if self.zones[ k ] and v == true then
			if type(t) == "string" then
				if self.zones[ k ].type == t then
					return true
				end
			elseif type(t) == "table" then
				for _,j in ipairs( t ) do
					if self.zones[ k ].type == j then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Test every tick. Sweep the hull between samples, excluding teleport jumps.
local last=setmetatable({},{__mode="k"})
hook.Add("PlayerSpawn","ShaftResetSweep",function(p) last[p]=nil p.InZones={} end)
local bounds=setmetatable({},{__mode="k"})
local function zoneBounds(z)
    local b=bounds[z]
    local a,c=z.pos1,z.pos2
    if not b or b.a~=a or b.c~=c then
        local lo,hi=VectorMinMax(a,c)
        b={a=Vector(a.x,a.y,a.z),c=Vector(c.x,c.y,c.z),lo=lo,hi=hi}
        bounds[z]=b
    end
    return b.lo,b.hi
end
function ZONE:Tick()
    for _,p in ipairs(player.GetAll()) do
        local pos=p:GetPos()
        local prev=last[p]
        last[p]=p:Alive() and pos or nil
        p.InZones=p.InZones or {}
        local mins,maxs=p:OBBMins(),p:OBBMaxs()
        local a,b=pos+mins,pos+maxs
        for name,z in pairs(self.zones) do
            if z.type then
                local lo,hi=zoneBounds(z)
                local inside=(a.x<=hi.x and b.x>=lo.x and a.y<=hi.y and b.y>=lo.y and a.z<=hi.z and b.z>=lo.z)
                    or (pos.x>lo.x and pos.x<hi.x and pos.y>lo.y and pos.y<hi.y and pos.z+50>lo.z and pos.z+50<hi.z)
                local was=p.InZones[name]
                local crossed=false
                -- A valid sweep cannot span more than 256 units on any axis.
                if z.type=="end" and not inside and not was and prev and not p.HasFinishedMap
                    and a.x<=hi.x+256 and b.x>=lo.x-256 and a.y<=hi.y+256 and b.y>=lo.y-256
                    and a.z<=hi.z+256 and b.z>=lo.z-256 then
                    local delta=pos-prev
                    local dist=delta:LengthSqr()
                    if dist>0 and dist<=256*256 then
                        local limit=p:GetVelocity():Length()*engine.TickInterval()*1.6+8
                        if dist<=limit*limit then
                            crossed=util.IntersectRayWithOBB(prev,delta,vector_origin,angle_zero,lo-maxs,hi-mins)~=nil
                        end
                    end
                end
                p.InZones[name]=inside
                if (inside or crossed) and not was then hook.Run("DeathrunPlayerEnteredZone",p,name,z) end
                if inside then hook.Run("DeathrunPlayerInsideZone",p,name,z)
                elseif was or crossed then hook.Run("DeathrunPlayerExitedZone",p,name,z) end
            end
        end
    end
end

hook.Add("Tick", "ZoneTick", function() ZONE:Tick() end)

util.AddNetworkString("ZoneSendZones")
function ZONE:SendZones( ply )
	net.Start("ZoneSendZones")
	net.WriteTable( self.zones )
	net.Send( ply )
end

function ZONE:BroadcastZones()
	net.Start("ZoneSendZones")
	net.WriteTable( self.zones )
	net.Broadcast()
end

hook.Add("PlayerSpawn", "ZoneSendZonesSpawn", function( ply )
	ZONE:SendZones( ply )
end)

-- add some concommands for creating zones
concommand.Add("zone_create", function(ply, cmd, args) -- e.g. zone_create endmap end
	if DR:CanAccessCommand(ply, cmd) and #args == 2 then
		if ZONE:Create(args[1], Vector(0,0,0), Vector(0,0,0), Color(255,255,255), args[2], ply.LastZoneDenied == args[1]) then
			ZONE:BroadcastZones()
			DR:SafeChatPrint( ply, "Created zone '"..args[1].."' of type '"..args[2].."'")
			ply.LastZoneDenied = nil
		else
			DR:SafeChatPrint( ply, "There already exists a zone named '"..args[1].."'. Please delete it first!\nIf you wish to overwrite it run this command again")
			ply.LastZoneDenied = args[1]
		end
	end
end)
DR:AddChatCommand("createzone", function(ply, args)
	ply:ConCommand("zone_create "..(args[1] or "").." "..(args[2] or "") )
end)

concommand.Add("zone_remove", function(ply, cmd, args) -- e.g. zone_create endmap end
	if DR:CanAccessCommand(ply, cmd) and #args == 1 then
		ZONE.zones[args[1]] = nil
		ZONE:Save() 
		ZONE:BroadcastZones()
		DR:SafeChatPrint( ply, "Deleted zone '"..args[1].."'")
	end
end)
DR:AddChatCommand("removezone", function(ply, args)
	ply:ConCommand("zone_remove "..(args[1] or "") )
end)

concommand.Add("zone_setpos1", function(ply, cmd, args)
	if DR:CanAccessCommand(ply, cmd) and #args == 2 then
		if args[2] == "eyetrace" and IsValid( ply ) then
			if ZONE.zones[args[1]] then
				ZONE.zones[args[1]].pos1 = ply:GetEyeTrace().HitPos
				ZONE:BroadcastZones()
				ZONE:Save()
				DR:SafeChatPrint( ply, args[1]..".pos1 set to "..tostring( ZONE.zones[args[1]].pos1) )
			else
				DR:SafeChatPrint( ply, "Zone does not exist.")
			end
		else
			DR:SafeChatPrint( ply, "Please use eyetrace.")
		end
	end
end)
DR:AddChatCommand("setzonepos1", function(ply, args)
	ply:ConCommand("zone_setpos1 "..(args[1] or "").." "..(args[2] or "") )
end)



concommand.Add("zone_setpos2", function(ply, cmd, args)
	if DR:CanAccessCommand(ply, cmd) and #args == 2 then
		if args[2] == "eyetrace" and IsValid( ply ) then
			if ZONE.zones[args[1]] then
				ZONE.zones[args[1]].pos2 = ply:GetEyeTrace().HitPos
				ZONE:BroadcastZones()
				ZONE:Save()
				DR:SafeChatPrint( ply, args[1]..".pos2 set to "..tostring( ZONE.zones[args[1]].pos2) )
			else
				DR:SafeChatPrint( ply, "Zone does not exist.")
			end
		else
			DR:SafeChatPrint( ply, "Please use eyetrace.")
		end
	end
end)
DR:AddChatCommand("setzonepos2", function(ply, args)
	ply:ConCommand("zone_setpos2 "..(args[1] or "").." "..(args[2] or "") )
end)

concommand.Add("zone_setcolor", function(ply, cmd, args) -- RGBA e.g. zone_setcolor endmap 255 0 0 255
	if DR:CanAccessCommand(ply, cmd) and #args > 0 then
		if ZONE.zones[args[1]] then
			ZONE.zones[args[1]].color = Color( tonumber(args[2]) or 255, tonumber(args[3]) or 255, tonumber(args[4]) or 255, tonumber(args[5]) or 255 )
			ZONE:BroadcastZones()
			ZONE:Save()
			DR:SafeChatPrint( ply, args[1]..".color set to "..tostring( ZONE.zones[args[1]].color) )
		else
			DR:SafeChatPrint( ply, "Zone does not exist.")
		end
	end
end)

DR:AddChatCommand("setzonecolor", function(ply, args)
	ply:ConCommand("zone_setcolor "..(args[1] or "").." "..(args[2] or "").." "..(args[3] or "").." "..(args[4] or "").." "..(args[5] or "") )
end)

concommand.Add("zone_settype", function(ply, cmd, args) -- e.g. zone_settype endmap end
	if DR:CanAccessCommand(ply, cmd) and #args == 2 then
		if ZONE.zones[args[1]] then
			ZONE.zones[args[1]].type = args[2]
			ZONE:BroadcastZones()
			ZONE:Save()
			DR:SafeChatPrint( ply, args[1]..".type set to "..tostring( ZONE.zones[args[1]].type) )
		else
			DR:SafeChatPrint( ply, "Zone does not exist.")
		end
	end
end)
DR:AddChatCommand("setzonetype", function(ply, args)
	ply:ConCommand("zone_settype "..(args[1] or "").." "..(args[2] or "").." " )
end)


-- timing and rewards

local finishorder = ZONE.finishorder or {}
ZONE.finishorder=finishorder
local function resetFinishers()
	for k, ply in ipairs(player.GetAll()) do
		ply.HasFinishedMap = false
        ply.InZones={} last[ply]=nil
	end
	finishorder = {}
    ZONE.finishorder=finishorder
end
if not ZONE.StartTime then resetFinishers() end
hook.Add("DeathrunBeginActive", "DeathrunResetFinishers", resetFinishers)


hook.Add("DeathrunBeginActive", "DeathrunResetZoneTimer", function()
	ZONE.StartTime = CurTime()
end)

local function denyZone( ply, name, z )

	if ply:Alive() and ply:GetObserverMode() == OBS_MODE_NONE then ply:Kill() end
	
end

hook.Add("DeathrunPlayerInsideZone", "DeathrunPlayerDenyZones", function(ply, name, z)
	if z.type == "deny_team_runner" and ply:Team() == TEAM_RUNNER then
		denyZone( ply, name, z )
		return
	end
	if z.type == "deny_team_death" and ply:Team() == TEAM_DEATH then
		denyZone( ply, name, z )
		return
	end
	if z.type == "deny" then
		denyZone( ply, name, z )
		return
	end
end)

-- hook.Add("Move", "DeathrunPlayerDenyZones", function( ply, cmd )
-- 	if ZONE:GetPlayerInZoneType( ply, {"deny", "deny_team_death", "deny_team_runner"} ) then
-- 		--cmd:SetMaxSpeed( 0 )
-- 		--cmd:SetMaxClientSpeed( 0 )
-- 	end
-- end)

hook.Add("DeathrunPlayerEnteredZone", "DeathrunPlayerFinishMap", function(ply, name, z)

	if string.sub( z.type, 1, 4 ) == "deny" then
		if not ply.DenyEntryList then
			ply.DenyEntryList = {}
		end
		ply.DenyEntryList[ name ] = ply:GetPos()
	end

	if (ply:Team() ~= TEAM_RUNNER) or ply:GetSpectate() or (not ply:Alive()) or ROUND:GetCurrent() == ROUND_WAITING then return end
	if z.type == "end" and ply.HasFinishedMap ~= true then
		local finishtime = ZONE.StartTime and CurTime() - ZONE.StartTime
		if not finishtime or hook.Run("ShaftBeforeFinish", ply, finishtime) then return end
		table.insert( finishorder, ply )
		local place = #finishorder
		hook.Run("ShaftFinishMessage", ply, finishtime)
		ply.HasFinishedMap = true

		if place == 1 then
			for k,v in ipairs(team.GetPlayers( TEAM_DEATH )) do
				v:SetRunSpeed( v:GetWalkSpeed() ) -- deaths lose sprint when the runner finishes
			end
		end

		hook.Call("DeathrunPlayerFinishMap", nil, ply, name, z, place, finishtime)
	end
end)
