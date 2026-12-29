-- Explicit shared channel, independent of regular and team chat.
if not SERVER or engine.ActiveGamemode()~="deathrun" then return end
local log=util.JSONToTable(file.Read("shaft_chat.json","DATA") or "[]") or {}
local function message(name,body,token)
    if not isstring(body) then return end
    body=string.Trim(body:gsub("%c"," "))
    if #body==0 or #body>480 or not utf8.len(body) then return end
    if token then for _,old in ipairs(log) do if old.token==token then return end end end
    local item={name=name,body=body,time=os.time(),token=token}
    log[#log+1]=item
    while #log>20 do table.remove(log,1) end
    file.Write("shaft_chat.json",util.TableToJSON(log))
    DR:ChatBroadcast(name.."  "..body)
end
util.AddNetworkString("ShaftChat")
net.Receive("ShaftChat",function(bits,p)
    if bits>4000 or (p.ShaftChatNext or 0)>CurTime() then return end
    p.ShaftChatNext=CurTime()+1
    if net.ReadBool() and not p:GetNWBool("shaft_mute") and not p:GetNWBool("ulx_muted") then message(p:Nick(),net.ReadString()) end
    net.Start("ShaftChat")
    net.WriteString(util.TableToJSON(log))
    net.Send(p)
end)
timer.Create("ShaftWebInbox",1,0,function()
    local pending=file.Read("shaft_inbox.json","DATA")
    if not pending then return end
    local item=util.JSONToTable(pending)
    if item and isnumber(item.time) and math.abs(os.time()-item.time)<30 and isstring(item.token) then
        message("Сайт",item.body,item.token)
    end
    file.Delete("shaft_inbox.json")
end)
