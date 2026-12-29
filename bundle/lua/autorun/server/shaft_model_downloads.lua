-- The patched model binaries are generated locally and aren't in Workshop.
local files=file.Find("models/shaft_anim/*","GAME")
for _,name in ipairs(files) do
    if not name:match("%.sw%.vtx$") and (name:match("^p%d+%.mdl$") or name:match("^p%d+%.vvd$") or
       name:match("^p%d+%.phy$") or name:match("^p%d+%.[%w]+%.vtx$")) then
        resource.AddSingleFile("models/shaft_anim/"..name)
    end
end
