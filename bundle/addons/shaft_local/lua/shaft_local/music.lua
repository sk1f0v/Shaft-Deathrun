-- Only files placed in the server's designated music folder are published.
local root="shaft_music"
local limit=10*1024*1024
local block=24576
local library,order={},{}
local function cache(id) return "shaft_cache/"..id..".dat" end
if SERVER then
    file.CreateDir(root)
    for _,n in ipairs({"shaft_list","shaft_bytes","shaft_access","shaft_upload_meta"}) do util.AddNetworkString(n) end
    local function slots(uid)
        if not sql.TableExists("shaft_track_slots") then return 0 end
        return tonumber(sql.QueryValue("SELECT slots FROM shaft_track_slots WHERE uid="..sql.SQLStr(uid))) or 0
    end
    -- One reader per listener. Recheck permissions before every read.
    local readers={}
    local function closeReader(p)
        local r=readers[p]
        if r then r.file:Close() readers[p]=nil end
    end
    local function closeReaders(track)
        for p,r in pairs(readers) do
            if not track or r.track==track then closeReader(p) end
        end
    end
    local function index()
        closeReaders()
        local host=string.Trim(file.Read("shaft_owner.txt","DATA") or "")
        local items,keys={},{}
        local function folder(path,uid)
            local personal=path~=root
            local removed,remaining={},slots(uid)
            if personal and sql.TableExists("shaft_track_removed") then
                for _,row in ipairs(sql.Query("SELECT track FROM shaft_track_removed WHERE uid="..sql.SQLStr(uid)) or {}) do removed[row.track]=true end
            end
            local names=file.Find(path.."/*","DATA","nameasc")
            local roster="shaft_rights/slots_"..uid..".txt"
            local assigned={}
            if personal then
                -- Keep occupied slots ahead of new files, even after a restart.
                local priority=util.JSONToTable(file.Read(roster,"DATA") or "{}",false,true) or {}
                table.sort(names,function(a,b)
                    local ia,ib=priority[a] or math.huge,priority[b] or math.huge
                    if ia==ib then return a<b end
                    return ia<ib
                end)
            end
            for _,name in ipairs(names) do
                local ext=string.lower(string.GetExtensionFromFilename(name) or "")
                local path=path.."/"..name
                local size=file.Size(path,"DATA")
                local uploaded=personal and name:match("^upload_%d+_%d+%.dat$")
                if (uploaded or ext=="mp3" or ext=="ogg" or ext=="wav") and size>0 and size<=limit then
                    local id=util.CRC(path..":"..size..":"..file.Time(path,"DATA"))
                    if uploaded then id=util.CRC(path) end
                    local policy="shaft_rights/"..util.CRC(path)..".txt"
                    local rights=util.JSONToTable(file.Read(policy,"DATA") or "{}",true,true) or {}
                    if personal and rights.private==nil then rights.private=true end
                    if not items[id] and not removed[id] and (not personal or remaining>0) then
                        if personal then
                            remaining=remaining-1
                            assigned[name]=#keys+1
                        end
                        items[id]={personal=personal,policy=policy,path=path,name=rights.title or string.StripExtension(name),owner=uid,rights=rights,size=size}
                        keys[#keys+1]=id
                    end
                end
            end
            if personal then
                local data=util.TableToJSON(assigned)
                if file.Read(roster,"DATA")~=data then file.Write(roster,data) end
            end
        end
        folder(root,host)
        local _,dirs=file.Find(root.."/*","DATA")
        for _,uid in ipairs(dirs) do
            if #uid==17 and uid:match("^76561%d+$") then folder(root.."/"..uid,uid) end
        end
        library,order=items,keys
        print("[ShaftMusic] indexed "..#keys)
    end
    file.CreateDir("shaft_rights")
    timer.Create("ShaftMusicInit",.1,1,index)
    local function allowed(t,uid)
        return t and (t.owner==uid or not t.rights.private or t.rights[uid])
    end
    local function owner(t)
        if t.rights.nick and t.rights.nick~="" then return t.rights.nick end
        local p=player.GetBySteamID64(t.owner)
        return IsValid(p) and p:Nick() or "Shaft.CC"
    end
    local function authorLabel(t)
        local suffix=#t.owner==17 and (" ("..util.SteamIDFrom64(t.owner)..")") or ""
        return owner(t)..suffix
    end
    local function sendList(p)
        local uid=p:SteamID64()
        local rows={}
        local favorites={}
        -- Same precedence as GetPData, with an indexed range for each key format.
        if #order>0 then
            local function readFavorites(ownerId)
                local prefix=ownerId.."[shaft_fav_"
                local query="SELECT infoid,value FROM playerpdata WHERE infoid>="..sql.SQLStr(prefix).." AND infoid<"..sql.SQLStr(prefix.."~")
                for _,v in ipairs(sql.Query(query) or {}) do
                    local id=v.infoid:match("%[shaft_fav_(%d+)%]$")
                    if id then favorites[id]=v.value=="1" end
                end
            end
            if p.UniqueID then readFavorites(p:UniqueID()) end
            readFavorites(uid)
        end
        local used=0
        for _,id in ipairs(order) do
            local t=library[id]
            if t.personal and t.owner==uid then used=used+1 end
            if allowed(t,uid) then
                rows[#rows+1]={id=id,size=t.size,personal=t.personal,name=t.name,author=owner(t),mine=t.owner==uid,public=not t.rights.private,
                    shared=t.owner~=uid and t.rights[uid]==true,fav=favorites[id]==true,
                    grants=t.owner==uid and t.rights or nil}
            end
        end
        local raw=util.TableToJSON({rows=rows,slots=slots(uid),used=used})
        p.bbListVersion=(p.bbListVersion or 0)+1
        local version=p.bbListVersion
        if #raw>16777216 then
            ShaftNotify(p,"Список треков слишком большой",1,4)
            return
        end
        local data=util.Compress(raw)
        if #data<=block then
            net.Start("shaft_list")
            net.WriteUInt(#data,16)
            net.WriteData(data,#data)
            net.Send(p)
            return
        end
        local pos=1
        local function sendPart()
            if not IsValid(p) or version~=p.bbListVersion then return end
            local part=data:sub(pos,pos+block-1)
            net.Start("shaft_list")
            net.WriteUInt(0,16)
            net.WriteUInt(pos,25)
            net.WriteUInt(#data,25)
            net.WriteUInt(#part,16)
            net.WriteData(part,#part)
            net.Send(p)
            pos=pos+#part
            if pos<=#data then timer.Simple(0.1,sendPart) end
        end
        sendPart()
    end
    local function broadcast()
        for _,p in ipairs(player.GetHumans()) do if p:IsFullyAuthenticated() then sendList(p) end end
    end
    timer.Create("ShaftMusicImport",2,0,function()
        if not file.Exists("shaft_import.txt","DATA") then return end
        file.Delete("shaft_import.txt")
        index() broadcast()
    end)
    concommand.Add("shaft_music_reload",function(p)
        if IsValid(p) and (not p:IsFullyAuthenticated() or p:SteamID64()~=string.Trim(file.Read("shaft_owner.txt","DATA") or "")) then return end
        index() broadcast()
    end)
    net.Receive("shaft_list",function(_,p)
        if not p:IsFullyAuthenticated() or (p.bbList or 0)>CurTime() then return end
        p.bbList=CurTime()+0.4 sendList(p)
    end)
    -- One in-flight file per authenticated player. Paths and ownership are server-side.
    local jobs={}
    local function free(uid)
        local n=slots(uid)
        for _,t in pairs(library) do if t.personal and t.owner==uid then n=n-1 end end
        return n>0
    end
    local function reply(p,pos,msg)
        net.Start("shaft_upload_meta") net.WriteUInt(p.bbTransfer,32) net.WriteUInt(pos,24) net.WriteString(msg or "") net.Send(p)
    end
    local function cancel(p,msg)
        local job=jobs[p]
        if job then file.Delete(job.part) jobs[p]=nil end
        if msg then
            if job then print("[ShaftMusic] interrupted at "..job.pos.."/"..job.total.." · "..msg) end
            reply(p,0,msg)
        end
    end
    if hook then
        hook.Add("PlayerDisconnected","ShaftUploadCleanup",function(p) closeReader(p) cancel(p) end)
        hook.Add("ShutDown","ShaftUploadCleanup",function()
            closeReaders()
            for p in pairs(jobs) do cancel(p) end
        end)
    end
    timer.Create("ShaftUploadTimeout",5,0,function()
        for p,r in pairs(readers) do
            if not IsValid(p) or r.expires<CurTime() then closeReader(p) end
        end
        for p,j in pairs(jobs) do
            if not IsValid(p) then cancel(p) elseif j.untilTime<CurTime() then cancel(p,"Блок файла не получен за 35 секунд") end
        end
    end)
    net.Receive("shaft_upload_meta",function(bits,p)
        if bits<56 or not p:IsFullyAuthenticated() or bits>(block+300)*8 then return end
        local uid=p:SteamID64()
        if #uid~=17 or not uid:match("^76561%d+$") then return end
        local transfer,pos=net.ReadUInt(32),net.ReadUInt(24)
        if pos~=0 and transfer~=p.bbTransfer then return end
        p.bbTransfer=transfer
        if pos==16777215 then return cancel(p) end
        if bits<72 then return cancel(p,"Неполный пакет") end
        if pos==0 then
            if (p.bbUploadNext or 0)>CurTime() then
                return cancel(p,"Подождите секунду и повторите загрузку")
            end
            p.bbUploadNext=CurTime()+1
            cancel(p)
            local total,title=net.ReadUInt(24),string.Trim((net.ReadString():gsub("%c"," ")))
            if total<12 or total>limit then return cancel(p,"Максимальный размер файла 10 МБ") end
            net.ReadString() -- Reserved field in the original upload packet. Never trust a client author.
            local public=net.ReadBool()
            local length=utf8.len(title)
            if not length or length<3 or length>32 then return cancel(p,"Название должно содержать от 3 до 32 символов") end
            if not free(uid) then return cancel(p,"Нет свободных слотов") end
            local dir=root.."/"..uid
            file.CreateDir(dir)
            local path
            repeat path=dir.."/upload_"..os.time().."_"..math.random(1,99999999)..".dat"
            until not file.Exists(path,"DATA") and not library[util.CRC(path)]
            jobs[p]={uid=uid,total=total,title=title,private=not public,pos=0,path=path,part=dir.."/incoming.tmp.dat",untilTime=CurTime()+35}
        end
        local j=jobs[p]
        if not j or j.uid~=uid or j.pos~=pos then return cancel(p,"Загрузка прервана") end
        local n=net.ReadUInt(16)
        if n~=math.min(block,j.total-pos) or bits<n*8+72 then return cancel(p,"Неверный размер блока") end
        local data=net.ReadData(n)
        if not data or #data~=n then return cancel(p,"Ошибка передачи") end
        if pos==0 then
            local header=data:sub(1,4)
            if not (header=="OggS" or (header=="RIFF" and data:sub(9,12)=="WAVE") or data:sub(1,3)=="ID3"
                or (data:byte(1)==255 and data:byte(2)>=224)) then return cancel(p,"Выберите MP3, WAV или OGG") end
            file.Write(j.part,data)
        else file.Append(j.part,data) end
        j.pos=pos+n j.untilTime=CurTime()+35
        if file.Size(j.part,"DATA")~=j.pos then return cancel(p,"Ошибка записи файла") end
        if j.pos<j.total then return reply(p,j.pos) end
        if not free(uid) then return cancel(p,"Слот уже занят") end
        local id=util.CRC(j.path)
        local policy="shaft_rights/"..id..".txt"
        local metadata=util.TableToJSON({private=j.private,title=j.title,nick=p:Nick()})
        file.Write(policy,metadata)
        if file.Read(policy,"DATA")~=metadata then return cancel(p,"Ошибка сохранения данных трека") end
        file.Rename(j.part,j.path)
        if file.Size(j.path,"DATA")~=j.total then file.Delete(policy) return cancel(p,"Ошибка сохранения") end
        jobs[p]=nil
        index()
        if not library[id] then file.Delete(j.path) file.Delete(policy) return reply(p,0,"Слот уже занят") end
        reply(p,j.total)
        if library[id].rights.private then sendList(p) else broadcast() end
    end)
    net.Receive("shaft_access",function(bits,p)
        if bits>1500 or not p:IsFullyAuthenticated() or (p.bbEdit or 0)>CurTime() then return end
        p.bbEdit=CurTime()+0.25
        local id,op=net.ReadString(),net.ReadString()
        local uid,t=p:SteamID64(),library[id]
        if op=="slot" and id=="" and ShaftTrackPurchase then
            local ok,msg=ShaftTrackPurchase(uid)
            if not ok then ShaftNotify(p,msg,1,4) return end
            index() sendList(p) hook.Run("ShaftTrackBalance",p) return
        end
        if not allowed(t,uid) then return end
        if op=="favorite" then
            local key="shaft_fav_"..id
            p:SetPData(key,p:GetPData(key,"0")=="1" and "0" or "1")
            sendList(p) return
        end
        if t.owner~=uid then return end
        if op=="clear" and t.personal and ShaftTrackPurchase then
            local ok,msg=ShaftTrackPurchase(uid,id)
            if not ok then ShaftNotify(p,msg,1,4) return end
            for _,dj in ipairs(player.GetHumans()) do
                if dj:GetNWString("bb_id","")==id then dj:SetNWString("bb_id","") end
            end
            closeReaders(t)
            if t.path:match("/upload_%d+_%d+%.dat$") then file.Delete(t.path) file.Delete(t.policy) end
            index() broadcast() hook.Run("ShaftTrackBalance",p) return
        elseif op:sub(1,6)=="title:" then
            local title=string.Trim((op:sub(7):gsub("%c"," ")))
            if not utf8.len(title) or utf8.len(title)<3 or utf8.len(title)>32 then ShaftNotify(p,"Название должно содержать от 3 до 32 символов.",1,4) return end
            t.rights.title=title
            t.name=title
            for _,dj in ipairs(player.GetHumans()) do
                if dj:GetNWString("bb_id","")==id then dj:SetNWString("bb_title",title) end
            end
        elseif op=="public" then t.rights.private=not t.rights.private
        elseif #op==17 and op:match("^76561%d+$") and op~=uid then
            t.rights[op]=not t.rights[op] or nil
        else return end
        t.rights.nick=t.rights.nick or p:Nick()
        file.Write(t.policy,util.TableToJSON(t.rights))
        for _,dj in ipairs(player.GetHumans()) do
            if dj:GetNWString("bb_id","")==id and not allowed(t,dj:SteamID64()) then dj:SetNWString("bb_id","") end
        end
        if op=="public" then broadcast()
        else
            for _,listener in ipairs(player.GetHumans()) do
                local who=listener:SteamID64()
                if listener:IsFullyAuthenticated() and (who==uid or who==op or (not op:match("^%d+$") and allowed(t,who))) then
                    sendList(listener)
                end
            end
        end
    end)
    -- Each request acknowledges the last chunk. Clients cannot supply paths.
    net.Receive("shaft_bytes",function(bits,p)
        if bits>130 or not p:IsFullyAuthenticated() or (p.bbChunk or 0)>CurTime() then return end
        p.bbChunk=CurTime()+0.01
        local id,pos=net.ReadString(),net.ReadUInt(25)
        local t=library[id]
        if not t or pos>=t.size or pos%block~=0 then return end
        if not allowed(t,p:SteamID64()) then closeReader(p) return end
        local r=readers[p]
        if not r or r.track~=t then
            closeReader(p)
            local f=file.Open(t.path,"rb","DATA")
            if not f then return end
            r={file=f,track=t}
            readers[p]=r
        end
        r.expires=CurTime()+10
        r.file:Seek(pos)
        local n=math.min(block,t.size-pos)
        local bytes=r.file:Read(n)
        if not bytes or #bytes~=n then closeReader(p) return end
        if pos+n==t.size then closeReader(p) end
        net.Start("shaft_bytes") net.WriteString(id) net.WriteUInt(pos,25) net.WriteUInt(t.size,25)
        net.WriteUInt(#bytes,16) net.WriteData(bytes,#bytes) net.Send(p)
    end)
    return {prepare=function(p,id)
        local t=library[id]
        if not allowed(t,p:SteamID64()) then return false end
        p:SetNWString("bb_title",t.name)
        p:SetNWString("bb_author",authorLabel(t))
        return true
    end}
end
file.CreateDir("shaft_cache")
local api={rows={}}
ShaftMusic=api
function api.list()
    net.Start("shaft_list") net.SendToServer()
end
function api.edit(id,op)
    net.Start("shaft_access") net.WriteString(id) net.WriteString(op) net.SendToServer()
end
-- Reliable messages stay ordered. A new first part supersedes an unfinished list.
local incoming
local function readList()
    local size=net.ReadUInt(16)
    if size>0 then incoming=nil return net.ReadData(size) end
    local pos,total,n=net.ReadUInt(25),net.ReadUInt(25),net.ReadUInt(16)
    if pos==1 then incoming={next=1,total=total} end
    if not incoming or pos~=incoming.next or total~=incoming.total or total>18000000
        or n<1 or n~=math.min(block,total-pos+1) then incoming=nil return end
    local part=net.ReadData(n)
    if not part or #part~=n then incoming=nil return end
    incoming[#incoming+1]=part
    incoming.next=pos+n
    if incoming.next<=total then return end
    local data=table.concat(incoming)
    incoming=nil
    return data
end
net.Receive("shaft_list",function()
    local data=readList()
    if not data then return end
    local raw=util.Decompress(data,16777216)
    if not raw then return end
    local result=util.JSONToTable(raw,true,true) or {}
    timer.Remove("ShaftLibraryWait")
    api.rows=result.rows or result
    api.slots,api.used=result.slots or 0,result.used or 0
    api.available={}
    api.sizes={}
    for _,row in ipairs(api.rows) do
        api.available[row.id]=true
        api.sizes[row.id]=row.size
    end
    if api.shopRefresh then api.shopRefresh() end
    if api.refresh then api.refresh() end
end)
timer.Create("ShaftLibraryWait",3,6,function()
    if not api.available and IsValid(LocalPlayer()) then api.list() end
end)
local pending={}
local function ask(id)
    local job=pending[id]
    if not job then return end
    job.sent=RealTime()
    net.Start("shaft_bytes") net.WriteString(id) net.WriteUInt(job.pos,25) net.SendToServer()
end
function api.get(id,callback)
    if not id:match("^%d+$") or #id>10 then return end
    if api.available and not api.available[id] then callback(nil) return end
    if file.Exists(cache(id),"DATA") then
        if not api.sizes or file.Size(cache(id),"DATA")==api.sizes[id] then
            callback("data/"..cache(id)) return
        end
        file.Delete(cache(id))
    end
    if pending[id] then table.insert(pending[id].callbacks,callback) return end
    pending[id]={pos=0,callbacks={callback},retry=0}
    ask(id)
end
function api.progress(id)
    local job=pending[id]
    return job and math.floor(job.pos*100/(job.total or 1))
end
net.Receive("shaft_bytes",function()
    local id,pos,total,n=net.ReadString(),net.ReadUInt(25),net.ReadUInt(25),net.ReadUInt(16)
    local job=pending[id]
    if not job or job.pos~=pos or (job.total and total~=job.total) or total>limit or n~=math.min(block,total-pos) or n<1 then return end
    local bytes=net.ReadData(n)
    if not bytes or #bytes~=n then return end
    local part="shaft_cache/"..id..".tmp.dat"
    if pos==0 then file.Write(part,bytes) else file.Append(part,bytes) end
    job.pos=pos+n job.retry=0 job.total=total
    if job.pos<total then timer.Simple(0.03,function() ask(id) end) return end
    pending[id]=nil
    if file.Size(part,"DATA")==total and (not api.available or api.available[id])
        and (not api.sizes or api.sizes[id]==total) then
        file.Rename(part,cache(id))
    else file.Delete(part) end
    for _,fn in ipairs(job.callbacks) do fn(file.Exists(cache(id),"DATA") and "data/"..cache(id) or nil) end
end)
timer.Create("ShaftMusicRetry",1,0,function()
    for id,j in pairs(pending) do
        if RealTime()-j.sent>2 then
            if j.retry>=3 then
                pending[id]=nil
                file.Delete("shaft_cache/"..id..".tmp.dat")
                for _,fn in ipairs(j.callbacks) do fn(nil) end
            else j.retry=j.retry+1 ask(id) end
        end
    end
end)
return api

