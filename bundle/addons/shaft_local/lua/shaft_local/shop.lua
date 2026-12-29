concommand.Add('tts_shop', function()
if IsValid(m_pnlPointshop) then
	m_pnlPointshop:Remove()
end

local _w,_h = ScrW(), ScrH()
local limit_w, limit_h = 800, 600
limit_w, limit_h = 1280, 720
-- limit_w, limit_h = 1024, 600
-- limit_w, limit_h = 800, 600
-- limit_w, limit_h = 640, 480

_w, _h = math.Clamp( limit_w, 0, ScrW() ), math.Clamp( limit_h, 0, ScrH() ) 
 
m_pnlPointshop = vgui.Create('.CCFrame') 
m_pnlPointshop:SetSize(_w,_h)
m_pnlPointshop:SetPos(0,100)
m_pnlPointshop:SetTitle('[F2] Магазин разных штучек')
m_pnlPointshop:Center()
m_pnlPointshop:MakePopup()
m_pnlPointshop.TabActive = 1


local m_pnlTopPanel = vgui.Create("Panel", m_pnlPointshop)
m_pnlTopPanel:SetSize(0, _h/12)   
m_pnlTopPanel:Dock(TOP)   
m_pnlTopPanel:DockMargin(1, 0, 1, 1) 
m_pnlTopPanel:DockPadding(0, 0, 0, 0) 
m_pnlTopPanel.Paint = function () end
  
local m_pnlTopPayButton = vgui.Create(".CCPanel", m_pnlTopPanel)
m_pnlTopPayButton:SetSize(_w/3.5, 0)
m_pnlTopPayButton:Dock(LEFT) 
m_pnlTopPayButton:DockMargin(0, 0, 1, 0)
m_pnlTopPayButton:DockPadding(0, 0, 0, 0)
m_pnlPointshop.m_pnlTopPayButton = m_pnlTopPayButton

local m_pnlTopBar = vgui.Create(".CCPanel", m_pnlTopPanel) 
m_pnlTopBar:SetSize(0, 0)
m_pnlTopBar:Dock(FILL) 
m_pnlTopBar:DockMargin(1, 0, 0, 0)
m_pnlTopBar:DockPadding(0, 0, 0, 0)
m_pnlPointshop.m_pnlTopBar = m_pnlTopBar
local m_pnlSidebar = vgui.Create(".CCPanel", m_pnlPointshop) 
m_pnlSidebar:SetSize(_w/3.5, 0) 
m_pnlSidebar:Dock(LEFT) 
m_pnlSidebar.ActiveID = ""
m_pnlSidebar:DockMargin(1, 1, 1, 1)  
m_pnlSidebar:DockPadding(0, 0, 0, 0)
m_pnlPointshop.m_pnlSidebar = m_pnlSidebar
local m_pnlPreview = vgui.Create(".CCPanel", m_pnlPointshop)
m_pnlPreview:SetSize(_w/3.5, 0)
m_pnlPreview:Dock(RIGHT) 
m_pnlPreview:DockMargin(1, 1, 1, 1)  
m_pnlPreview:DockPadding(0, 0, 0, 0)
m_pnlPreview.Paint = function( s, w, h ) end

local m_pnlContent = vgui.Create(".CCPanel", m_pnlPointshop)
m_pnlContent:Dock(FILL) 
m_pnlContent:DockMargin(1, 1, 1, 1)
m_pnlContent:DockPadding(0, 0, 0, 0)
m_pnlPointshop.m_pnlContent = m_pnlContent
 

ShaftLocalFinish(m_pnlPointshop,m_pnlPreview,m_pnlContent,m_pnlSidebar,m_pnlTopPayButton,m_pnlTopBar)
end)
