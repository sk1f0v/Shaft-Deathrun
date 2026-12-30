local M=ShaftMarket
local q=sql.SQLStr
local function db(s)
    local r=sql.Query(s)
    if r==false then ErrorNoHalt("[Market SQL] "..sql.LastError().."\n") error("Ошибка базы",0) end
    return r or {}
end
local function one(s,msg) local t=db(s)[1] if not t then error(msg or "Запись не найдена",0) end return t end
local function num(s,min,max)
    local n=tonumber(s)
    if not n or n~=math.floor(n) or n<(min or 1) or n>(max or 1000000000) then error("Некорректное число",0) end
    return n
end
local function check(ok,msg) if not ok then error(msg,0) end end
local function atomic(fn)
    db("BEGIN IMMEDIATE")
    local ok,res=pcall(fn)
    if not ok then db("ROLLBACK") error(res,0) end
    if sql.Query("COMMIT")==false then sql.Query("ROLLBACK") error("Ошибка записи",0) end
    return res
end
db("CREATE TABLE IF NOT EXISTS shaft_bags(uid TEXT PRIMARY KEY, box INTEGER DEFAULT 1,key INTEGER DEFAULT 1)")
db("CREATE TABLE IF NOT EXISTS shaft_goods(id INTEGER PRIMARY KEY AUTOINCREMENT,owner TEXT,kind INTEGER,worn INTEGER DEFAULT 0,listed INTEGER DEFAULT 0)")
db("CREATE TABLE IF NOT EXISTS shaft_lots(id INTEGER PRIMARY KEY AUTOINCREMENT,seller TEXT,good INTEGER,price INTEGER,buyer TEXT DEFAULT '',expires INTEGER)")
db("CREATE INDEX IF NOT EXISTS shaft_lots_expiry ON shaft_lots(expires)")
db("CREATE TABLE IF NOT EXISTS shaft_events(id INTEGER PRIMARY KEY AUTOINCREMENT,uid TEXT,note TEXT,stamp INTEGER)")
db("CREATE TABLE IF NOT EXISTS shaft_limits(uid TEXT PRIMARY KEY,mute INTEGER DEFAULT 0,gag INTEGER DEFAULT 0,ban INTEGER DEFAULT 0)")
if not sql.QueryValue("SELECT sql FROM sqlite_master WHERE name='shaft_goods'"):find("stored") then
    db("ALTER TABLE shaft_goods ADD COLUMN stored INTEGER DEFAULT 0")
end
db("CREATE INDEX IF NOT EXISTS shaft_goods_owner_state ON shaft_goods(owner,stored,listed)")
db("CREATE INDEX IF NOT EXISTS shaft_events_owner ON shaft_events(uid,id)")
local pointRewards={}
for c,spec in ipairs(M.cases) do
    for i,v in ipairs(spec.drops) do
        if v.points then pointRewards[#pointRewards+1]="(c="..c.." AND reward="..i..")" end
    end
end
local inventoryFilter=#pointRewards>0 and " AND NOT ("..table.concat(pointRewards," OR ")..")" or ""
local function count(uid,stored)
    local n=tonumber(sql.QueryValue("SELECT COUNT(*) FROM shaft_goods WHERE owner="..q(uid).." AND stored="..stored))
    n=n+tonumber(sql.QueryValue("SELECT COUNT(*) FROM shaft_case_drops WHERE uid="..q(uid).." AND stored="..stored.." AND id NOT IN (SELECT drop_id FROM shaft_craft_spent)"..inventoryFilter))
    if stored==0 then n=n+tonumber(sql.QueryValue("SELECT COUNT(*) FROM shaft_lots WHERE buyer="..q(uid))) end
    return n
end
local function move(uid,id,to)
    local dest=to and 1 or 0
    local row=one("SELECT kind,stored FROM shaft_goods WHERE listed=0 AND owner="..q(uid).." AND id="..num(id))
    check(tonumber(row.stored)~=dest,"Предмет уже там")
    check(count(uid,dest)<(to and 300 or 70),to and "В хранилище нет свободных слотов" or "В инвентаре нет свободных слотов")
    db("UPDATE shaft_goods SET worn=0,stored="..dest.." WHERE id="..num(id))
    return M.items[tonumber(row.kind)][1]
end
local function record(uid,note)
    db("INSERT INTO shaft_events(uid,note,stamp) VALUES("..q(uid)..","..q(note)..","..os.time()..")")
end
local function bag(uid)
    db("INSERT OR IGNORE INTO shaft_bags(uid) VALUES("..q(uid)..")")
    return one("SELECT box,key FROM shaft_bags WHERE uid="..q(uid))
end
local function wallet(uid,delta)
    local row=one("SELECT points FROM shaft_profiles_v1 WHERE uid="..q(uid),"Нет профиля")
    local n=tonumber(row.points)+delta
    check(n>=0 and n<=2000000000,"Недостаточно поинтов или превышен лимит")
    if delta~=0 then db("UPDATE shaft_profiles_v1 SET points="..n.." WHERE uid="..q(uid)) end
    return n
end
local function buy(uid,k)
    check(M.cost[k],"Нет товара")
    bag(uid)
    wallet(uid,-M.cost[k])
    db("UPDATE shaft_bags SET "..k.."="..k.."+1 WHERE uid="..q(uid))
    record(uid,M.names[k].."  −"..M.cost[k])
end
db("CREATE TABLE IF NOT EXISTS shaft_gifts(uid TEXT PRIMARY KEY,stamp INTEGER)")
local season=CreateConVar("shaft_newyear","1",FCVAR_ARCHIVE,"0 off, 1 December and January, 2 always",0,2)
local function gift(uid,now)
    local last=tonumber(sql.QueryValue("SELECT stamp FROM shaft_gifts WHERE uid="..q(uid))) or 0
    if now-last<3600 then return end
    local slot=count(uid,0)>=70 and 1 or 0
    if slot==1 and count(uid,1)>=300 then return end
    local kind=math.random(#M.items)
    db("INSERT INTO shaft_goods(owner,kind,stored) VALUES("..q(uid)..","..kind..","..slot..")")
    db("INSERT OR REPLACE INTO shaft_gifts VALUES("..q(uid)..","..now..")")
    record(uid,"Новогодний подарок  ·  "..M.items[kind][1])
    return M.items[kind][1]
end
local function open(uid)
    check(count(uid,0)<70,"Перенесите предмет в хранилище")
    local b=bag(uid)
    check(tonumber(b.box)>0 and tonumber(b.key)>0,"Нужны кейс и ключ")
    db("UPDATE shaft_bags SET box=box-1,key=key-1 WHERE uid="..q(uid))
    local roll=math.random(100)
    for k,g in ipairs(M.items) do
        roll=roll-g[3]
        if roll<=0 then
            db("INSERT INTO shaft_goods(owner,kind) VALUES("..q(uid)..","..k..")")
            local id=tonumber(sql.QueryValue("SELECT last_insert_rowid()"))
            record(uid,"Кейс  ·  "..g[1].." #"..id)
            return id,k
        end
    end
    error("Неверные веса",0)
end
local function good(uid,id)
    return one("SELECT * FROM shaft_goods WHERE id="..num(id).." AND owner="..q(uid).." AND listed=0 AND stored=0","Предмет недоступен")
end
local function give(uid,id,to)
    good(uid,id)
    db("UPDATE shaft_goods SET worn=0,owner="..q(to).." WHERE id="..id)
end
local function list(uid,id,cost,duration)
    good(uid,id)
    check(duration==300 or duration==3600 or duration==86400,"Неверный срок")
    check(tonumber(sql.QueryValue("SELECT count(*) FROM shaft_lots WHERE seller="..q(uid)))<10,"Лимит 10 лотов")
    db("UPDATE shaft_goods SET worn=0,listed=1 WHERE id="..id)
    db("INSERT INTO shaft_lots(seller,good,price,expires) VALUES("..q(uid)..","..id..","..num(cost,1,1000000)..","..(os.time()+duration)..")")
    local lot=tonumber(sql.QueryValue("SELECT last_insert_rowid()"))
    record(uid,"Лот №"..lot.."  ·  предмет #"..id)
    return lot
end
local function lot(id) return one("SELECT * FROM shaft_lots WHERE id="..num(id),"Лот закрыт") end
local function bid(uid,id,amount)
    local l=lot(id)
    check(l.seller~=uid and l.buyer~=uid,"Ставка недоступна")
    check(count(uid,0)<70,"Освободите место для лота")
    check(tonumber(l.expires)>os.time(),"Торги закончились")
    num(amount,tonumber(l.price)+(l.buyer=="" and 0 or 1),1000000)
    wallet(uid,-amount)
    if l.buyer~="" then wallet(l.buyer,tonumber(l.price)) record(l.buyer,"Ставка перебита  ·  +"..l.price) end
    db("UPDATE shaft_lots SET buyer="..q(uid)..",price="..amount.." WHERE id="..id)
    record(uid,"Ставка №"..id.."  ·  −"..amount)
end
local function close(id,cancel)
    local l=lot(id)
    if cancel then check(l.seller==cancel and l.buyer=="","Нельзя снять лот со ставкой")
    else check(tonumber(l.expires)<=os.time(),"Торги продолжаются") end
    db("UPDATE shaft_goods SET listed=0 WHERE id="..num(l.good))
    if l.buyer~="" then
        give(l.seller,l.good,l.buyer)
        wallet(l.seller,tonumber(l.price))
        record(l.buyer,"Выигран лот №"..id.."  ·  #"..l.good)
        record(l.seller,"Продан лот №"..id.."  ·  +"..l.price)
    else record(l.seller,"Возвращён предмет #"..l.good) end
    db("DELETE FROM shaft_lots WHERE id="..id)
end
local function exchange(t)
    local a,b=t.a,t.b
    local x,y=t[a],t[b]
    check(count(a,0)-#x.items+#y.items<=70 and count(b,0)-#y.items+#x.items<=70,"Нет места для обмена")
    check(a~=b and (#x.items+#y.items+x.points+y.points)>0,"Обмен пуст")
    wallet(a,-x.points) wallet(b,-y.points)
    for _,id in ipairs(x.items) do give(a,id,b) end
    for _,id in ipairs(y.items) do give(b,id,a) end
    wallet(a,y.points) wallet(b,x.points)
    record(a,"Обмен  ·  отдано "..#x.items..", получено "..#y.items.."  ·  Δ "..(y.points-x.points))
    record(b,"Обмен  ·  отдано "..#y.items..", получено "..#x.items.."  ·  Δ "..(x.points-y.points))
end
local function admin(uid)
    return uid~="" and uid==string.Trim(file.Read("shaft_owner.txt","DATA") or "")
end
db("CREATE TABLE IF NOT EXISTS shaft_tt(uid TEXT PRIMARY KEY,balance INTEGER DEFAULT 0,expires INTEGER DEFAULT 0,radio INTEGER DEFAULT 0)")
db("CREATE TABLE IF NOT EXISTS shaft_tt_wear(uid TEXT PRIMARY KEY,radio INTEGER DEFAULT 0,camera INTEGER DEFAULT 0)")
local function tt(uid)
    db("INSERT OR IGNORE INTO shaft_tt(uid) VALUES("..q(uid)..")")
    local row=one("SELECT * FROM shaft_tt WHERE uid="..q(uid))
    row.access=tonumber(row.radio)==1
    local worn=db("SELECT radio,camera FROM shaft_tt_wear WHERE uid="..q(uid))[1] or {}
    row.radioWorn=row.access and tonumber(worn.radio)==1
    row.cameraWorn=tonumber(row.expires)>os.time() and tonumber(worn.camera)==1
    row.premium=tonumber(row.expires)>os.time()
    return row
end
function ShaftRadioAccess(p)
    return tt(p:SteamID64()).radioWorn
end
local function ttBuy(uid,id)
    local product=M.tt[num(id,1,#M.tt)]
    check(not product.trackSlot,"Используйте покупку музыкального слота")
    local row=tt(uid)
    check(tonumber(row.balance)>=product.price,"Недостаточно средств для покупки")
    local update
    if product.days then
        local untilTime=math.max(tonumber(row.expires),os.time())+product.days*86400
        update="expires="..untilTime
    else
        check(not row.access,"Такой предмет уже был куплен ранее")
        update="radio=1"
    end
    db("UPDATE shaft_tt SET balance=balance-"..product.price..","..update.." WHERE uid="..q(uid))
    record(uid,product.title.." · −"..product.price.." плюшек")
    return "Ты купил "..product.title
end
-- Prices from Shaft backend config/economy.php. Charges and slot state commit together.
db("CREATE TABLE IF NOT EXISTS shaft_track_slots(uid TEXT PRIMARY KEY,slots INTEGER NOT NULL)")
db("CREATE TABLE IF NOT EXISTS shaft_track_removed(uid TEXT,track TEXT,PRIMARY KEY(uid,track))")
local function trackPurchase(uid,track)
        local cost=track and 7 or 20
        check(tonumber(tt(uid).balance)>=cost,"Недостаточно плюшек")
        if track then
            check(not sql.QueryValue("SELECT 1 FROM shaft_track_removed WHERE uid="..q(uid).." AND track="..q(track)),"Слот уже очищен")
            db("INSERT INTO shaft_track_removed VALUES("..q(uid)..","..q(track)..")")
        else
            db("INSERT OR IGNORE INTO shaft_track_slots VALUES("..q(uid)..",0)")
            db("UPDATE shaft_track_slots SET slots=slots+1 WHERE uid="..q(uid))
        end
        db("UPDATE shaft_tt SET balance=balance-"..cost.." WHERE uid="..q(uid))
        record(uid,(track and "Очистка музыкального слота" or "Музыкальный слот").." · −"..cost)
end
function ShaftTrackPurchase(uid,track)
    return pcall(atomic,function() trackPurchase(uid,track) end)
end
local function limits(uid)
    return db("SELECT * FROM shaft_limits WHERE uid="..q(uid))[1] or {}
end
local function allowed(uid) return tonumber(limits(uid).ban or 0)<=os.time() end
hook.Add("CheckPassword","ShaftModeration",function(id)
    if not allowed(id) then return false,"Блокировка Shaft.CC активна" end
end)
hook.Add("PlayerSay","ShaftModeration",function(p) if p:GetNWBool("shaft_mute") or p:GetNWBool("ulx_muted") then return "" end end)
hook.Add("PlayerCanHearPlayersVoice","ShaftModeration",function(_,p) if p:GetNWBool("shaft_gag") or p:GetNWBool("ulx_gagged") then return false end end)
local function online(uid)
    for _,p in ipairs(player.GetHumans()) do if p:SteamID64()==uid and p.ShaftProfile then return p end end
end
local function transfer(uid,target,value)
    check(isstring(target) and target~=uid and online(target),"Выберите другого игрока на сервере")
    local amount=num(value,1,1000000)
    wallet(uid,-amount)
    wallet(target,amount)
    record(uid,"Перевод игроку "..target.."  −"..amount)
    record(target,"Перевод от "..uid.."  +"..amount)
end
local function syncPlayer(p)
    if not IsValid(p) or not p.ShaftProfile then return end
    local uid=p:SteamID64()
    local l=limits(uid)
    p:SetNWBool("shaft_mute",l.mute=="1")
    p:SetNWBool("shaft_gag",l.gag=="1")
    p:SetNWInt("shaft_points",wallet(uid,0))
    p:SetNWInt("shaft_hat",tonumber(sql.QueryValue("SELECT kind FROM shaft_goods WHERE owner="..q(uid).." AND worn=1")) or 0)
end
hook.Add("PlayerSpawn","ShaftMarketSync",function(p) timer.Simple(1,function() syncPlayer(p) end) end)
local maps=include("shaft_local/maps.lua")
local function moderate(uid,d)
    check(admin(uid),"Нет прав")
    local cmd=d.cmd
    check(M.admin[cmd],"Неизвестная операция")
    local who=tostring(d.who or "")
    local target=online(who)
    local actor=online(uid)
    local value=string.Trim(tostring(d.value or ""):gsub("%c"," ")):sub(1,140)
    if cmd=="map" then
        check(table.HasValue(maps,value),"Нет карты")
        timer.Simple(1,function() RunConsoleCommand("changelevel",value) end)
    elseif cmd=="announce" then
        check(#value>0,"Введите текст")
        DR:ChatBroadcast(value)
    else
        check(who:match("^%d+$") and #who==17,"Выберите игрока")
        if cmd~="unban" then check(IsValid(target),"Игрок вышел") end
        if cmd=="respawn" then target:Spawn()
        elseif cmd=="heal" then target:SetHealth(target:GetMaxHealth())
        elseif cmd=="freeze" or cmd=="unfreeze" then target:Freeze(cmd=="freeze")
        elseif cmd=="bring" or cmd=="goto_player" then
            check(who~=uid,"Выберите другого игрока")
            local a,b=actor,target
            if cmd=="bring" then a,b=b,a end
            local dest=b:GetPos()+b:GetRight()*55
            check(not util.TraceHull({start=dest,endpos=dest,mins=a:OBBMins(),maxs=a:OBBMaxs(),filter=a}).Hit,"Недостаточно места")
            a:SetPos(dest)
        else
            check(who~=uid or cmd=="unban","Нельзя ограничить владельца")
            local field=({mute="mute",unmute="mute",gag="gag",ungag="gag",ban="ban",unban="ban"})[cmd]
            if field then
                db("INSERT OR IGNORE INTO shaft_limits(uid) VALUES("..q(who)..")")
                local v=cmd=="ban" and os.time()+1800 or (cmd:sub(1,2)=="un" and 0 or 1)
                db("UPDATE shaft_limits SET "..field.."="..v.." WHERE uid="..q(who))
            end
            if cmd=="kick" or cmd=="ban" then target:Kick("Shaft.CC: "..M.admin[cmd]) end
        end
    end
    record("@admin",uid.."  "..M.admin[cmd].."  "..who.."  "..value)
end
M.activeTrades=M.activeTrades or {}
local trades=M.activeTrades
local function other(t,u) return t.a==u and t.b or t.a end
local logTrades=CreateConVar("shaft_trade_log","0",FCVAR_NONE,"Log trade stages without player data")
local function traceTrade(t,stage)
    if logTrades:GetBool() then print("[ShaftTrade] #"..tostring(t and t.id or "-").." "..stage) end
end
local function stop(t)
    traceTrade(t,"closed")
    if trades[t.a]==t then trades[t.a]=nil end
    if trades[t.b]==t then trades[t.b]=nil end
end
local serial=M.tradeSerial or 0
for _,trade in pairs(trades) do serial=math.max(serial,trade.id) end
local function editTrade(uid,d)
    if d.op=="invite" then
        local v=tostring(d.who)
        for _,id in ipairs({uid,v}) do
            local old=trades[id]
            if old and old.expires<=os.time() then stop(old) end
        end
        if not online(v) then traceTrade(nil,"offline")
        elseif trades[v] or trades[uid] then traceTrade(trades[v] or trades[uid],"busy") end
        check(uid~=v and online(v) and not trades[v] and not trades[uid],"Игрок занят или вышел")
        serial=serial+1
        M.tradeSerial=serial
        local t={a=uid,b=v,rev=1,id=serial,expires=os.time()+10,chat={}}
        t[uid]={items={},points=0} t[v]={items={},points=0}
        trades[uid]=t trades[v]=t
        traceTrade(t,"invite")
        return
    end
    local t=trades[uid]
    check(t and t.id==d.id and t.expires>os.time(),"Обмен завершен")
    if d.op=="cancel" then
        local partner=online(other(t,uid))
        stop(t)
        return nil,partner,online(uid):Nick().." отменил обмен"
    end
    if d.op=="accept" then check(uid==t.b and not t.active,"Нет приглашения") check(online(t.a),"Игрок вышел") t.active=true t.expires=os.time()+180 traceTrade(t,"accepted") return end
    check(t.active and online(other(t,uid)),"Нет активного обмена")
    if d.op=="say" then
        check(isstring(d.text) and #d.text<=300,"Длинное сообщение")
        table.insert(t.chat,online(uid):Nick()..": "..d.text:gsub("%c"," "))
        if #t.chat>4 then table.remove(t.chat,1) end
        return
    end
    check(d.rev==t.rev,"Условия изменились, проверьте ещё раз")
    local x=t[uid]
    if d.op=="offer" then
        check(istable(d.items) and #d.items<=8,"До 8 предметов")
        local seen={}
        local goods={}
        for _,raw in ipairs(d.items) do
            local id=num(raw)
            check(not seen[id],"Дубликат") seen[id]=true
            good(uid,id) table.insert(goods,id)
        end
        x.points=num(d.points,0,math.min(1000000,wallet(uid,0)))
        x.items=goods
        t[t.a].ready=false t[t.b].ready=false
        t.rev=t.rev+1
    elseif d.op=="ready" then
        check(not x.ready,"Вы уже подтвердили")
        if t[other(t,uid)].ready then
            exchange(t)
            stop(t)
            return "Обмен завершен",online(other(t,uid)),"Обмен завершен"
        else x.ready=true end
    else error("Неизвестное действие",0) end
end
local function events(uid)
    return db("SELECT note,stamp FROM shaft_events WHERE uid="..q(uid).." ORDER BY id DESC LIMIT 12")
end
local function lots()
    return db([[SELECT l.id,l.seller,l.buyer,l.price,l.expires,l.good,g.kind,p.nick
        FROM shaft_lots l JOIN shaft_goods g ON g.id=l.good JOIN shaft_profiles_v1 p ON p.uid=l.seller
        ORDER BY l.expires LIMIT 100]])
end
db("CREATE TABLE IF NOT EXISTS shaft_case_stock(uid TEXT,c INTEGER,box INTEGER DEFAULT 0,key INTEGER DEFAULT 0,PRIMARY KEY(uid,c))")
db("CREATE TABLE IF NOT EXISTS shaft_case_drops(id INTEGER PRIMARY KEY AUTOINCREMENT,uid TEXT,c INTEGER,reward INTEGER,stamp INTEGER)")
db("CREATE TABLE IF NOT EXISTS shaft_craft_spent(drop_id INTEGER PRIMARY KEY,stamp INTEGER)")
if not sql.QueryValue("SELECT sql FROM sqlite_master WHERE name='shaft_case_drops'"):find("stored") then
    db("ALTER TABLE shaft_case_drops ADD COLUMN stored INTEGER NOT NULL DEFAULT 0")
end
local function moveDrop(uid,id,to)
    local dest=to and 1 or 0
    local row=one("SELECT c,reward,stored FROM shaft_case_drops WHERE id="..num(id).." AND uid="..q(uid).." AND id NOT IN (SELECT drop_id FROM shaft_craft_spent)","Предмет недоступен")
    local spec=M.cases[tonumber(row.c)]
    local v=spec and spec.drops[tonumber(row.reward)]
    check(v and not v.points,"Предмет недоступен")
    check(tonumber(row.stored)~=dest,"Предмет уже там")
    check(count(uid,dest)<(to and 300 or 70),to and "В хранилище нет свободных слотов" or "В инвентаре нет свободных слотов")
    db("UPDATE shaft_case_drops SET stored="..dest.." WHERE id="..num(id).." AND uid="..q(uid))
    return v[1]
end
db("CREATE INDEX IF NOT EXISTS shaft_drop_owner ON shaft_case_drops(uid,c,reward,id)")
db("CREATE INDEX IF NOT EXISTS shaft_drop_history ON shaft_case_drops(uid,c,id)")
local function stock(uid,c)
    local where="uid="..q(uid).." AND c="..c
    db("INSERT OR IGNORE INTO shaft_case_stock(uid,c) VALUES("..q(uid)..","..c..")")
    return one("SELECT box,key FROM shaft_case_stock WHERE "..where),where
end
local function pickDrop(spec,roll)
    for j,v in ipairs(spec.drops) do
        roll=roll-v[2]
        if roll<=0 then return j end
    end
    error("Неверная таблица выпадений",0)
end
local function caseAction(uid,d)
    local c=num(d.c,1,#M.cases)
    if c==1 and (d.action=="buy" or d.action=="open") then check(admin(uid) or tt(uid).premium,d.action=="open" and "Для того, чтобы открыть данный кейс необходим PREMIUM" or "Предмет доступен только с премиумом") end
    local spec=M.cases[c]
    local b,where=stock(uid,c)
    local k=d.kind
    if d.action=="craft" then
        check(c==2 and tonumber(b.key)<500,"Нельзя создать ключ")
        -- Local recipe, original server recipe data was not included in the backend.
        for reward,amount in ipairs({5,1}) do
            -- Identical materials from the themed cases also count toward a knife key.
            local material="((c=2 AND reward="..reward..") OR (c IN (3,4) AND reward="..(reward+6).."))"
            local rows=db("SELECT id FROM shaft_case_drops WHERE uid="..q(uid).." AND "..material.." AND stored=0 AND id NOT IN (SELECT drop_id FROM shaft_craft_spent) ORDER BY id LIMIT "..amount)
            check(#rows==amount,"Нужно 5 единиц мусора и 1 кусок металла")
            for _,row in ipairs(rows) do
                db("INSERT INTO shaft_craft_spent VALUES("..num(row.id)..","..os.time()..")")
            end
        end
        db("UPDATE shaft_case_stock SET key=key+1 WHERE "..where)
        record(uid,"Крафт · Ключ для кейса «Ножи»")
        return "Создан ключ для кейса «Ножи»"
    end
    if d.action=="open" then
        local n=math.min(tonumber(b.box),tonumber(b.key))
        if c==1 then
            check(d.all~=true,"Кейс для PREMIUM невозможно открыть быстрым способом")
            local now=os.date("*t")
            now.hour,now.min,now.sec,now.isdst=0,0,0,nil
            local total=sql.QueryValue("SELECT COUNT(*) FROM shaft_case_drops WHERE uid="..q(uid).." AND c=1 AND stamp>="..os.time(now))
            check(tonumber(total)<5,"PREMIUM кейс можно открыть только 5 раз в сутки")
        end
        check(n>0,"Нужны кейс и ключ")
        n=d.all==true and math.min(50,n) or 1
        db("UPDATE shaft_case_stock SET box=box-"..n..",key=key-"..n.." WHERE "..where)
        local spin={caseId=c,items={},all=d.all==true}
        if not spin.all then
            for i=1,110 do spin.items[i]=pickDrop(spec,math.random(spec.total)) end
            spin.selected=spin.items[math.random(101)]
        end
        local free=math.max(0,70-count(uid,0))
        local reserve=math.max(0,300-count(uid,1))
        for i=1,n do
            local j=spin.selected or pickDrop(spec,math.random(spec.total))
            local v=spec.drops[j]
            if spin.all then spin.items[i]=j end
            local dest=0
            if v.points then wallet(uid,v.points)
            elseif free>0 then free=free-1
            else
                check(reserve>0,"Нет места в инвентаре и хранилище")
                reserve=reserve-1
                dest=1
            end
            db("INSERT INTO shaft_case_drops(uid,c,reward,stamp,stored) VALUES("..q(uid)..","..c..","..j..","..os.time()..","..dest..")")
        end
        record(uid,spec.name.." · открыто "..n)
        return spin.all and "Открыто кейсов — "..n or "Получено — "..spec.drops[spin.selected][1],spin
    end
    check(k=="key" or k=="box","Неизвестный предмет")
    local delta=-1
    if d.action=="buy" then
        delta=d.five==true and 5 or 1
        check(tonumber(b[k])+delta<=500,"Лимит 500")
        wallet(uid,-150*delta)
    else
        check(tonumber(b[k])>0,"Нет предмета")
        if d.action=="sell" then wallet(uid,1)
        elseif d.action=="give" then
            check(isstring(d.who) and uid~=d.who and online(d.who),"Выберите другого игрока")
            local target,w=stock(d.who,c)
            check(tonumber(target[k])<500,"Лимит получателя")
            db("UPDATE shaft_case_stock SET "..k.."="..k.."+1 WHERE "..w)
            record(d.who,"Подарок · "..M.names[k].." · "..spec.name)
        else error("Неизвестное действие",0) end
    end
    db("UPDATE shaft_case_stock SET "..k.."="..k.."+"..delta.." WHERE "..where)
    record(uid,spec.name.." · "..M.names[k].." "..delta)
end
local function caseState(uid)
    local rows={}
    for i in ipairs(M.cases) do
        local filter=" WHERE uid="..q(uid).." AND c="..i
        rows[i]={box=0,key=0,collection={},history=db("SELECT reward,stamp FROM shaft_case_drops"..filter.." ORDER BY id DESC LIMIT 100")}
    end
    for _,v in ipairs(db("SELECT c,box,key FROM shaft_case_stock WHERE uid="..q(uid))) do
        local r=rows[tonumber(v.c)]
        if r then r.box,r.key=v.box,v.key end
    end
    for _,v in ipairs(db("SELECT c,reward,MIN(id) AS drop_id,COUNT(*) AS qty FROM shaft_case_drops WHERE uid="..q(uid)..inventoryFilter.." AND stored=0 AND id NOT IN (SELECT drop_id FROM shaft_craft_spent) GROUP BY c,reward")) do
        local r=rows[tonumber(v.c)]
        if r then v.c=nil table.insert(r.collection,v) end
    end
    return rows
end
local function state(uid)
    local s={tt=tt(uid),cases=caseState(uid),uid=uid,points=wallet(uid,0),bag=bag(uid),free=math.max(0,70-count(uid,0)),storage=db("SELECT id,kind,worn FROM shaft_goods WHERE listed=0 AND stored=1 AND owner="..q(uid).." ORDER BY id DESC"),items=db("SELECT id,kind,worn FROM shaft_goods WHERE stored=0 AND listed=0 AND owner="..q(uid).." ORDER BY id DESC LIMIT 250"),
        lots=lots(),events=events(uid),players={},now=os.time(),admin=admin(uid) and IsValid(online(uid)) and online(uid):IsSuperAdmin()}
    for _,v in ipairs(db("SELECT id AS drop_id,c,reward FROM shaft_case_drops WHERE uid="..q(uid).." AND stored=1 ORDER BY id DESC")) do
        s.storage[#s.storage+1]=v
    end
    if s.admin then
        s.audit=events("@admin")
        s.bans=db("SELECT l.uid,p.nick,l.ban FROM shaft_limits l JOIN shaft_profiles_v1 p ON p.uid=l.uid WHERE ban>"..os.time())
    end
    for _,p in ipairs(player.GetHumans()) do
        if p.ShaftProfile then table.insert(s.players,{id=p:SteamID64(),name=p:Nick(),hp=p:Health(),ping=p:Ping()}) end
    end
    local t=trades[uid]
    if t then
        local peer=other(t,uid)
        local function offer(u)
            local data=table.Copy(t[u])
            data.goods={}
            for _,id in ipairs(data.items) do
                local row=db("SELECT kind FROM shaft_goods WHERE id="..id)[1]
                table.insert(data.goods,{id=id,kind=row and row.kind or 1})
            end
            return data
        end
        s.trade={id=t.id,rev=t.rev,active=t.active,incoming=uid==t.b,peer=IsValid(online(peer)) and online(peer):Nick() or "—",
            mine=offer(uid),theirs=offer(peer),chat=t.chat}
    end
    return s
end
local function push(p,msg,prize,spin,failed,duration)
    if not IsValid(p) or not p.ShaftProfile then return end
    local s=state(p:SteamID64())
    s.msg=msg s.failed=failed s.duration=duration s.prize=prize s.spin=spin
    local blob=util.Compress(util.TableToJSON(s))
    if not blob or #blob>60000 then
        local t=trades[p:SteamID64()]
        if t then
            traceTrade(t,"oversize state")
            stop(t)
            local peer=online(other(t,p:SteamID64()))
            if IsValid(peer) then push(peer,"Обмен отменён") end
        end
        ShaftNotify(p,"Не удалось загрузить инвентарь. Превышен размер пакета.",1,5)
        return
    end
    net.Start("ShaftMarketState") net.WriteUInt(#blob,16) net.WriteData(blob,#blob) net.Send(p)
end
hook.Add("PlayerDisconnected","ShaftTradeLeave",function(p)
    local uid=p:SteamID64()
    local t=trades[uid]
    if not t then return end
    local peer=other(t,uid)
    local reason=p:Nick().." отменил обмен"
    stop(t)
    timer.Simple(0,function()
        local partner=online(peer)
        if IsValid(partner) then push(partner,reason) end
    end)
end)
hook.Add("ShaftManageBalance","ShaftWalletAdmin",function(actor,target,currency,action,amount)
    if not IsValid(actor) or not actor:IsPlayer() or actor:IsBot() or not actor:IsSuperAdmin() then return end
    if not IsValid(target) or not target:IsPlayer() or target:IsBot() then
        actor:DeathrunChatPrint("Выберите игрока на сервере.") return
    end
    if not actor:IsFullyAuthenticated() or not actor.ShaftProfile or not target:IsFullyAuthenticated() or not target.ShaftProfile then
        actor:DeathrunChatPrint("Дождитесь загрузки профилей.") return
    end
    local uid=target:SteamID64()
    local label=currency=="points" and "Поинты" or "Плюшки"
    local ok,result=pcall(atomic,function()
        local points=wallet(uid,0)
        local extra=tonumber(tt(uid).balance)
        if action=="show" then return "Поинты — "..points..", плюшки — "..extra end
        check(currency=="points" or currency=="plushki","Неизвестная валюта")
        check(action=="give" or action=="add" or action=="take" or action=="set","Неизвестная операция")
        local n=num(amount,action=="set" and 0 or 1,2000000000)
        local before=currency=="points" and points or extra
        local after=action=="set" and n or before+(action=="take" and -n or n)
        check(after>=0,"Недостаточно средств. Баланс — "..before)
        check(after<=2000000000,"Максимальный баланс — 2 000 000 000")
        local note=label.." "..before.." → "..after
        if after~=before then
            if currency=="points" then wallet(uid,after-before)
            else db("UPDATE shaft_tt SET balance="..after.." WHERE uid="..q(uid)) end
            local audit=actor:SteamID64().." · "..action.." · "..note
            record(uid,"ULX · "..audit)
            record("@admin",audit.." · игрок "..uid)
        end
        return note
    end)
    if not ok then actor:DeathrunChatPrint(tostring(result)) return end
    actor:DeathrunChatPrint(target:Nick().." · "..result)
    if action=="show" then return end
    if actor~=target and not (currency=="plushki" and (action=="give" or action=="add")) then target:DeathrunChatPrint(actor:Nick().." · "..result) end
    target:SetNWInt("shaft_points",wallet(uid,0))
    push(target,currency=="plushki" and (action=="give" or action=="add") and "Баланс пополнен" or nil)
end)
hook.Add("ShaftTrackBalance","ShaftTTRefresh",function(p) push(p) end)
-- Lua refresh may reload the market before the shared style module.
if not ShaftRefreshStyle then
    hook.Remove("PlayerInitialSpawn","ShaftStyle")
    hook.Remove("PlayerInitialSpawn","ShaftStatusLine")
    include("shaft_local/badges.lua")
    include("shaft_local/classic.lua")
end
local equipment={radio="weapon_shaft_boombox",camera="gmod_camera"}
local function wearTT(uid,d)
    check(equipment[d.item] and type(d.on)=="boolean","Некорректный предмет")
    local info=tt(uid)
    if d.item=="camera" then check(info.premium,"Предмет доступен только с премиумом")
    else check(info.access,"Предмет не твой") end
    db("INSERT OR IGNORE INTO shaft_tt_wear(uid) VALUES("..q(uid)..")")
    db("UPDATE shaft_tt_wear SET "..d.item.."="..(d.on and 1 or 0).." WHERE uid="..q(uid))
end
local function applyTT(p)
    if not IsValid(p) or p:IsBot() or not p:IsFullyAuthenticated() then return end
    local info=tt(p:SteamID64())
    p.ShaftPremiumUntil=info.premium and tonumber(info.expires) or nil
    ShaftRefreshStyle(p,info.premium)
    p.ShaftTTProfile=p.ShaftProfile
    for key,class in pairs(equipment) do
        if info[key.."Worn"] and p:Alive() and (p:Team()==TEAM_RUNNER or p:Team()==TEAM_DEATH) then
            if not p:HasWeapon(class) then p:Give(class) end
        elseif p:HasWeapon(class) then p:StripWeapon(class) end
    end
end
hook.Add("PlayerDroppedWeapon","ShaftTTNoDrop",function(_,w)
    if not IsValid(w) then return end
    local class=w:GetClass()
    if class==equipment.radio or class==equipment.camera then w:Remove() end
end)
hook.Add("PlayerCanPickupWeapon","ShaftTTAccess",function(p,w)
    for key,class in pairs(equipment) do
        if w:GetClass()==class and (p:IsBot() or not p:IsFullyAuthenticated() or not tt(p:SteamID64())[key.."Worn"]) then return false end
    end
end)
local function restoreTT(p)
    timer.Simple(.5,function() applyTT(p) end)
end
hook.Add("PlayerSpawn","ShaftTTSpawn",restoreTT)
hook.Add("PlayerAuthed","ShaftTTAuth",restoreTT)
for _,p in ipairs(player.GetHumans()) do restoreTT(p) end
hook.Add("DeathrunBeginActive","ShaftTTActive",function()
    for _,p in ipairs(player.GetHumans()) do restoreTT(p) end
end)
-- PlayerAuthed and spawn can both precede Steam validation on reconnect.
-- Only mark an authenticated, loaded profile as restored, including non-premium users.
local function refreshTT()
    for _,p in ipairs(player.GetHumans()) do
        if p.ShaftProfile and p:IsFullyAuthenticated() and
            (p.ShaftTTProfile~=p.ShaftProfile or (p.ShaftPremiumUntil and p.ShaftPremiumUntil<=os.time())) then
            applyTT(p)
            syncPlayer(p)
            push(p)
        end
    end
end
timer.Create("ShaftTTExpiry",1,0,refreshTT)
local function broadcast(sender,msg,prize,spin,peer,peerMsg,duration)
    for _,v in ipairs(player.GetHumans()) do
        syncPlayer(v)
        push(v,v==sender and msg or (v==peer and peerMsg or nil),v==sender and prize or nil,v==sender and spin or nil,false,duration)
    end
end
util.AddNetworkString("ShaftMarketRequest")
util.AddNetworkString("ShaftMarketState")
local function processRequest(p,d)
    local u=p:SteamID64()
    if d.op=="state" then push(p) return end
    local prize,message,spin,peer,peerMsg
    local ok,err=pcall(atomic,function()
        if d.op=="tt" then message=ttBuy(u,d.product)
        elseif d.op=="ttwear" then wearTT(u,d)
        elseif d.op=="transfer" then transfer(u,d.who,d.points)
        elseif d.op=="archive" then message,spin=caseAction(u,d)
        elseif d.op=="buy" then buy(u,d.kind)
        elseif d.op=="open" then local id,k=open(u) prize={id=id,kind=k}
        elseif d.op=="store" then
            local deposit=d.deposit==true
            local title
            if d.drop then title=moveDrop(u,d.drop,deposit)
            else title=move(u,d.item,deposit) end
            message=title..(deposit and " перенесен в хранилище" or " перенесен в серверный инвентарь")
        elseif d.op=="wear" then
            local id=num(d.item,0)
            if id>0 then good(u,id) end
            db("UPDATE shaft_goods SET worn=CASE WHEN id="..id.." THEN 1 ELSE 0 END WHERE owner="..q(u))
        elseif d.op=="list" then list(u,num(d.item),num(d.price),num(d.duration))
        elseif d.op=="bid" then bid(u,num(d.id),num(d.price))
        elseif d.op=="withdraw" then close(num(d.id),u)
        elseif d.op=="admin" then
            check(p:IsSuperAdmin() and not p:IsBot(),"Нет прав")
            moderate(u,d)
        else message,peer,peerMsg=editTrade(u,d) end
    end)
    if not ok then
        local current=trades[u]
        if current and current.id==d.id and current.active and d.op=="ready" and current[other(current,u)].ready and not current[u].ready and current.rev==d.rev then
            traceTrade(current,"commit failed")
            stop(current)
            local partner=online(other(current,u))
            if IsValid(partner) then push(partner,"Обмен отменён") end
        end
        local reason=tostring(err)
        if reason:find("%.lua:%d+:") or reason=="Ошибка базы" or reason=="Ошибка записи" or reason=="Неверная таблица выпадений" then
            ErrorNoHalt("[Shaft] "..reason.."\n")
            reason="Произошла ошибка"
        end
        push(p,reason,nil,nil,true,d.op=="tt" and 4 or 3)
        return
    end
    if d.op=="ttwear" or d.op=="tt" then applyTT(p) end
    if d.op=="list" or d.op=="bid" or d.op=="withdraw" then
        broadcast(p,message,prize,spin)
        return
    end
    if d.op=="transfer" or d.op=="admin" or (d.op=="archive" and d.action=="give") then
        peer=online(tostring(d.who or ""))
    elseif not peer and trades[u] then
        peer=online(other(trades[u],u))
    end
    syncPlayer(p)
    push(p,message,prize,spin,false,d.op=="tt" and 5 or 3)
    if IsValid(peer) and peer~=p then syncPlayer(peer) push(peer,peerMsg) end
end
-- Serialize short bursts without dropping a click after the initial state request.
local function drain(p)
    if not IsValid(p) then return end
    local queue=p.ShaftMarketQueue
    if not p.ShaftProfile or not p:IsFullyAuthenticated() or #queue==0 then
        p.ShaftMarketQueue=nil
        return
    end
    local d=table.remove(queue,1)
    timer.Simple(0.12,function() drain(p) end)
    processRequest(p,d)
end
net.Receive("ShaftMarketRequest",function(bits,p)
    if bits>16000 or not IsValid(p) or p:IsBot() then return end
    local queue=p.ShaftMarketQueue
    if not p.ShaftProfile or not p:IsFullyAuthenticated() or (queue and #queue>=8) then
        if (p.ShaftShopWarn or 0)<=CurTime() then
            p.ShaftShopWarn=CurTime()+2
            ShaftNotify(p,queue and "Слишком много запросов" or "Профиль ещё загружается",1,2)
        end
        return
    end
    local d=util.JSONToTable(net.ReadString() or "")
    if not istable(d) or not isstring(d.op) then return end
    if queue then
        if d.op=="state" and #queue>0 and queue[#queue].op=="state" then return end
        queue[#queue+1]=d
    else
        p.ShaftMarketQueue={d}
        drain(p)
    end
end)
util.AddNetworkString("ShaftNewYearGift")
local function scheduleGift(p)
    if not IsValid(p) or p:IsBot() or not p.ShaftProfile or not p:IsFullyAuthenticated() then return end
    local uid=p:SteamID64()
    local name="ShaftNewYear_"..uid
    local now=os.time()
    local month=os.date("*t",now).month
    local mode=season:GetInt()
    timer.Remove(name)
    if mode==0 then return end
    local delay
    if mode==1 and month~=12 and month~=1 then
        delay=os.time({year=os.date("*t",now).year,month=12,day=1,hour=0})-now
    else
        local last=tonumber(sql.QueryValue("SELECT stamp FROM shaft_gifts WHERE uid="..q(uid))) or 0
        delay=last+3600-now
        if delay<=0 then
            local ok,item=pcall(atomic,function() return gift(uid,now) end)
            delay=ok and item and 3600 or 60
            if ok and item then
                net.Start("ShaftNewYearGift")
                net.WriteString(p:Nick())
                net.WriteString(item)
                net.WriteBool(p:GetPData("woman","false")=="true")
                net.Broadcast()
                push(p)
            elseif not ok then ErrorNoHalt("[ShaftGift] "..tostring(item)) end
        end
    end
    timer.Create(name,math.max(1,delay),1,function()
        timer.Simple(0,function()
            if IsValid(p) and p:SteamID64()==uid then scheduleGift(p) end
        end)
    end)
end
timer.Remove("ShaftNewYear")
hook.Add("ShaftProfileReady","ShaftHourlyGift",scheduleGift)
hook.Add("PlayerDisconnected","ShaftGiftLeave",function(p)
    timer.Remove("ShaftNewYear_"..p:SteamID64())
end)
local function reschedule()
    for _,p in ipairs(player.GetHumans()) do scheduleGift(p) end
end
cvars.AddChangeCallback("shaft_newyear",function() timer.Simple(0,reschedule) end,"ShaftGiftMode")
timer.Simple(0,reschedule)
local lastFeed=file.Read("shaft_lots.json","DATA")
local function tick()
    local changed=false
    for _,t in pairs(trades) do
        if t.expires<=os.time() then
            stop(t)
            for _,uid in ipairs({t.a,t.b}) do
                local p=online(uid)
                if IsValid(p) then push(p) end
            end
        end
    end
    for _,l in ipairs(db("SELECT id FROM shaft_lots WHERE expires<="..os.time())) do
        atomic(function() close(l.id) end)
        changed=true
    end
    if changed then broadcast() end
    local feed={}
    for _,l in ipairs(lots()) do table.insert(feed,{id=l.id,name=M.items[tonumber(l.kind)][1],seller=l.nick,price=l.price,expires=l.expires,bids=l.buyer~=""}) end
    local data=util.TableToJSON(feed)
    if lastFeed~=data then file.Write("shaft_lots.json",data) lastFeed=data end
end
timer.Create("ShaftMarketTick",2,0,tick)

-- Local portal reads a projection, never the trade state or admin logs.
local lastProfile=file.Read("shaft_local_profile.json","DATA")
local function portalProfile()
    local uid=string.Trim(file.Read("shaft_owner.txt","DATA") or "")
    if #uid~=17 or not uid:match("^76561%d+$") then return end
    local profile=db("SELECT nick,points,minutes,wins FROM shaft_profiles_v1 WHERE uid="..q(uid))[1]
    if not profile then return end
    local premium=db("SELECT balance,expires FROM shaft_tt WHERE uid="..q(uid))[1] or {}
    profile.balance=tonumber(premium.balance) or 0
    profile.expires=tonumber(premium.expires) or 0
    profile.slots=tonumber(sql.QueryValue("SELECT slots FROM shaft_track_slots WHERE uid="..q(uid))) or 0
    profile.items={}
    for _,v in ipairs(db("SELECT kind,stored,listed,COUNT(*) AS qty FROM shaft_goods WHERE owner="..q(uid).." GROUP BY kind,stored,listed ORDER BY stored,listed,kind")) do
        local spec=M.items[tonumber(v.kind)]
        if spec then
            table.insert(profile.items,{name=spec[1],qty=tonumber(v.qty),
                location=tonumber(v.listed)==1 and "Аукцион" or tonumber(v.stored)==1 and "Хранилище" or "Инвентарь"})
        end
    end
    for _,v in ipairs(db("SELECT c,reward,stored,COUNT(*) AS qty FROM shaft_case_drops WHERE uid="..q(uid).." AND id NOT IN (SELECT drop_id FROM shaft_craft_spent) GROUP BY c,reward ORDER BY c,reward")) do
        local spec=M.cases[tonumber(v.c)]
        local prize=spec and spec.drops[tonumber(v.reward)]
        if prize and not prize.points then table.insert(profile.items,{name=prize[1],qty=tonumber(v.qty),location=tonumber(v.stored)==1 and "Хранилище" or spec.name}) end
    end
    local data=util.TableToJSON(profile)
    if lastProfile~=data then file.Write("shaft_local_profile.json",data) lastProfile=data end
end
timer.Create("ShaftLocalPortal",5,0,portalProfile)
