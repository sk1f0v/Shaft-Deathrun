include( "hexcolor.lua" )

include("config.lua")

include( "cl_derma.lua" )

include( "shared.lua" )

include( "cl_scoreboard.lua" )

include( "mapvote/sh_mapvote.lua" )
include( "mapvote/cl_mapvote.lua" )

include( "roundsystem/sh_round.lua" )
include( "roundsystem/cl_round.lua" )
include( "sh_definerounds.lua" )

include( "zones/sh_zone.lua" )
include( "zones/cl_zone.lua" )

include( "cl_hud.lua" )
include( "cl_menus.lua" )

include( "sh_buttonclaiming.lua" )

include( "cl_announcer.lua" )

include( "sh_pointshopsupport.lua" )

include( "sh_statistics.lua" )


function DR:ChatMessage( msg )
	chat.AddText(DR.Colors.Text.Clouds, "[", DR.Colors.Text.Turq, "DEATHRUN", DR.Colors.Text.Clouds, "] ",msg)
end

net.Receive("DeathrunChatMessage", function(len, ply)
	DR:ChatMessage( net.ReadString() )
end)

LocalPlayer().mutelist = LocalPlayer().mutelist or {}

net.Receive("DeathrunSyncMutelist", function(len, ply)
	local old=LocalPlayer().mutelist or {}
    local current=net.ReadTable()
    LocalPlayer().mutelist=current
    if not ShaftNotes then return end
    for _,p in ipairs(player.GetHumans()) do
        local id=p:SteamID()
        local muted=table.HasValue(current,id)
        if muted~=table.HasValue(old,id) then
            ShaftNotes:AddNote((muted and "Вы персонально отключили голосовой чат для " or "Вы персонально включили голосовой чат для ")..p:Nick(),NOTIFY_HINT,3)
        end
    end
end)

-- thirdperson support -- from arizard_thirdperson.lua
if CLIENT then
	local ThirdpersonOn = CreateClientConVar("deathrun_thirdperson_enabled", 0, true, false)
	local ThirdpersonX = CreateClientConVar("deathrun_thirdperson_offset_x", 0, true, false)
	local ThirdpersonY = CreateClientConVar("deathrun_thirdperson_offset_y", 0, true, false)
	local ThirdpersonZ = CreateClientConVar("deathrun_thirdperson_offset_z", 0, true, false)

	local ThirdpersonPitch = CreateClientConVar("deathrun_thirdperson_offset_pitch", 0, true, false)
	local ThirdpersonYaw = CreateClientConVar("deathrun_thirdperson_offset_yaw", 0, true, false)
	local ThirdpersonRoll = CreateClientConVar("deathrun_thirdperson_offset_roll", 0, true, false)

	-- Shaft's front view (100 forward, 9 down), scoped to the held camera.
	local selfie, yaw, pitch, reach, height
	local function resetCamera()
		yaw, pitch, reach, height = 0, 0, 100, -9
	end
	local function heldCamera(ply)
		if not IsValid(ply) or ply ~= LocalPlayer() or not ply:Alive() or ply:Team() == TEAM_SPECTATOR
			or ply:GetObserverMode() ~= OBS_MODE_NONE or ply:InVehicle() or ply:GetViewEntity() ~= ply then return end
		local wep = ply:GetActiveWeapon()
		if IsValid(wep) and wep:GetClass() == "gmod_camera" then return wep end
	end

	concommand.Add("deathrun_toggle_thirdperson", function(ply)
		local cam = heldCamera(ply)
		if cam then
			if selfie == cam then selfie = nil else selfie = cam end
			resetCamera()
			return
		end
		ply:ConCommand("deathrun_thirdperson_enabled " .. (ThirdpersonOn:GetBool() and "0" or "1"))
	end)

	hook.Add("Think", "ShaftCameraReset", function()
		if not selfie then return end
		local ply = LocalPlayer()
		if heldCamera(ply) ~= selfie then
			selfie = nil
		elseif ply:KeyDown(IN_RELOAD) then
			resetCamera()
		end
	end)

	local function cameraInput()
		return selfie and heldCamera(LocalPlayer()) == selfie and not gui.IsGameUIVisible()
			and not gui.IsConsoleVisible() and not vgui.CursorVisible() and not LocalPlayer():IsTyping()
	end

	hook.Add("PlayerBindPress", "ShaftCameraReach", function(ply, bind, pressed)
		if bind ~= "invnext" and bind ~= "invprev" then return end
		if not cameraInput() then return end
		if pressed then
			local step = bind == "invprev" and 1 or -1
			if input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT) then
				height = math.Clamp(height + step * 4, -64, 64)
			else
				reach = math.Clamp(reach - step * 5, 20, 120)
			end
		end
		return true
	end)

	hook.Add("InputMouseApply", "ShaftCameraOrbit", function(cmd, x, y, angles)
		if not cameraInput() then return end
		if cmd:KeyDown(IN_RELOAD) then
			resetCamera()
		elseif not cmd:KeyDown(IN_ATTACK2) then
			yaw = math.NormalizeAngle(yaw - x * 0.05)
			pitch = math.Clamp(pitch + y * 0.05, -80, 80)
		end
		-- Preserve raw mouse deltas for the weapon's normal zoom and roll.
		cmd:SetViewAngles(angles)
		return true
	end)

	local function CalcViewThirdPerson( ply, pos, ang, fov, nearz, farz )
		local cam = heldCamera(ply)
		if cam and selfie == cam then
			-- Rotate the lens independently of the camera mount.
			local mount = pos + Angle(0, ang.y, 0):Forward() * reach + Vector(0,0,height)
			local tr = util.TraceHull({
				start = pos, endpos = mount,
				mins = Vector(-5,-5,-5), maxs = Vector(5,5,5),
				filter = ply, mask = MASK_SHOT_HULL
			})
			if tr.StartSolid or tr.HitPos:DistToSqr(pos) < 144 then
				return {origin = pos, angles = ang, fov = fov, drawviewer = false}
			end
			local aim = Angle(pitch, ang.y + 180 + yaw, cam:GetRoll())
			return {origin = tr.HitPos, angles = aim, fov = fov, drawviewer = true}
		end

		if ThirdpersonOn:GetBool() == true and ply:Alive() and (ply:Team() ~= TEAM_SPECTATOR) then
			local view = {}

			local newpos = Vector(0,0,0)
			local dist = 100 + ThirdpersonZ:GetFloat()

			local tr = util.TraceHull(
				{
				start = pos, 
				endpos = pos + ang:Forward()*-dist + Vector(0,0,9) + ang:Right() * ThirdpersonX:GetFloat() + ang:Up() * ThirdpersonY:GetFloat(),
				mins = Vector(-5,-5,-5),
				maxs = Vector(5,5,5),
				filter = player.GetAll(),
				mask = MASK_SHOT_HULL
				
			})

			newpos = tr.HitPos
			view.origin = newpos

			local newang = Angle(ang)
			newang:RotateAroundAxis( ply:EyeAngles():Right(), ThirdpersonPitch:GetFloat() )
			newang:RotateAroundAxis( ply:EyeAngles():Up(), ThirdpersonYaw:GetFloat() )
			newang:RotateAroundAxis( ply:EyeAngles():Forward(), ThirdpersonRoll:GetFloat() )

			view.angles = newang
			view.fov = fov

			-- test for thirdperson scoped weapons
			local wep = ply:GetActiveWeapon()
			if IsValid(wep) then
				-- Keep F3 positioning but let the equipped camera apply its own roll.
				if wep:GetClass()=="gmod_camera" and wep.CalcView then
					local origin, angles, zoom = wep:CalcView(ply, view.origin, view.angles, view.fov)
					view.origin = origin or view.origin
					view.angles = angles or view.angles
					view.fov = zoom or view.fov
				elseif wep.Scope then
					if wep:GetIronsights() == true then
						view.fov = wep.ScopedFOV or fov
					end
				end
			end


			return view
		end

	end
	hook.Add("CalcView", "deathrun_thirdperson_script", CalcViewThirdPerson )

	local function DrawLocalPlayerThirdPerson()
		local ply = LocalPlayer()
		if selfie and heldCamera(ply) == selfie then return end -- CalcView decides near walls.
		if ThirdpersonOn:GetBool() == true and ply:Alive() and (ply:Team() ~= TEAM_SPECTATOR) then
			return true
		end
	end
	hook.Add("ShouldDrawLocalPlayer", "deathrun_thirdperson_script", DrawLocalPlayerThirdPerson)
end

hook.Add("CreateMove",'CheckClientsideKeyBinds', function()
	local ply = LocalPlayer()
	if input.WasKeyPressed(KEY_F8) then
		ply:ConCommand("deathrun_toggle_thirdperson")
	end

end)

CreateClientConVar("deathrun_teammate_fade_distance", 75, true, false)
CreateClientConVar("deathrun_thirdperson_opacity", 255, true, false)

hook.Add("PrePlayerDraw", "TransparencyPlayers", function( ply )

	if ply:GetRenderMode() ~= RENDERMODE_TRANSALPHA then
		ply:SetRenderMode( RENDERMODE_TRANSALPHA )
	end

	local fadedistance = GetConVarNumber("deathrun_teammate_fade_distance") or 75

	local eyedist = LocalPlayer():EyePos():Distance( ply:EyePos() )
	local col = ply:GetColor()

	if eyedist < fadedistance and LocalPlayer() ~= ply then
		local frac = InverseLerp( eyedist, 5, fadedistance )
		
		col.a = Lerp( frac, 20, 255 )

		if ply:Team() ~= LocalPlayer():Team() then col.a = 255 end

		ply:SetColor( col )
	elseif LocalPlayer() == ply then
		col.a = GetConVarNumber("deathrun_thirdperson_opacity") or 255
		ply:SetColor( col )
	else
		col.a = 255
		ply:SetColor( col )
	end

end)

function GM:PreDrawViewModel( vm, ply, wep )
	if LocalPlayer():GetObserverMode() == OBS_MODE_CHASE or LocalPlayer():GetObserverMode() == OBS_MODE_ROAMING then
		return true
	elseif wep and wep.PreDrawViewModel then
        	return wep:PreDrawViewModel( vm, wep, ply )
    	end
end
function GM:PreDrawPlayerHands( hands, vm, ply, wep )
	if ply:GetObserverMode() == OBS_MODE_CHASE or ply:GetObserverMode() == OBS_MODE_ROAMING then
		return true
	end
end

function GM:PlayerFootstep( ply, pos, foot, sound, volume, filter)
	if ply:Team() == TEAM_GHOST then
		return true
	end
end

concommand.Add("+menu", function()
	RunConsoleCommand("deathrun_dropweapon")
end)
