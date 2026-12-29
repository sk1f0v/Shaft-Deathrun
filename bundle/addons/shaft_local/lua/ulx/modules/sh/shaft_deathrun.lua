-- Deathrun equivalents of the historical commands in Murder/shared.lua.
if engine.ActiveGamemode()~="deathrun" then return end
local category="Deathrun"
local function move(caller,target,spec,afk)
    if not IsValid(target) then return end
    if target:IsBot() then
        concommand.Run(target,"deathrun_set_spectate",{spec and "1" or "0"})
    else
        target:ConCommand("deathrun_spectate_only "..(spec and "1" or "0"))
    end
    if afk then target:DeathrunChatPrint("Вы переведены в наблюдатели за бездействие. Вернуться можно через TAB.") end
    ulx.fancyLogAdmin(caller,"#A перевёл #T #s",target,spec and (afk and "в наблюдатели за AFK" or "в наблюдатели") or "в игру")
end
function ulx.movegroup(caller,target,group)
    move(caller,target,group=="Наблюдатель")
end
local group=ulx.command(category,"ulx movegroup",ulx.movegroup)
group:addParam{type=ULib.cmds.PlayerArg}
group:addParam{type=ULib.cmds.StringArg,hint="Команда",completes={"Игрок","Наблюдатель"},ULib.cmds.restrictToCompletes}
group:defaultAccess(ULib.ACCESS_SUPERADMIN)
group:help("Перевести в наблюдатели или вернуть в игру по правилам Deathrun.")
function ulx.moveafk(caller,target) move(caller,target,true,true) end
local afk=ulx.command(category,"ulx afk",ulx.moveafk,"!afk")
afk:addParam{type=ULib.cmds.PlayerArg}
afk:defaultAccess(ULib.ACCESS_SUPERADMIN)
afk:help("Перевести неактивного игрока в наблюдатели.")
local history="shaft_round_history.json"
local channel="ShaftRoundsULX"
if SERVER then
    util.AddNetworkString(channel)
    local roster
    hook.Add("DeathrunBeginActive","ShaftULXRoster",function()
        roster={}
        for _,p in ipairs(player.GetAll()) do
            if p:Team()==TEAM_DEATH or p:Team()==TEAM_RUNNER then
                roster[#roster+1]={p:Nick(),p:Team()==TEAM_DEATH and "Убийца" or "Раннер"}
            end
        end
    end)
    hook.Add("DeathrunRoundWin","ShaftULXHistory",function(team)
        if not roster then return end
        local rows=util.JSONToTable(file.Read(history,"DATA") or "[]") or {}
        table.insert(rows,1,{time=os.date("%d.%m %H:%M"),map=game.GetMap(),players=roster,
            winner=team==WIN_RUNNER and "Раннеры" or team==WIN_DEATH and "Убийцы" or "Ничья"})
        roster=nil
        while #rows>10 do table.remove(rows) end
        file.Write(history,util.TableToJSON(rows))
    end)
else
    net.Receive(channel,function()
        local data=util.JSONToTable(net.ReadString()) or {}
        local f=vgui.Create("DFrame")
        f:SetSize(math.min(760,ScrW()-20),math.min(530,ScrH()-20))
        f:SetTitle("Deathrun · Последние раунды") f:Center() f:MakePopup()
        local rows=vgui.Create("DListView",f) rows:Dock(FILL)
        for _,s in ipairs({"Время","Карта","Победили","Игрок","Команда"}) do rows:AddColumn(s) end
        if #data==0 then rows:AddLine("—","Нет завершённых раундов") end
        for _,r in ipairs(data) do
            for _,p in ipairs(r.players) do rows:AddLine(r.time,r.map,r.winner,p[1],p[2]) end
        end
    end)
end
function ulx.openSpisok(caller)
    local data=file.Read(history,"DATA") or "[]"
    if not IsValid(caller) then print(data) return end
    net.Start(channel) net.WriteString(data) net.Send(caller)
end
local rounds=ulx.command(category,"ulx lastrounds",ulx.openSpisok)
rounds:defaultAccess(ULib.ACCESS_SUPERADMIN)
rounds:help("Показать команды и победителей последних десяти раундов.")

-- Shaft TTS Admin (moomb/lua/admin/commands/fans), using local ULX permissions.
local adminChannel="ShaftTTSAdmin"
if SERVER then
    util.AddNetworkString(adminChannel)
else
    local accent=Color(94,130,158)
    net.Receive(adminChannel,function()
        if net.ReadBool() then RunConsoleCommand("r_cleardecals") end
        local parts={color_white,"[",accent,"TTS:ADM",color_white,"] "}
        for i=1,net.ReadUInt(8) do
            parts[#parts+1]=i%2==1 and accent or color_white
            parts[#parts+1]=net.ReadString()
        end
        chat.AddText(unpack(parts))
    end)
end
local function sendAdmin(parts,clear)
    net.Start(adminChannel)
    net.WriteBool(clear or false)
    net.WriteUInt(#parts,8)
    for _,text in ipairs(parts) do net.WriteString(text) end
    net.Broadcast()
end
local function announceAction(caller,verb,targets,suffix,value,clear)
    local parts={IsValid(caller) and caller:Nick() or "Console",verb}
    for i,p in ipairs(targets or {}) do
        if i>1 then parts[#parts+1]=i==#targets and " и " or ", " end
        parts[#parts+1]=p:Nick()
    end
    if suffix then parts[#parts+1]=suffix end
    if value then parts[#parts+1]=tostring(value) end
    sendAdmin(parts,clear)
    ulx.logString(table.concat(parts))
end
local function shaftCommand(name,help,params,execute)
    local function run(caller,...)
        if not SERVER then return end
        if IsValid(caller) and (not caller:IsSuperAdmin() or not caller:IsFullyAuthenticated()) then return end
        local female=IsValid(caller) and caller:GetNWBool("shaft_woman",false)
        execute(caller,female,...)
    end
    ulx[name]=run
    local cmd=ulx.command(category,"ulx "..name,run,"!"..name,true)
    for _,param in ipairs(params) do cmd:addParam(param) end
    cmd:defaultAccess(ULib.ACCESS_SUPERADMIN)
    cmd:help(help)
end
shaftCommand("ammo","Пополнить боезапас всего оружия. 0 выдаёт максимальный запас.",{
    {type=ULib.cmds.PlayersArg},{type=ULib.cmds.NumArg,min=0,max=999999,hint="Количество",ULib.cmds.round}
},function(caller,female,targets,n)
    local count=n<1 and 999999 or n
    for _,p in ipairs(targets) do
        for _,w in ipairs(p:GetWeapons()) do
            local a,b=w:GetPrimaryAmmoType(),w:GetSecondaryAmmoType()
            if a>=0 then p:GiveAmmo(count,a) end
            if b>=0 then p:GiveAmmo(count,b) end
        end
    end
    announceAction(caller,female and " пополнила боезапас " or " пополнил боезапас ",targets," на ",n)
end)
shaftCommand("announce","Отправить объявление всем игрокам.",{
    {type=ULib.cmds.StringArg,hint="Текст",ULib.cmds.takeRestOfLine}
},function(caller,_,text)
    announceAction(caller," анонсит ",nil,nil,text)
end)
shaftCommand("cleardecals","Очистить декали у всех игроков.",{},function(caller,female)
    announceAction(caller,female and " убрала все декали" or " убрал все декали",nil,nil,nil,true)
end)
local function propsCommand(name,motion,verb)
    shaftCommand(name,verb.." все пропы.",{},function(caller,female)
        for _,ent in ipairs(ents.FindByClass("prop_physics")) do
            local phys=ent:GetPhysicsObject()
            if IsValid(phys) then phys:EnableMotion(motion) end
        end
        local action=motion and " разморозил" or " заморозил"
        announceAction(caller,action..(female and "а" or "").." все пропы")
    end)
end
propsCommand("freezeprops",false,"Заморозить")
propsCommand("unfreezeprops",true,"Разморозить")
shaftCommand("respawn","Возродить игрока или себя.",{
    {type=ULib.cmds.PlayerArg,ULib.cmds.optional}
},function(caller,female,target)
    target=target or caller
    if not IsValid(target) then return end
    target:Spawn()
    if caller==target then
        announceAction(caller,female and " возродилась" or " возродился")
    else
        announceAction(caller,female and " возродила " or " возродил ",{target})
    end
end)
shaftCommand("give","Выдать оружие живым игрокам по его классу.",{
    {type=ULib.cmds.PlayersArg},{type=ULib.cmds.StringArg,hint="Класс оружия"}
},function(caller,female,targets,class)
    class=class:lower()
    if not class:match("^weapon_[%w_]+$") and not weapons.GetStored(class) then
        ULib.tsayError(caller,"Укажите класс оружия.",true)
        return
    end
    local given={}
    for _,p in ipairs(targets) do
        if p:Alive() and IsValid(p:Give(class)) then given[#given+1]=p end
    end
    if #given==0 then ULib.tsayError(caller,"Не удалось выдать оружие.",true) return end
    announceAction(caller,female and " выдала " or " выдал ",given," ",class)
end)
local function restartTime(seconds)
    local n,forms=seconds,{"секунд","секунду","секунды"}
    if seconds>=86400 then n,forms=math.Round(seconds/86400),{"дней","день","дня"}
    elseif seconds>=3600 then n,forms=math.Round(seconds/3600),{"часов","час","часа"}
    elseif seconds>=60 then n,forms=math.Round(seconds/60),{"минут","минуту","минуты"} end
    local last=n%10
    local form=1
    if n%100<11 or n%100>14 then
        if last==1 then form=2 elseif last>=2 and last<=4 then form=3 end
    end
    return n.." "..forms[form]
end
shaftCommand("maprestart","Перезапустить текущую карту сразу или через указанное число секунд.",{
    {type=ULib.cmds.NumArg,min=0,max=86400,default=0,hint="Секунды",ULib.cmds.optional,ULib.cmds.round}
},function(caller,female,seconds)
    seconds=seconds or 0
    timer.Remove("MaprestartBb")
    local verb=female and " перезапустила карту" or " перезапустил карту"
    if seconds>0 then
        local parts={IsValid(caller) and caller:Nick() or "Console",verb.." (",tostring(seconds),")"}
        sendAdmin(parts)
        ulx.logString(table.concat(parts))
    else
        announceAction(caller,verb)
    end
    local function restart() RunConsoleCommand("changelevel",game.GetMap()) end
    if seconds==0 then restart() return end
    timer.Create("MaprestartBb",1,seconds,function()
        seconds=seconds-1
        sendAdmin({"","Перезапуск карты через ",restartTime(seconds),"."})
        if seconds==0 then restart() end
    end)
end)

-- ULX registers these on both realms for the XGUI command list.
local function balanceCommand(name,action,currency,help)
    local function run(caller,a,b)
        if not SERVER or not IsValid(caller) or not caller:IsPlayer() or not caller:IsSuperAdmin() then return end
        local target,amount=a,b
        if action=="give" then target,amount=b or caller,a end
        if action=="show" then target=a or caller end
        hook.Run("ShaftManageBalance",caller,target,currency,action,amount)
    end
    ulx[name]=run
    local cmd=ulx.command(category,"ulx "..name,run,"!"..name,true)
    local value={type=ULib.cmds.NumArg,min=action=="set" and 0 or 1,max=2000000000,hint="Сумма"}
    if action=="give" then cmd:addParam(value) end
    if action=="give" or action=="show" then
        cmd:addParam({type=ULib.cmds.PlayerArg,ULib.cmds.optional})
    else
        cmd:addParam({type=ULib.cmds.PlayerArg})
        cmd:addParam(value)
    end
    cmd:defaultAccess(ULib.ACCESS_SUPERADMIN)
    cmd:help(help)
end
balanceCommand("balance","show",nil,"Показать оба баланса игрока или свои.")
for currency,label in pairs({points="поинты PointShop",plushki="плюшки TT-Shop"}) do
    balanceCommand("give"..currency,"give",currency,"Начислить "..label.." себе или указанному после суммы игроку.")
    balanceCommand("add"..currency,"add",currency,"Начислить игроку "..label..".")
    balanceCommand("take"..currency,"take",currency,"Списать у игрока "..label..".")
    balanceCommand("set"..currency,"set",currency,"Установить точную сумму ("..label.."). Ноль обнуляет баланс.")
end

local function finishCommand(name,help,params)
    local function run(caller,...)
        if SERVER and IsValid(caller) and caller:IsSuperAdmin() then hook.Run("ShaftFinishAdmin",caller,name,...) end
    end
    ulx[name]=run
    local cmd=ulx.command(category,"ulx "..name,run,"!"..name)
    for _,param in ipairs(params or {}) do cmd:addParam(param) end
    cmd:defaultAccess(ULib.ACCESS_SUPERADMIN)
    cmd:help(help)
end
local function dimension(label,default,max)
    return {type=ULib.cmds.NumArg,min=16,max=max,default=default,hint=label,ULib.cmds.optional,ULib.cmds.round}
end
finishCommand("finish","Поставить или заменить финиш под ногами. Ширина поперёк направления взгляда.",{
    dimension("Ширина",192,2048),dimension("Глубина",64,2048),dimension("Высота",112,1024)})
finishCommand("finish1","Отметить первый нижний угол финиша под ногами.")
finishCommand("finishboard","Поставить нижний край ТОП-9 над текущим местом, не меняя финиш.",{
    {type=ULib.cmds.NumArg,min=0,max=256,default=36,hint="Высота",ULib.cmds.optional,ULib.cmds.round}})
finishCommand("finishboardreset","Вернуть ТОП-9 к центру ручного финиша.")
finishCommand("finish2","Задать противоположный угол и сохранить финиш.",{dimension("Высота",112,1024)})
finishCommand("finishremove","Убрать финиш на этой карте до восстановления. Рекорды сохранятся.")
finishCommand("finishreset","Вернуть штатный финиш текущей карты.")
finishCommand("finishrecords","Показать ТОП-9 с номерами записей.")
finishCommand("delrecord","Удалить только одну попытку на текущей карте по месту или ID.",{{type=ULib.cmds.StringArg,hint="Место 1–9 или id123"}})
finishCommand("clearrecords","Удалить все времена текущей карты. Подтвердите словом confirm.",{{type=ULib.cmds.StringArg,hint="confirm",ULib.cmds.optional,default=""}})

-- Solo rounds
function ulx.shaft_test(caller,mode)
    if SERVER and ROUND and ROUND.SetShaftSolo then ROUND:SetShaftSolo(caller,mode) end
end
local solo=ulx.command(category,"ulx shaft_test",ulx.shaft_test,"!shaft_test",true)
solo:addParam({type=ULib.cmds.StringArg,default="toggle",hint="0 или 1",ULib.cmds.optional})
solo:defaultAccess(ULib.ACCESS_SUPERADMIN)
solo:help("Переключить обычные раунды для одного суперадмина до появления второго участника.")
