if SERVER then
	SWEP.Weight				= 5
	SWEP.AutoSwitchTo		= false
	SWEP.AutoSwitchFrom		= false
elseif CLIENT then

	SWEP.PrintName			= "Tactical Knife"	
	SWEP.Author				= "cheesylard" -- Works fine - I lost my own one because of update, since then I use this one with a minor edit -- traces modified by arizard
	SWEP.DrawAmmo			= false
	SWEP.ViewModelFOV		= 82
	SWEP.ViewModelFlip		= false
	SWEP.CSMuzzleFlashes	= false
	
	SWEP.Slot				= 0
	SWEP.SlotPos			= 1
	SWEP.IconLetter			= "j"

	SWEP.ViewModelFOV = 57

	SWEP.NameOfSWEP			= "weapon_knife" --always make this the name of the folder the SWEP is in.
	killicon.AddFont( SWEP.NameOfSWEP, "CSKillIcons", SWEP.IconLetter, Color( 255, 80, 0, 255 ) )
	
end

SWEP.Slot				= 0

SWEP.IronSightsPos = Vector ( -15.6937, -10.1535, -1.0596 )
SWEP.IronSightsAng = Vector ( 46.9034, 9.0593, -90.2522 )

SWEP.Category				= "Counter-Strike"
SWEP.Base					= "weapon_cs_base"
SWEP.HoldType			= "knife"

SWEP.Spawnable				= true
SWEP.AdminSpawnable			= true

SWEP.ViewModel = "models/weapons/cstrike/c_knife_t.mdl"
SWEP.WorldModel = "models/weapons/w_knife_t.mdl" 

SWEP.UseHands = true

SWEP.Weight					= 5
SWEP.AutoSwitchTo			= false
SWEP.AutoSwitchFrom			= false
SWEP.CrossHairIronsight		= true --does crosshairs when ironsights are on

SWEP.Primary.Delay = 0.6
SWEP.Primary.ClipSize		= -1
SWEP.Primary.Damage			= 30
SWEP.Primary.DefaultClip	= -1
SWEP.Primary.Automatic		= true
SWEP.Primary.Ammo			= "none"

SWEP.Secondary.ClipSize		= -1
SWEP.Secondary.DefaultClip	= -1
SWEP.Secondary.Damage		= 60
SWEP.Secondary.Automatic	= true
SWEP.Secondary.Ammo			= "none"

SWEP.MissSound 				= Sound("weapons/knife/knife_slash1.wav")
SWEP.WallSound 				= Sound("weapons/knife/knife_hitwall1.wav")
SWEP.FleshHit1 				= ("weapons/knife/knife_hit1.wav")
SWEP.FleshHit2 				= ("weapons/knife/knife_hit2.wav")
SWEP.FleshHit3 				= ("weapons/knife/knife_hit3.wav")
SWEP.FleshHit4 				= ("weapons/knife/knife_hit4.wav")
SWEP.SuperFleshHitSound		= Sound("weapons/knife/knife_stab.wav")
SWEP.ShootafterTakeout = 0
SWEP.IdleTimer = CurTime()

local function swing(self,strong)
    local owner=self:GetOwner()
    local now=CurTime()
    if not IsValid(owner) or self.ShootafterTakeout>now or self:GetNextPrimaryFire()>now or self:GetNextSecondaryFire()>now then return end
    self.ShaftInspectEnd=nil
    self.LastPrimaryShot=now
    self:SetNextPrimaryFire(now+0.5)
    self:SetNextSecondaryFire(now+0.5)
    owner:SetAnimation(PLAYER_ATTACK1)
    local hit=false
    self:FireBullets({Distance=75,Force=5,HullSize=7,Num=1,Tracer=0,Dir=owner:GetAimVector(),
        Src=owner:GetShootPos(),Attacker=owner,Damage=strong and self.Secondary.Damage or self.Primary.Damage,
        Callback=function(_,tr)
            hit=tr.Hit
            if SERVER and hit then
                local flesh=IsValid(tr.Entity) and tr.Entity:IsPlayer()
                sound.Play(flesh and (strong and self.SuperFleshHitSound or self["FleshHit"..math.random(4)]) or self.WallSound,tr.HitPos,75,100,1)
            end
        end})
    local vm=owner:GetViewModel()
    -- Shaft csgo_baseknife: use the weapon activity, then return to idle.
    local act=strong and (hit and ACT_VM_HITCENTER2 or ACT_VM_MISSCENTER2)
        or (hit and ACT_VM_HITCENTER or ACT_VM_MISSCENTER)
    if not IsValid(vm) then return end
    if vm:SelectWeightedSequence(act)<0 then
        act=ACT_VM_PRIMARYATTACK
        if strong then
            if ACT_VM_PRIMARYATTACK_2 and vm:SelectWeightedSequence(ACT_VM_PRIMARYATTACK_2)>=0 then
                act=ACT_VM_PRIMARYATTACK_2
            elseif vm:SelectWeightedSequence(ACT_VM_SECONDARYATTACK)>=0 then
                act=ACT_VM_SECONDARYATTACK
            end
        end
    end
    self:SendWeaponAnim(act)
    self.ShaftAttackEnd=now+vm:SequenceDuration()
    if SERVER and not hit then owner:EmitSound(self.MissSound,100,100,1) end
end
function SWEP:PrimaryAttack() swing(self,false) end
function SWEP:SecondaryAttack() swing(self,true) end
function SWEP:Reload()
    local p=self:GetOwner()
    if not IsValid(p) or not p:KeyPressed(IN_RELOAD) or self:GetNextPrimaryFire()>CurTime() or self:GetNextSecondaryFire()>CurTime() then return end
    local vm=p:GetViewModel()
    if not IsValid(vm) then return end
    local act=vm:SelectWeightedSequence(ACT_VM_FIDGET)>=0 and ACT_VM_FIDGET or ACT_VM_DRAW
    self:SendWeaponAnim(act)
    self.ShaftAttackEnd=nil
    self.ShaftInspectEnd=CurTime()+vm:SequenceDuration()
end
function SWEP:Think2()
    local finish=self.ShaftAttackEnd or self.ShaftInspectEnd
    if finish and CurTime()>=finish then
        self.ShaftAttackEnd=nil
        self.ShaftInspectEnd=nil
        self:SendWeaponAnim(ACT_VM_IDLE)
    end
end

function SWEP:CalcViewModelView( ply, opos, oang, pos, ang, fov )

	pos = pos + ang:Up()*-2

	return pos, ang
end

function SWEP:Deploy()
    self.ShaftAttackEnd=nil
    self.ShaftInspectEnd=nil
	self:SendWeaponAnim( ACT_VM_DRAW )
	self.Owner:EmitSound( Sound("weapons/knife/knife_deploy1.wav") )
	
	return true
end
if CLIENT then
    function SWEP:DrawWorldModel()
        if ShaftFirstPersonTarget and ShaftFirstPersonTarget(self:GetOwner()) then return end
        self:DrawModel()
    end
end
