-- Server only. Keep all edits local to this BSP, never modify the preset table.
return function(detect,disabledPath,publish,store)
    local map=game.GetMap()
    local quoted=sql.SQLStr(map)
    local corners=setmetatable({},{__mode="k"})
    local function notice(p,s)
        if IsValid(p) then p:PrintMessage(HUD_PRINTCONSOLE,s.."\n") else print("[Shaft] "..s) end
    end
    local function audit(p,s)
        if ulx and ulx.fancyLogAdmin then ulx.fancyLogAdmin(p,"#A #s",s.." ("..map..")")
        else notice(p,s) end
    end
    local function size(n,min,max)
        return isnumber(n) and n>=min and n<=max and n==math.floor(n)
    end
    local function replace(p,lo,hi,mode)
        if not ZONE or not ZONE.zones then return notice(p,"Зоны ещё не загружены.") end
        if mode=="reset" and not GetConVar("shaft_auto_finish"):GetBool() then
            return notice(p,"Сначала включите shaft_auto_finish на сервере.")
        end
        if ZONE.zones.shaft_manual and ZONE.zones.shaft_manual.type~="end" then
            return notice(p,"Имя shaft_manual уже занято другой зоной.")
        end
        local nextZones={}
        for name,z in pairs(ZONE.zones) do
            if z.type~="end" then nextZones[name]=z end
        end
        if lo then nextZones.shaft_manual={type="end",pos1=lo,pos2=hi,color=color_white,shaftCustom=true} end
        local ok,exported=store.save(mode or "custom",lo,hi)
        if not ok then return notice(p,"Не удалось записать финиш в SQLite.") end
        if not exported then notice(p,"Финиш записан в SQLite. Проверьте файл экспорта shaft_finishes.json перед публикацией.") end
        file.CreateDir("deathrun/zones")
        if mode=="remove" then file.Write(disabledPath,"1")
        elseif file.Exists(disabledPath,"DATA") then file.Delete(disabledPath) end
        store.loaded=nextZones
        ZONE.zones=nextZones
        ZONE:Save()
        if mode=="reset" then detect() end
        -- Creating a finish around someone must not manufacture a record.
        for _,ply in ipairs(player.GetAll()) do
            ply.InZones=ply.InZones or {}
            for name,z in pairs(ZONE.zones) do
                if z.type=="end" then ply.InZones[name]=PlayerInCuboid(ply,z.pos1,z.pos2) end
            end
        end
        ZONE:BroadcastZones()
        if lo then
            local d=hi-lo
            audit(p,string.format("установил финиш %.0f × %.0f × %.0f",d.x,d.y,d.z))
            notice(p,"Для зачёта выйдите из зоны и войдите снова во время забега.")
        elseif mode=="remove" then audit(p,"убрал финиш")
        else audit(p,"вернул штатный финиш") end
        return true
    end
    local function here(p,w,d,h)
        if not size(w,16,2048) or not size(d,16,2048) or not size(h,16,1024) then return notice(p,"Недопустимый размер.") end
        local pos=p:GetPos()
        if math.abs(p:GetForward().y)>math.abs(p:GetForward().x) then w,d=d,w end
        local half=Vector(d/2,w/2,0)
        return replace(p,pos-half,pos+half+Vector(0,0,h))
    end
    local function records(p,action,arg)
        local where="mapname="..quoted
        local tableName="deathrun_records"
        if action=="clearrecords" then
            if arg~="confirm" then return notice(p,"Удалить все времена на "..map.."? Напишите !clearrecords confirm") end
        else
            -- Same grouping and tie order as the board. Keep older/slower attempts.
            local rows=sql.Query([[SELECT r.rowid AS id,COALESCE(NULLIF(p.nick,''),'Игрок') AS nick,r.seconds AS best
              FROM ]]..tableName..[[ r LEFT JOIN shaft_profiles_v1 p ON p.uid=CAST(r.sid64 AS TEXT)
              WHERE r.mapname=]]..quoted..[[ AND r.seconds>0 AND CAST(r.sid64 AS INTEGER)>76561197960265728
              AND r.rowid=(SELECT s.rowid FROM ]]..tableName..[[ s WHERE s.mapname=r.mapname AND s.sid64=r.sid64 AND s.seconds>0
                  ORDER BY s.seconds,s.rowid LIMIT 1) ORDER BY r.seconds,r.sid64 LIMIT 9]])
            if rows==false then return notice(p,"Ошибка чтения таблицы.") end
            rows=rows or {}
            if action=="finishrecords" then
                notice(p,map.." · ТОП-9 · !delrecord номер или !delrecord id123")
                for i,r in ipairs(rows) do
                    local t=math.max(1,math.Round(tonumber(r.best)*100))
                    notice(p,string.format("%d. %s  %02d:%02d:%02d  id%s",i,r.nick,math.floor(t/6000),math.floor(t/100)%60,t%100,r.id))
                end
                if #rows==0 then notice(p,"Пока нет результатов.") end
                return
            end
            local rank=arg:match("^[1-9]$") and tonumber(arg)
            local id=rank and rows[rank] and rows[rank].id or arg:match("^id(%d+)$")
            if not id then return notice(p,"Нет такого места. Список доступен через !finishrecords.") end
            where=where.." AND rowid="..sql.SQLStr(id)
        end
        if sql.Query("DELETE FROM "..tableName.." WHERE "..where)==false then return notice(p,"Ошибка удаления рекорда.") end
        local n=tonumber(sql.QueryValue("SELECT changes()")) or 0
        if n>0 then hook.Run("ShaftRecordsRemoved") end
        if n==0 then return notice(p,"Подходящих записей нет.") end
        publish()
        audit(p,"удалил записи времени ("..n..")")
    end
    local function manage(p,op,a,b,c)
        if op=="finishboard" or op=="finishboardreset" then
            local z=ZONE and ZONE.zones and ZONE.zones.shaft_manual
            if not z or z.type~="end" then return notice(p,"Сначала установите ручной финиш через !finish или !finish1 и !finish2.") end
            local board
            if op=="finishboard" then
                board=p:GetPos()+Vector(0,0,a or 36)
                if board:DistToSqr((z.pos1+z.pos2)*.5)>512*512 then
                    return notice(p,"Поставьте таблицу в пределах 512 юнитов от центра финиша.")
                end
            end
            local ok,exported=store.save("custom",z.pos1,z.pos2,board)
            if not ok then return notice(p,"Не удалось сохранить положение таблицы.") end
            z.shaftBoard=board
            ZONE:Save()
            ZONE:BroadcastZones()
            audit(p,board and "переместил таблицу рекордов" or "вернул таблицу к финишу")
            if not exported then notice(p,"Проверьте экспорт shaft_finishes.json.") end
        elseif op=="finish" then
            return here(p,a or 192,b or 64,c or 112)
        elseif op=="finish1" then
            corners[p]=p:GetPos()
            notice(p,"Первый угол отмечен. Встаньте в противоположный и напишите !finish2.")
        elseif op=="finish2" then
            if not corners[p] then return notice(p,"Сначала отметьте первый угол командой !finish1.") end
            local lo,hi=VectorMinMax(corners[p],p:GetPos())
            local h=a or 112
            if hi.x-lo.x<16 or hi.y-lo.y<16 or hi.x-lo.x>2048 or hi.y-lo.y>2048 or not size(h,16,1024) or hi.z-lo.z+h>1024 then
                return notice(p,"Стороны должны быть от 16 до 2048, общая высота до 1024. Выберите второй угол заново.")
            end
            if replace(p,lo,hi+Vector(0,0,h)) then corners[p]=nil end
        elseif op=="finishremove" then replace(p,nil,nil,"remove")
        elseif op=="finishreset" then replace(p,nil,nil,"reset")
        elseif op=="finishrecords" or op=="delrecord" or op=="clearrecords" then records(p,op,tostring(a or "")) end
    end
    hook.Add("ShaftFinishAdmin","ShaftFinishManage",function(p,...)
        if not IsValid(p) or not p:IsPlayer() or not p:IsFullyAuthenticated() or not p:IsSuperAdmin() then return end
        manage(p,...)
    end)
    -- Preserve the local server-console shortcuts.
    concommand.Add("shaft_finish_here",function(p,_,args)
        if IsValid(p) then return end
        local list=player.GetHumans()
        for _,v in ipairs(list) do
            if (#list==1 and not args[1]) or v:UserID()==tonumber(args[1]) then return here(v,192,64,112) end
        end
        print("[Shaft] Supply a player user ID from status.")
    end)
    concommand.Add("shaft_finish_remove",function(p)
        if not IsValid(p) then replace(p,nil,nil,"reset") end
    end)
end
