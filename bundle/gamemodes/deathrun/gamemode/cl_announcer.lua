DR.AnnouncerName = DR.AnnouncerName or "HELP" -- incase the file refreshes
DR.AnnouncerColor = DR.AnnouncerColor or DR.Colors.Text.Alizarin

function DR:SetAnnouncerName( name )
	DR.AnnouncerName = name
end

function DR:SetAnnouncerColor( col )
	DR.AnnouncerColor = col
end

-- No periodic help messages in the Shaft HUD.
timer.Remove("DeathrunAnnouncementTimer")
cvars.RemoveChangeCallback("deathrun_announcement_interval","DeathrunAnnouncementInterval")
local announcements={}
function DR:AddAnnouncement(text) table.insert(announcements,text) end
function DR:SetAnnouncerTable(t) announcements=t end
function DR:GetAnnouncerTable() return announcements end
