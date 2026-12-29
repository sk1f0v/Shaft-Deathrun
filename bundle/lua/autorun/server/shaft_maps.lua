local ids={
  deathrun_undertale_v1="2554554875",
  deathrun_texture_extreme_v3="2554554669",
  deathrun_synchronicity_x11="2554554547",
  deathrun_stone_extended_v1="2554554379",
  deathrun_steam_works_2="2554554290",
  deathrun_spongebob_finalfix3="2554554121",
  deathrun_southpark_r_fix="2554553944",
  deathrun_sonic_fixed3="2554553652",
  deathrun_solar_v3_1="2554553425",
  deathrun_snowstone="2554553105",
  deathrun_snowdream="2554552873",
  deathrun_re_zerochance_v1="2554552595",
  deathrun_prisonbreak_v2="2554552493",
  deathrun_pool_final1="2554552319",
  deathrun_poker_final6="2554552120",
  dr_minecraft_v1="2554551974",
  deathrun_helix_d8="2554551455",
  deathrun_goldfever_1="2554551140",
  deathrun_drop_v3="2554551023",
  deathrun_docks_v1="2554550932",
  deathrun_deluxe_v7_1="2554550769",
  dr_dekt_v2_fix="2554550621",
  deathrun_crash_medievil_1="2554534108",
  deathrun_challenging_v1="2554531820",
  deathrun_aztecan_v5_evening="2554529642",
  deathrun_akai_5up3r_f1n4l="2554526501",
  deathrun_no_stone_retextured="2554395347",
  deathrun_cb_egypt_v1="2172896322",
  deathrun_diggerworld_b2="2986138434",
  deathrun_holyshit_gmoddn="2543168469",
 }
local id=ids[game.GetMap():lower()]
local bind=GetConVar("ip")
local address=bind and bind:GetString() or ""
local loopback=address=="127.0.0.2" or (address=="" and game.GetIPAddress():match("^127%.0%.0%.2:"))
if id and loopback then
    local verified=util.JSONToTable(file.Read("shaft_loopback_maps.json","DATA") or "[]")
    if istable(verified) and table.HasValue(verified,game.GetMap():lower()) then
        print("[Shaft] Local BSP verified, skipping Workshop map "..id)
        return
    end
end
if id then
    print("[Shaft] Requesting Workshop map "..id.." (bind "..address..", server "..game.GetIPAddress()..")")
    resource.AddWorkshop(id)
end
