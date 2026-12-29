ShaftMarket={}
local M=ShaftMarket
M.items={
 {"Медвежонок","bear_hat",24},{"Кошачьи ушки","cat_ears",20},{"Кот","cat_hat",16},
 {"Федора","fedora",14},{"Лягушка","frog_hat",10},{"Сердца","heartband",8},
 {"Тыква","pumpkin",5},{"Неон","deadmau5",3}
}
function M.model(k) return "models/captainbigbutt/skeyler/hats/"..M.items[k][2]..".mdl" end
M.cost={box=8,key=4}
M.names={box="Кейс",key="Ключ"}
M.tt={{title="Премиум | 5 дней",price=24,days=5},{title="Премиум | 30 Дней",price=149,days=30},{title="Бумбокс",price=29},{title="Музыкальный слот",price=20,trackSlot=true}}
M.admin={respawn="Возродить",freeze="Заморозить",unfreeze="Разморозить",heal="Восстановить здоровье",bring="К себе",goto_player="К игроку",mute="Мут чата",unmute="Снять мут",gag="Отключить голос",ungag="Вернуть голос",kick="Кик",ban="Бан на 30 мин",unban="Снять бан",announce="Объявление",map="Сменить карту"}
M.cases={
    {name="Разные эффекты",drops={}},
    {name="Ножи",drops={
        {"Мусор",25000},{"Кусок металла",8000},{"1000 поинтов",800,points=1000},
        {"FALCHION | FADE",500,skin="Fade",blade=9},{"PICKAXE | WOOD",500,skin="Wood",blade=18,path="models/wep/w_pickaxe.mdl"},
        {"BUTTERFLY | LOWPOLY",200,skin="Lowpoly",blade=2},{"KARAMBIT | LOWPOLY",100,skin="Lowpoly",blade=3},
        {"2500 поинтов",100,points=2500},{"Custom | Xenoblade Pyra Sword",100,path="models/pacagma/xenoblade_chronicles_2/pyra/sword.mdl"},
        {"Dark Master Sword",100,path="models/darkmastersword/darkmastersword3.mdl"},
        {"KARAMBIT | LOWPOLYWHITE",100,skin="Lowpolywhite",blade=3},{"FLIP | SHAFTIM",2,skin="SHAFTIM",blade=4}
    }},
    {name="Alice",drops={}},
    {name="2A | B",drops={}}
}
for i,v in ipairs(include("shaft_local/gear_data.lua").fx) do
    if i>15 then break end -- Preserve the existing case pool and saved reward indices.
    table.insert(M.cases[1].drops,{v[1],1,fx=i})
end
-- Stored results reference (case, drop index). Keep the original models first.
local modelByPath={}
for i,path in ipairs(include("shaft_local/catalog.lua")) do modelByPath[path]=i end
local function character(name,weight,path)
    return {name,weight,model=assert(modelByPath[path],path),path=path}
end
local alice=M.cases[3].drops
alice[1]=character("ALICE | CHECKMATE",100,"models/alice/alice_chess_pm/alice.mdl")
alice[2]=character("ALICE | CLASSIC",300,"models/alice/alice_pm/alice.mdl")
alice[3]=character("ALICE | CHESHIRE",200,"models/alice/cheshir_alice_pm/alice_cheshir.mdl")
alice[4]={"Hobby Horse A",500,path="models/hobbyhorsea.mdl"}
alice[5]={"Hobby Horse DLC",500,path="models/hobbyhorsedlc.mdl"}
alice[6]={"Hobby Horse Hysteria",2,path="models/hobbyhorsehys.mdl"}

local nier=M.cases[4].drops
nier[1]=character("2B | CLASSIC",300,"models/kuma96/2b/2b_pm.mdl")
nier[2]=character("2B | PEARCE",2,"models/player/2b_pearce.mdl")
nier[3]=character("A2 | LONG HAIR",200,"models/kuma96/a2/a2lh_pm.mdl")
nier[4]=character("A2 | SHORT HAIR",100,"models/kuma96/a2/a2sh_pm.mdl")
nier[5]={"Beastlord",500,path="models/kuma96/2b/beastlord/beastlord.mdl"}
nier[6]={"Virtuous Contract",500,path="models/kuma96/2b/virtuouscontract/virtuouscontract.mdl"}

-- Same total weight for materials, points and equipment as the knife case.
for _,drops in ipairs({alice,nier}) do
    drops[7]={"Мусор",25000}
    drops[8]={"Кусок металла",8000}
    drops[9]={"1300 поинтов",500,points=1300}
    drops[10]={"1500 поинтов",250,points=1500}
    drops[11]={"5000 поинтов",140,points=5000}
    drops[12]={"15000 поинтов",10,points=15000}
end
for _,c in ipairs(M.cases) do
    c.total=0
    for _,v in ipairs(c.drops) do c.total=c.total+v[2] end
end
if SERVER then AddCSLuaFile() AddCSLuaFile("shaft_local/market_ui.lua") include("shaft_local/market_sv.lua")
else include("shaft_local/market_ui.lua") end
