-- Shaft.CC moomb vgui_panels/cl_notifications.lua and libs/interface/cl_notifications.lua.
-- Keep the renderer isolated from other TTS addons and use the local transport.
local TTS = {}
ShaftNotes = TTS
local m_tblNoticeMaterial = {}
m_tblNoticeMaterial[NOTIFY_GENERIC] = Material( "vgui/notices/generic" )
m_tblNoticeMaterial[NOTIFY_ERROR] = Material( "vgui/notices/error" )
m_tblNoticeMaterial[NOTIFY_UNDO] = Material( "vgui/notices/undo" )
m_tblNoticeMaterial[NOTIFY_HINT] = Material( "vgui/notices/hint" )
m_tblNoticeMaterial[NOTIFY_CLEANUP] = Material( "vgui/notices/cleanup" )

local m_matBlur = Material( "pp/blurscreen", "noclamp" ) 
local Panel = {}
function Panel:Init()
	self.m_pnlLabel = vgui.Create( "DLabel", self )
	self.m_pnlLabel:SetFont( "GModNotify" )
	self.m_pnlLabel:SetTextColor( Color( 255, 255, 255, 255 ) )
	self.m_pnlLabel:SetExpensiveShadow( 1, Color( 0, 0, 0, 200 ) )
	self.m_pnlLabel:SetContentAlignment( 5 )
	
	self:SetBackgroundColor( Color( 20, 20, 20, 255*0.6 ) )
end

function Panel:SetText( txt )
	self.m_pnlLabel:SetText( txt )
	self:SizeToContents()
end

function Panel:SizeToContents()
	self.m_pnlLabel:SizeToContents()
	local width = self.m_pnlLabel:GetWide()
	if IsValid( self.m_pnlImage ) then
		width = width +32 +10
	end
	
	width = width +20
	self:SetWidth( width )
	self:SetHeight( 32 +6 )
	
	self:InvalidateLayout()
end

function Panel:SetType( t )
	self.m_pnlImage = vgui.Create( "DImageButton", self )
	self.m_pnlImage:SetMaterial( m_tblNoticeMaterial[t] )
	self.m_pnlImage:SetSize( 32, 32 )
	self.m_pnlImage.DoClick = function()
		self.StartTime = 0
	end
	
	self:SizeToContents()
end

function Panel:KillSelf()
	if self.StartTime +self.Length < SysTime() then
		self:Remove()
		return true
	end

	return false
end

function Panel:Paint( intW, intH )
	render.ClearStencil()
	render.SetStencilEnable( true )
	render.SetStencilReferenceValue( 1 )
	render.SetStencilTestMask( 1 )
	render.SetStencilWriteMask( 1 )

	render.SetStencilCompareFunction( STENCILCOMPARISONFUNCTION_NEVER )
	render.SetStencilFailOperation( STENCILOPERATION_REPLACE )
	render.SetStencilPassOperation( STENCILOPERATION_REPLACE )
	render.SetStencilZFailOperation( STENCILOPERATION_REPLACE )

	surface.SetDrawColor( 255, 255, 255, 255 )
	surface.DrawRect( 0, 0, intW, intH )

	render.SetStencilCompareFunction( STENCILCOMPARISONFUNCTION_EQUAL )
	render.SetStencilFailOperation( STENCILOPERATION_KEEP )
	render.SetStencilPassOperation( STENCILOPERATION_KEEP )
	render.SetStencilZFailOperation( STENCILOPERATION_KEEP )
		surface.SetMaterial( m_matBlur )
		surface.SetDrawColor( 255, 255, 255, 255 )

		for i = 0, 1, 0.33 do
			m_matBlur:SetFloat( '$blur', 5 *i )
			m_matBlur:Recompute()
			render.UpdateScreenEffectTexture()

			local x, y = self:GetPos()
			surface.DrawTexturedRect( -x, -y, ScrW(), ScrH() )
		end
	render.SetStencilEnable( false )

	surface.SetDrawColor( 35, 35, 35, 120 )
	surface.DrawRect( 0, 0, intW, intH )
end

function Panel:PerformLayout( intW, intH )
	local padding = 10
	self.m_pnlLabel:SizeToContents()
	self.m_pnlLabel:SetPos( intW -self.m_pnlLabel:GetWide() -padding, (intH /2) -(self.m_pnlLabel:GetTall() /2) )

	local leftInset = 16
	self.m_pnlImage:SetSize( 32, 32 )
	self.m_pnlImage:SetPos( leftInset, (intH /2) -(self.m_pnlImage:GetTall() /2) )
	self:SetDrawOnTop( true )
end

vgui.Register( "ShaftCCNoticePanel", Panel, "DPanel" )
local m_tblNotes = ShaftNoticeStack or {}
ShaftNoticeStack = m_tblNotes
--Notifications
function TTS:KillNote( uid ) 
	if not IsValid( m_tblNotes[uid] ) then return end
	m_tblNotes[uid].StartTime = SysTime()
	m_tblNotes[uid].Length = 0.8
end

function TTS:AddNote( text, type, length )
	local Panel = vgui.Create( "ShaftCCNoticePanel" )
	Panel.StartTime = SysTime()
	Panel.Length = length and length or 8
	Panel.VelX = -5
	Panel.VelY = 0
	Panel.fx = ScrW() +200
	Panel.fy = ScrH()
	Panel:SetAlpha( 255 )
	Panel:SetText( text )
	Panel:SetType( type or NOTIFY_GENERIC )
	Panel:SetPos( Panel.fx, Panel.fy )

	table.insert( m_tblNotes, Panel ) 
	--surface.PlaySound( "ui/beepclear.wav" )
end

function TTS:UpdateNotice( i, Panel, Count )
	local x = Panel.fx
	local y = Panel.fy
	local w = Panel:GetWide()
	local h = Panel:GetTall()
	w = w
	h = h +16
	
	local ideal_y = (ScrH() *0.66) -(Count -i) *(h -12)
	local ideal_x = ScrW() -w
	local timeleft = Panel.StartTime -(SysTime() -Panel.Length)
	
	-- Cartoon style about to go thing
	if timeleft < 0.7 then
		ideal_x = ideal_x -50
	end
	-- Gone!
	if timeleft < 0.2 then
		ideal_x = ideal_x +w *2
	end
	
	local spd = math.min(FrameTime(), 1/20) *15
	y = y +Panel.VelY *spd
	x = x +Panel.VelX *spd
	
	local dist = ideal_y -y
	Panel.VelY = Panel.VelY +dist *spd *1
	if math.abs( dist ) < 2 and math.abs( Panel.VelY ) < 0.1 then Panel.VelY = 0 end

	local dist = ideal_x -x
	Panel.VelX = Panel.VelX +dist *spd *1
	if math.abs( dist ) < 2 and math.abs( Panel.VelX ) < 0.1 then Panel.VelX = 0 end
	
	-- Friction.. kind of FPS independant.
	Panel.VelX = Panel.VelX *(0.95 -math.min(FrameTime(), 1/20) *8 )
	Panel.VelY = Panel.VelY *(0.95 -math.min(FrameTime(), 1/20) *8 )
	Panel.fx = x
	Panel.fy = y
	Panel:SetPos( Panel.fx, Panel.fy )
end

function TTS:UpdateNotes()
	local i = 0
	local Count = table.Count( m_tblNotes )
	for key, Panel in pairs( m_tblNotes ) do
		i = i +1
		if IsValid(Panel) then TTS:UpdateNotice( i, Panel, Count ) end
	end
	
	for k, Panel in pairs( m_tblNotes ) do
		if not IsValid( Panel ) or Panel:KillSelf() then m_tblNotes[k] = nil end
	end
end
hook.Add("Think", "Shaft.NotificationsThink", TTS.UpdateNotes)


net.Receive("ShaftNotice",function()
    local text=net.ReadString()
    local kind=net.ReadUInt(3)
    TTS:AddNote(text,kind,net.ReadUInt(5))
end)
net.Receive("ShaftSystemText",function()
    chat.AddText(color_white,"[",Color(11,53,114),"SYSTEM",color_white,"] ",net.ReadString())
end)
