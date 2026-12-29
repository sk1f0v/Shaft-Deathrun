-- Only missing keyvalues of the affected BSPs. Preserve the map and any original
-- resource that is supplied later. No entity creation or changes to triggers.
if engine.ActiveGamemode()~="deathrun" then return end
local fixes={
 deathrun_goldfever_1={
  ["firewavezzmusic/sawblade.wav"]="custom/sawblade.wav"
 },
 deathrun_crash_medievil_1={
  ["models/deathrun_crash2/manzanacrash4.mdl"]="models/props_junk/watermelon01_chunk02a.mdl"
 },
 deathrun_southpark_r_fix={
  ["my sounds/southpark - fart.wav"]="ambient/machines/usetoilet_flush1.wav"
 },
 deathrun_solar_v3_1={
  ["deathrun/sang123.mp3"]="buttons/blip1.wav"
 },
 deathrun_snowstone={
  ["ambient/atmosphere/firewerks_burst_02.wav"]="ambient/explosions/explode_3.wav",
  ["ambient/weather/office_outside_wind_02.wav"]="ambient/wind/wind_med1.wav",
  ["player/water/pl_wade2.wav"]="player/footsteps/wade2.wav",
  ["weapons/movement2.wav"]="physics/metal/metal_box_impact_soft1.wav",
  ["weapons/movement3.wav"]="physics/metal/metal_box_impact_soft2.wav"
 }
}
local name="ShaftMissingMapAssets"
hook.Remove("EntityKeyValue",name)
local map=fixes[game.GetMap():lower()]
if not map then return end
local fields={ambient_generic={message=true},func_movelinear={startsound=true,stopsound=true},func_breakable={gibmodel=true}}
hook.Add("EntityKeyValue",name,function(ent,key,value)
 local new=map[string.lower(value)]
 if not new then return end
 local allowed=fields[ent:GetClass()]
 if not allowed or not allowed[key:lower()] then return end
 local prefix=key:lower()=="gibmodel" and "" or "sound/"
 if not file.Exists(prefix..value,"GAME") and file.Exists(prefix..new,"GAME") then
  return new
 end
end)

-- Goldfever uses CONTENTS_GRATE on the two breakable wheel brushes.
-- The CS knife simulates a bullet, so MASK_SHOT alone misses both.
if SERVER and game.GetMap()=="deathrun_goldfever_1" then
    local wheels={["*31"]=true,["*105"]=true}
    hook.Add("EntityFireBullets","ShaftGoldfeverWheels",function(w,shot)
        if not IsValid(w) or not w:IsWeapon() or not (w.ShaftBlade or w:GetClass()=="weapon_knife") then return end
        local p=shot.Attacker
        if not IsValid(p) or not p:IsPlayer() or not p:Alive() or w:GetOwner()~=p or shot.Distance~=75 then return end
        local tr=util.TraceLine({start=shot.Src,endpos=shot.Src+shot.Dir*shot.Distance,
            mask=bit.bor(MASK_SHOT,CONTENTS_GRATE),filter={p,w}})
        local brush=tr.Entity
        if not IsValid(brush) or brush:GetClass()~="func_breakable" or not wheels[brush:GetModel()] then return end
        local dmg=DamageInfo()
        dmg:SetAttacker(p)
        dmg:SetInflictor(w)
        dmg:SetDamageType(DMG_SLASH)
        dmg:SetDamage(shot.Damage)
        dmg:SetDamagePosition(tr.HitPos)
        dmg:SetDamageForce(shot.Dir*shot.Force)
        brush:TakeDamageInfo(dmg)
        if w.WallSound then sound.Play(w.WallSound,tr.HitPos,75,100,1) end
        return false
    end)
end
