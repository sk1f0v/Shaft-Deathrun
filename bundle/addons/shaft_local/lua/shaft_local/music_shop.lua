-- Client side of TT-Shop. No server paths or credentials enter the drop area.
local music=ShaftMusic
local limit,block=10485760,24576
local upload
local serial=0
local cancelPosition=16777215
local function notify(msg,err) ShaftNotes:AddNote(msg,err and 1 or 0,4) end
local function finish(msg,err)
    if upload and upload.handle then
        upload.handle:Close()
        if upload.temporary then file.Delete("shaft_drop/audio.dat") end
    end
    if upload and IsValid(upload.html) then upload.html:QueueJavascript("resetDrop()") end
    if upload and err and msg then
        msg=upload.filename.." · "..msg
        print("[ShaftMusic] "..msg.." ("..upload.pos.."/"..upload.size..")")
    end
    upload=nil
    timer.Remove("ShaftUploadWait")
    if msg then notify(msg,err) end
    if music.shopRefresh then music.shopRefresh() end
end
local function abort(msg)
    if not upload then return end
    if upload.sent then
        net.Start("shaft_upload_meta")
        net.WriteUInt(upload.serial,32) net.WriteUInt(cancelPosition,24) net.SendToServer()
    end
    finish(msg,true)
end
local function transmit(bytes)
    local j=upload
    if not j or not j.reading then return end
    j.reading=false
    if not bytes or #bytes~=math.min(block,j.size-j.pos) then return abort("Ошибка чтения файла") end
    net.Start("shaft_upload_meta")
    net.WriteUInt(j.serial,32) net.WriteUInt(j.pos,24)
    if j.pos==0 then
        net.WriteUInt(j.size,24) net.WriteString(j.name)
        net.WriteString("") net.WriteBool(j.public)
    end
    net.WriteUInt(#bytes,16) net.WriteData(bytes,#bytes) net.SendToServer()
    j.sent=j.pos+#bytes
end
local function nextBlock()
    local j=upload
    if not j then return end
    j.reading=true
    timer.Create("ShaftUploadWait",35,1,function()
        if upload==j then abort("Нет ответа. Повторите загрузку") end
    end)
    if j.handle then transmit(j.handle:Read(math.min(block,j.size-j.pos)))
    elseif IsValid(j.html) then j.html:QueueJavascript("readPart("..j.pos..")")
    else abort("Загрузка отменена") end
end
-- The preview stays on the client. Never submit the file or metadata before confirmation.
local function number(s,i,n,le,sync)
    if i+n-1>#s then return nil end
    local v=0
    for k=0,n-1 do
        local b=s:byte(le and i+n-1-k or i+k)
        if sync and b>127 then return nil end
        v=v*(sync and 128 or 256)+b
    end
    return v
end
local function textTag(s,encoding)
    if not s or #s>4096 then return end
    if encoding==1 or encoding==2 then
        local le=s:sub(1,2)=="\255\254"
        local i=(le or s:sub(1,2)=="\254\255") and 3 or 1
        local chars={}
        while i<#s do
            local c=number(s,i,2,le)
            i=i+2
            if c==0 then break end
            if c>=0xd800 and c<=0xdbff then
                local low=number(s,i,2,le)
                if not low or low<0xdc00 or low>0xdfff then return end
                c=65536+(c-0xd800)*1024+low-0xdc00
                i=i+2
            elseif c>=0xdc00 and c<=0xdfff then return end
            chars[#chars+1]=utf8.char(c)
        end
        s=table.concat(chars)
    else
        s=s:match("^[^%z]*") or ""
        if not utf8.len(s) then
            if encoding==3 then return end
            s=s:gsub("[\128-\255]",function(b)return utf8.char(b:byte())end)
        end
    end
    s=string.Trim((s:gsub("^\239\187\191",""):gsub("%c"," ")))
    if s~="" then return s end
end
local function readTags(head,tail)
    local title
    if head:sub(1,3)=="ID3" then
        local ver,flags=head:byte(4),head:byte(6)
        local last=math.min(#head,10+(number(head,7,4,false,true) or 0))
        local pos=11
        if ver>=3 and flags%128>=64 then
            pos=pos+(number(head,pos,4,false,ver==4) or 0)+(ver==3 and 4 or 0)
        end
        local header=ver==2 and 6 or 10
        while pos+header-1<=last do
            local key=head:sub(pos,pos+(ver==2 and 2 or 3))
            local size=ver==2 and number(head,pos+3,3) or number(head,pos+4,4,false,ver==4)
            pos=pos+header
            if not size or size<1 or pos+size-1>last then break end
            if key=="TIT2" or key=="TT2" then
                local value=textTag(head:sub(pos+1,pos+size-1),head:byte(pos))
                title=value
            end
            if title then break end
            pos=pos+size
        end
    elseif head:sub(1,4)=="OggS" then
        local mark=head:find("\3vorbis",1,true)
        local pos=mark and mark+7 or head:find("OpusTags",1,true)
        if pos then
            if not mark then pos=pos+8 end
            pos=pos+4+(number(head,pos,4,true) or 0)
            local count=number(head,pos,4,true) or 0
            pos=pos+4
            for i=1,math.min(count,256) do
                local size=number(head,pos,4,true)
                pos=pos+4
                if not size or pos+size-1>#head then break end
                local key,val=head:sub(pos,pos+size-1):match("^([%a]+)=(.+)$")
                if key and key:upper()=="TITLE" then title=textTag(val,3) end
                pos=pos+size
            end
        end
    elseif head:sub(1,4)=="RIFF" and head:sub(9,12)=="WAVE" then
        for _,s in ipairs({head,tail}) do
            local pos=s:find("INFO",1,true)
            if pos and pos>8 and s:sub(pos-8,pos-5)=="LIST" then
                local last=math.min(#s,pos-1+number(s,pos-4,4,true))
                pos=pos+4
                while pos+7<=last do
                    local key,n=s:sub(pos,pos+3),number(s,pos+4,4,true)
                    pos=pos+8
                    if pos+n-1>last then break end
                    if key=="INAM" then title=textTag(s:sub(pos,pos+n-1)) end
                    pos=pos+n+n%2
                end
            end
        end
    end
    if tail:sub(-128,-126)=="TAG" then
        title=title or textTag(tail:sub(-125,-96))
    end
    return title
end
local function suggest(name,head,tail)
    local base=name:gsub("%.[^.]+$",""):gsub("_"," "):gsub("–","-"):gsub("—","-")
    base=string.Trim((base:gsub("^%d%d?%d?[%.%-]%s+","")))
    local _,song=base:match("^(.-)%s+%-%s+(.+)$")
    local ok,title=pcall(readTags,head or "",tail or "")
    if not ok then title=nil end
    return title or string.Trim(song or base)
end
local function begin(name,size,html,handle,temporary,head,tail)
    if upload or type(size)~="number" or size<12 or size>limit or size%1~=0 then
        if handle then handle:Close() end
        return notify(upload and "Дождитесь завершения загрузки" or "Допустимый размер файла до 10 МБ",true)
    end
    serial=(serial+1)%4294967296
    local j={filename=string.GetFileFromFilename(name):gsub("%c"," "),size=size,pos=0,html=html,handle=handle,public=false,serial=serial,temporary=temporary}
    upload=j
    local win=vgui.Create(".CCFrame")
    win:SetTitle("Загрузка трека · "..name) win:SetSize(430,278) win:Center() win:MakePopup()
    win:SetDeleteOnClose(true)
    local function entry(label,y)
        local l=vgui.Create("DLabel",win)
        l:SetPos(16,y) l:SetSize(398,25) l:SetText(label) l:SetFont("S_Regular_20") l:SetTextColor(color_white)
        local e=vgui.Create("DTextEntry",win)
        e:SetPos(16,y+27) e:SetSize(398,32) e:SetFont("S_Regular_20")
        e:SetPlaceholderText("От 3 до 32 символов")
        return e
    end
    local title=entry("Название трека",35)
    local author=vgui.Create("DLabel",win)
    author:SetPos(16,108) author:SetSize(398,28) author:SetFont("S_Regular_20")
    author:SetTextColor(color_white) author:SetText("Автор: "..LocalPlayer():Nick())
    if handle and handle.Seek then
        head=handle:Read(math.min(size,262144))
        if size>262144 then
            handle:Seek(size-16384)
            tail=handle:Read(16384)
        else tail=head end
        handle:Seek(0)
    end
    local song=suggest(name,head,tail)
    title:SetValue(song)
    local shared=vgui.Create("DCheckBoxLabel",win)
    shared:SetPos(16,152) shared:SetSize(396,24) shared:SetText("Доступен всем")
    shared:SetFont("S_Regular_20") shared:SetTextColor(color_white) shared:SetValue(false)
    local hint=vgui.Create("DLabel",win)
    hint:SetPos(16,178) hint:SetSize(398,26) hint:SetFont("S_Light_17") hint:SetTextColor(color_white)
    hint:SetText("Трек будет доступен только вам")
    shared.OnChange=function(_,on)
        hint:SetText(on and "Трек появится в общей библиотеке" or "Трек будет доступен только вам")
    end
    local cancel=vgui.Create(".CCButton",win)
    cancel:SetPos(16,218) cancel:SetSize(194,42) cancel.Text="Отмена" cancel.Font="S_Regular_20"
    cancel.DoClick=function() win:Close() end
    local save=vgui.Create(".CCButton",win)
    save:SetPos(220,218) save:SetSize(194,42) save.Text="Загрузить" save.Font="S_Regular_20"
    win.OnRemove=function()
        if upload==j and not j.confirmed then finish() end
    end
    save.DoClick=function()
        if upload~=j or j.confirmed then return end
        j.name=string.Trim((title:GetValue():gsub("%c"," ")))
        local length=utf8.len(j.name)
        if not length or length<3 or length>32 then
            hint:SetText("Введите название от 3 до 32 символов")
            return
        end
        j.public=shared:GetChecked()==true
        j.confirmed=true
        win:Close()
        nextBlock()
    end
    title:RequestFocus()
end
net.Receive("shaft_upload_meta",function()
    local token,pos,msg=net.ReadUInt(32),net.ReadUInt(24),net.ReadString()
    local j=upload
    if not j or token~=j.serial or not j.confirmed then return end
    if msg~="" then return finish(msg,true) end
    if pos<=j.pos then return end
    if pos~=j.sent then return abort("Загрузка прервана") end
    if pos==j.size then return finish("Трек загружен") end
    j.pos=pos
    timer.Simple(.025,function() if upload==j then nextBlock() end end)
end)
local function localFile()
    local menu=DermaMenu()
    local count=0
    local function choose(name)
        if upload then return end
        local handle=file.Open("shaft_drop/"..name,"rb","DATA")
        if not handle then return notify("Не удалось открыть файл",true) end
        begin(name,handle:Size(),nil,handle,false)
    end
    for _,filename in ipairs(file.Find("shaft_drop/*","DATA") or {}) do
        local name=filename
        local ext=string.lower(string.GetExtensionFromFilename(name) or "")
        if (ext=="mp3" or ext=="ogg" or ext=="wav") and not name:find("[/\\]") then
            menu:AddOption(name,function() choose(name) end)
            count=count+1
        end
    end
    if count==0 then
        menu:Remove()
        return Derma_Message("Скопируйте MP3, OGG или WAV в garrysmod/data/shaft_drop внутри папки Garry’s Mod. Затем нажмите кнопку ещё раз и выберите трек.","Мои треки","Понятно")
    end
    menu:Open()
end
local function dropField(parent)
    file.CreateDir("shaft_drop")
    local field=vgui.Create("DPanel",parent)
    field:Dock(TOP) field:DockMargin(10,0,10,10) field:SetTall(90)
    field.Paint=function(_,w,h)
        surface.SetDrawColor(94,130,158,85) surface.DrawOutlinedRect(0,0,w,h)
        local text=upload and not upload.confirmed and "Данные трека" or upload and ("Загрузка · "..math.floor(upload.pos*100/upload.size).."%") or "Перетащите MP3 сюда"
        draw.SimpleText(text,"S_Regular_20",w/2,h/2-10,color_white,1,1)
        draw.SimpleText("MP3, OGG, WAV до 10 МБ","S_Light_15",w/2,h/2+12,Color(196,196,196),1,1)
    end
    -- Windowless CEF can receive DOM drops on some clients. Windows Explorer
    -- drops on the local build are also accepted by the matching native target.
    local html=vgui.Create("DHTML",field)
    html:Dock(FILL)
    html:AddFunction("shaft","start",function(name,size,head,tail)
        if upload then html:QueueJavascript("resetDrop()") notify("Сначала завершите загрузку текущего трека",true) return end
        begin(name,size,html,nil,false,util.Base64Decode(head),util.Base64Decode(tail))
    end)
    html:AddFunction("shaft","send",function(data)
        if upload and upload.confirmed and upload.html==html then transmit(util.Base64Decode(data)) end
    end)
    html:AddFunction("shaft","busy",function() notify("Дождитесь завершения загрузки текущего трека",true) end)
    html:AddFunction("shaft","error",function(msg)
        if upload and upload.html==html then abort(msg) else notify(msg,true) end
    end)
    html.OnRemove=function()
        if upload and upload.html==html then
            local j=upload
            timer.Simple(0,function()
                if upload==j and j.sent~=j.size then abort("Загрузка отменена") end
            end)
        end
    end
    html:SetHTML([[
    <meta charset="utf-8"><style>html,body{margin:0;height:100%;background:transparent}
    .over{background:rgba(94,130,158,.30)}</style><body><script>
    var track;
    function resetDrop(){track=null;document.body.className=''}
    document.ondragover=function(e){e.preventDefault();e.dataTransfer.dropEffect='copy';document.body.className='over'};
    document.ondragleave=function(){document.body.className=''};
    document.ondrop=function(e){
      e.preventDefault();document.body.className='';
      if(track){shaft.busy();return;}
      var files=e.dataTransfer.files,file=files[0];
      if(files.length!==1||!/\.(mp3|wav|ogg)$/i.test(file.name)||file.size>10485760||file.size<12){
        shaft.error('Перетащите один MP3, OGG или WAV до 10 МБ');return;
      }
      track=file;
      function preview(blob,done){
        var r=new FileReader();
        r.onerror=function(){done('')};
        r.onload=function(){done(r.result.split(',')[1]||'')};
        r.readAsDataURL(blob);
      }
      preview(file.slice(0,24576),function(head){
        preview(file.slice(Math.max(0,file.size-16384)),function(tail){
          if(track===file)shaft.start(file.name,file.size,head,tail);
        });
      });
    };
    function readPart(pos){
      var r=new FileReader();
      r.onerror=function(){shaft.error('Ошибка чтения файла')};
      r.onload=function(){shaft.send(r.result.split(',')[1])};
      r.readAsDataURL(track.slice(pos,pos+24576));
    }
    </script>]])
    if not system.IsWindows() or not game.GetIPAddress():match("^127%.0%.0%.[24]:27016$") then return end
    local area="shaft_drop/area.txt"
    local receipt="shaft_drop/ready.txt"
    local token=util.CRC(tostring(SysTime()))
    local nextUpdate=0
    field.Think=function(self)
        if RealTime()<nextUpdate then return end
        nextUpdate=RealTime()+.25
        if not self:IsVisible() or gui.IsGameUIVisible() or upload then file.Delete(area) return end
        local x,y=self:LocalToScreen(0,0)
        local _,top=parent:LocalToScreen(0,0)
        local w,h=self:GetSize()
        if y<top or y+h>top+parent:GetTall() or w<100 or x<0 or y<0 or x+w>ScrW() or y+h>ScrH() then file.Delete(area) return end
        file.Write(area,table.concat({token,x,y,w,h,ScrW(),ScrH()},","))
        if not file.Exists(receipt,"DATA") then return end
        local id,name=(file.Read(receipt,"DATA") or ""):match("^(%d+):(.+)$")
        file.Delete(receipt)
        if id~=token then file.Delete("shaft_drop/audio.dat") return end
        if name=="!" then return notify("Перетащите один MP3, OGG или WAV до 10 МБ",true) end
        local handle=file.Open("shaft_drop/audio.dat","rb","DATA")
        if handle then begin(name,handle:Size(),nil,handle,true) end
    end
    field.OnRemove=function() file.Delete(area) end
end
function music.manage(t)
    local menu=DermaMenu()
    local function field(label,value,key)
        menu:AddOption(label,function()
            Derma_StringRequest("Бумбокс",label.." (3–32 символа)",value,function(v) music.edit(t.id,key..":"..v) end)
        end)
    end
    field("Название трека",t.name,"title")
    menu:AddOption(t.public and "Убрать из общих" or "Сделать общим",function() music.edit(t.id,"public") end)
    local sub=menu:AddSubMenu("Выдать доступ")
    local names={}
    for _,p in ipairs(player.GetHumans()) do
        local uid=p:SteamID64()
        names[uid]=p:Nick()
        if p~=LocalPlayer() and not t.grants[uid] then
            sub:AddOption(names[uid],function() music.edit(t.id,uid) end)
        end
    end
    sub:AddOption("По SteamID64",function()
        Derma_StringRequest("Выдать доступ","SteamID64","",function(uid)
            if #uid==17 and uid:match("^76561%d+$") and not t.grants[uid] then music.edit(t.id,uid) end
        end)
    end)
    for id,on in pairs(t.grants) do
        local uid=tostring(id)
        if on==true and uid:match("^76561%d+$") then
            menu:AddOption("Закрыть доступ · "..(names[uid] or uid),function() music.edit(t.id,uid) end)
        end
    end
    if t.personal then
        menu:AddOption("Очистить слот · 7 плюшек",function()
            Derma_Query("Удалить трек за 7 плюшек? Слот останется.","Бумбокс","Очистить",function() music.edit(t.id,"clear") end,"Отмена")
        end)
    end
    menu:Open()
end
function music.inventory(parent)
    local list=vgui.Create("DScrollPanel",parent) list:Dock(FILL)
    local function button(text,fn)
        local b=vgui.Create(".CCButton",list)
        b:Dock(TOP) b:SetTall(40) b:DockMargin(5,2,5,2)
        b.Text=text b.Font="S_Regular_20" b.DoClick=fn
        return b
    end
    local function render()
        if not IsValid(list) or upload then return end
        list:Clear()
        local free=(music.slots or 0)-(music.used or 0)
        local title=vgui.Create("DLabel",list)
        title:Dock(TOP) title:SetTall(48) title:SetFont("S_Light_25") title:SetTextColor(color_white)
        title:SetText("  Слотов: "..(music.slots or 0).."     Свободно: "..free)
        if free>0 then
            dropField(list)
            local source=button("Из папки shaft_drop",function()
                if not upload then return localFile() end
                if upload.confirmed and upload.sent~=upload.size then abort("Загрузка отменена") end
            end)
            source:SetTooltip("Garry’s Mod / garrysmod / data / shaft_drop")
            source.Think=function(self)
                self.Text=not upload and "Из папки shaft_drop" or not upload.confirmed and "Данные трека"
                    or upload.sent==upload.size and "Сохранение…" or "Отменить загрузку"
            end
        elseif (music.slots or 0)==0 then
            local empty=vgui.Create("DLabel",list)
            empty:Dock(TOP) empty:SetTall(35) empty:SetFont("S_Regular_17")
            empty:SetText("  Музыкальный слот можно купить в магазине TT-Shop")
        end
        for _,track in ipairs(music.rows) do
            if track.mine and track.personal then
                local t=track
                local grants=0
                for id,v in pairs(t.grants) do if v==true and tostring(id):match("^76561%d+$") then grants=grants+1 end end
                local access=t.public and "Общий" or grants>0 and ("Доступ выдан · "..grants) or "Только я"
                local b=button(t.author.." - "..t.name.."   /   "..access,function() music.manage(t) end)
                b:SetTooltip(t.author.." · "..t.name)
            end
        end
    end
    music.shopRefresh=render
    list.OnRemove=function() if music.shopRefresh==render then music.shopRefresh=nil end end
    render()
    music.list()
end

