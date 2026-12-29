-- The dynamic Yufu pack ships pointers to files only its own server generates.
-- Resolve those pointers locally, before creating previews or player entities.
if not CLIENT then return end
local root="models/yufu/anims/"
if not file.Exists(root.."ptr_f.mdl","GAME") then return end
local function word(n)
    return string.char(n%256,math.floor(n/256)%256,math.floor(n/65536)%256,math.floor(n/16777216)%256)
end
local zero=word(0)
local entries,contents={},{}
for _,id in ipairs({"f","m","z"}) do
    local ptr=root.."ptr_"..id..".mdl"
    local base=root.."base_"..id..".mdl"
    local missing="models/data/yufu/anims/dynamic_"..id..".dat"
    local data=file.Read(ptr,"GAME")
    local wrapper=file.Read("models/"..id.."_anm.mdl","GAME")
    if wrapper and wrapper:find(ptr,1,true) and data and #data==772 and data:sub(1,8)=="IDST"..word(48)
        and data:sub(719,718+#missing)==missing and not file.Exists(missing,"GAME")
        and file.Size(base,"GAME")>1000000 then
        local fixed=data:sub(1,718)..base..string.rep("\0",#missing-#base)..data:sub(719+#missing)
        entries[#entries+1]=word(#entries+1)..ptr.."\0"..word(#fixed)..zero..word(tonumber(util.CRC(fixed)))
        contents[#contents+1]=fixed
    end
end
if #entries==0 then return end
local header="GMAD"..string.char(3)..string.rep("\0",17).."Shaft animation links\0{}\0Shaft\0"..word(1)
local archive=header..table.concat(entries)..zero..table.concat(contents)
local path="shaft_anim_links.dat"
local bytes=archive..word(tonumber(util.CRC(archive)))
if file.Read(path,"DATA")~=bytes then file.Write(path,bytes) end
game.MountGMA("data/"..path)
