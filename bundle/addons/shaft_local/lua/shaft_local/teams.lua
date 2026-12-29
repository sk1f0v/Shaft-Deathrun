-- Server only. Exclude last round's killers before drawing without replacement.
return function(players, ratio, maximum, previous)
    local fresh, repeaters = {}, {}
    for _, p in ipairs(players) do
        local pool = previous[p] and repeaters or fresh
        pool[#pool+1] = p
    end
    local count = math.max(0, math.min(#players-1, maximum, math.ceil(ratio*#players)))
    local deaths, runners, selected = {}, {}, {}
    for i=1,count do
        local pool = #fresh>0 and fresh or repeaters
        local p = table.remove(pool, math.random(#pool))
        deaths[i], selected[p] = p, true
    end
    for _,p in ipairs(players) do
        if not selected[p] then runners[#runners+1] = p end
    end
    return deaths, runners, selected
end
