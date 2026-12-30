-- Mud and Gore | Damage, inventory and kill credit stay with the game.
local M, g = {}, love.graphics
local key = "mud_and_gore_mark"
local sin,cos,pi,min,max,floor = math.sin, math.cos, math.pi, math.min, math.max, math.floor
local unpack = unpack or table.unpack
local function pack(...) return {n=select("#",...), ...} end
local function options() return QM and QM.settings and QM.settings.mud_and_gore or {} end
local function stockMode()
    local o=options()
    return o.wounds==false and o.burns==false and o.blasts==false and o.burial==false and o.stock_blood==true and o.bleed_poses==0
end
local function weak() return setmetatable({}, {__mode="k"}) end
local function log(s) print("[Mud and Gore] "..tostring(s)) end
local issues={}
local function report(err)
    local s=tostring(err)
    if not issues[s] then log(s); issues[s]=true end
end
local function safe(fn,...)
    local ok,value=pcall(fn,...)
    if not ok then report(value); return nil end
    return value
end
local function saved(fn,...)
    g.push("all")
    local ok,val=pcall(fn,...)
    g.pop()
    -- LÖVE 11 can leave OpenGL's clip rectangle inverted after a canvas
    -- switch, even when getScissor reports the right values. Reapply a
    -- caller's clip before drawing the first instance of a newly baked pose.
    local x,y,w,h=g.getScissor()
    if x then g.setScissor();g.setScissor(x,y,w,h) end
    if not ok then error(val,0) end
    return val
end
local function roll(x,y,id)
    return math.abs(floor(x*37+y*109+(tonumber(id) or 0)*137))%65521
end
local function valid(x,y)
    return type(x)=="number" and type(y)=="number" and not (x==10000 and y==10000)
end

local points={{45,37},{54,42},{40,48},{47,25},{45,16},{35,76},{58,74},{37,35},{52,51},{43,40}}
-- Save only names and kit numbers in player.qmDeco. Pin the exact frame
-- separately for this battle, including through German Side's draw swaps.
local sources,bodies=weak(),weak()
local drawTags={gsWehr="axis",gsSs="ss",gsOfficer="officer",gsCommando="frie",gsFj="fj",
    gsFeld="feld",gsVolks="volks",gsVg="vg",gsLuft="luft",gsJager="jager",gsYank="allied",gsBro="sarge"}
local dressing={}
local fx={ground=1}
-- Remember only visual equipment. The game's loot and ammo remain untouched.
do
    local bags=weak()
    local function has(n) return n==true or (tonumber(n) or 0)>0 end
    local tools={engy=true,engineer=true,pionier=true,pioneer=true,sapper=true,desapper=true}
    local function readKit(s)
        local w=type(s.weapon)=="table" and s.weapon or {}
        local engineer=tools[s.spec] or tools[s.tag] or has(s.pionier) or has(s.gsEngineer) or s.gsRole=="engy"
        local radio=s.gsRadio or s.spec=="comms" or s.spec=="siggy" or s.gsRole=="comms" or s.tag=="comms" or s.spec=="radio" or s.spec=="radioman" or s.spec=="radioMan" or s.spec=="rto" or s.gsRole=="radio" or has(s.radio) or has(s.lootRadio)
        local flame=has(s.flamer) or has(s.flameThrower) or s.spec=="flamer" or w.tag=="flamer" or w.tag=="flamethrower"
        if not flame and type(s.buff)=="table" then
            for _,v in ipairs(s.buff) do if type(v)=="table" and (v.buffType=="flamer" or v.tag=="flamer") then flame=true;break end end
        end
        local grenade=has(s.lootFrag) or has(s.frags) or has(s.gsKugelStock) or has(s.gsEggStock) or has(s.gsKugelLoot) or has(s.gsEggLoot)
        local n=(flame and 2 or radio and 1 or engineer and 3 or 0)+(grenade and 4 or 0)
        if n>0 then return n end
    end
    function fx.keepKit(s,amount,src)
        if not s then return end
        local prior=bags[s]
        if prior and prior.id==s.id and (s.health or 0)<=10 then return end
        local n=readKit(s)
        bags[s]=n and {id=s.id,n=n} or nil
    end
    function fx.carry(s)
        local b=bags[s]
        local n=readKit(s)
        if not b or s.id~=b.id then return n end
        if not n then return b.n end
        -- A grenade can be the only item still present after the game drops a pack.
        return (n%4>0 and n%4 or b.n%4)+((n>=4 or b.n>=4) and 4 or 0)
    end
    function fx.forgetKit(s) bags[s]=nil end
    -- Some stock equipment comes on a padded soldier-sized image. Locate
    -- the solid case once, without letting a radio aerial set its pivot.
    local bounds=weak()
    local function measure(img)
        local data=fx.readGear(img)
        local w,h=data:getDimensions()
        local rows,cols={},{}
        local mx,my=0,0
        for y=0,h-1 do
            for x=0,w-1 do
                if select(4,data:getPixel(x,y))>.40 then
                    rows[y]=(rows[y] or 0)+1;cols[x]=(cols[x] or 0)+1
                    mx,my=max(mx,cols[x]),max(my,rows[y])
                end
            end
        end
        data:release()
        local function range(hist,dim,peak)
            local a,b=0,dim-1
            while a<b and (hist[a] or 0)<peak*.27 do a=a+1 end
            while b>a and (hist[b] or 0)<peak*.27 do b=b-1 end
            return (a+b+1)/2,b-a+1
        end
        if not (mx>0 and my>0) then return false end
        local x,width=range(cols,w,mx)
        local y,height=range(rows,h,my)
        return {x=x,y=y,w=width,h=height}
    end
    local function piece(img,x,y,size,angle,kind)
        g.push();g.translate(x,y);g.rotate(angle)
        local pivot
        if (type(img)=="userdata" or type(img)=="table") and img.getDimensions then
            if bounds[img]==nil then bounds[img]=safe(saved,measure,img) or false end
            pivot=bounds[img]
        end
        if pivot then
            g.setColor(1,1,1,1)
            local scale=min(size/max(pivot.w,pivot.h),(kind==4 and 13 or 25)/pivot.h)
            g.draw(img,0,0,0,scale,scale,pivot.x,pivot.y)
        elseif kind==3 then
            g.setColor(.09,.08,.065,1);g.rectangle("fill",-14,-10,28,20,2)
            g.setColor(.32,.34,.22,1);g.rectangle("fill",-13,-9,26,18,2)
            g.setColor(.47,.47,.32,1);g.rectangle("fill",-12,-8,24,7,1)
            for i=-1,1,2 do
                g.setColor(.20,.14,.09,1);g.rectangle("fill",i*8-1.5,-9,3,18)
                g.setColor(.67,.64,.49,1);g.rectangle("fill",i*8-1.8,-2,3.6,2)
            end
            g.setLineWidth(2.4);g.setColor(.58,.44,.27,1);g.line(-11,6,8,-4)
            g.setColor(.22,.22,.18,1);g.polygon("fill",4,-5,10,-9,14,-3,8,0)
        elseif kind==4 then
            g.setColor(.15,.12,.08,1);g.rectangle("fill",-1,-6,2,10)
            g.setColor(.29,.32,.19,1);g.rectangle("fill",-2.6,-5,5.2,6,1)
        elseif kind==2 then
            for i=-1,1,2 do
                g.setColor(.08,.07,.06,1);g.rectangle("fill",4*i-4,-10,8,20,3)
                g.setColor(.38,.34,.22,1);g.rectangle("fill",4*i-3,-9,6,18,2)
                g.setColor(.61,.54,.35,1);g.rectangle("fill",4*i-2,-7,1,13)
            end
        else
            g.setColor(.08,.07,.06,1);g.rectangle("fill",-8,-9,16,18,1)
            g.setColor(.32,.34,.23,1);g.rectangle("fill",-7,-8,14,16,1)
            g.setColor(.14,.13,.11,1);g.setLineWidth(1);g.line(5,-7,7,-19)
            for i=-5,1,2 do g.line(-4,i,4,i) end
        end
        g.pop()
    end
    function fx.kit(d,prone,x,y)
        local n=d.mudCarry
        if not n then return end
        g.push("all");g.translate(x,y)
        local item=n%4
        if item>0 then
            local pic=item==2 and (pack_flamer or pack_flamer2) or item==1 and (pack_radio or pack_radio2)
            if item==3 and not d.kit and not d.variant then pic=engy_pack or engy_pack2 end
            piece(pic,prone and 0 or -15,prone and 0 or -1,prone and (item==3 and 28 or 24) or 19,prone and 0 or -.19,item)
        end
        if n>=4 then piece(pack_frag,prone and 11 or 12,prone and 16 or 11,13,.27,4) end
        g.pop()
    end
end
local function identity(s)
    local b=bodies[s]
    local tag=s.tag or (s.faction=="axis" and "axis" or "allied")
    local variant=b and b.modularVariant or s.modularVariant
    local gs=rawget(_G,"germanSide")
    if gs and gs.active and gs.active() then
        local look=s.gsRogue and gs.ROGUE_DRAW and gs.ROGUE_DRAW[s.gsRogue]
        local uniform=s.faction=="axis" and not look and
            (s.gsUsCommando and gs.COMMANDO or gs.ELITE_LOOKS and gs.ELITE_LOOKS[s.gsEliteKit]
              or gs.UNIFORMS and gs.UNIFORMS[tag])
        if uniform then variant=variant or uniform.kit end
        if s.gsYank then tag="allied"
        elseif look then tag=look.from
        elseif drawTags[tag] then tag=drawTags[tag]
        elseif s.faction=="allied" and tag=="allied" then
            local spec=gs.SPEC_DRAW and gs.SPEC_DRAW[s.spec]
            local group=gs.GROUP_DRAW and gs.GROUP_DRAW[s.gsGroup]
            local v=s.spec=="officer" and spec or group or spec
            tag=v and v.from or "axis"
        elseif s.gsCrowd and not variant and gs.CROWD_DRAW then tag=gs.CROWD_DRAW.from
        else tag=(gs.DRAW_AS and gs.DRAW_AS[tag]) or tag end
    end
    if b and b.gsBody then tag=b.gsBody end
    local f=rawget(_G,"RealUniform") or rawget(_G,"FieldUniforms")
    local kit=f and f.casualtyKit and safe(f.casualtyKit,s) or b and b.fieldKit or s.fieldKit
    if not kit and f and (f.capture or f.pick) then kit=safe(f.capture or f.pick,s) end
    if not kit and f and f.trenchKit then kit=safe(f.trenchKit,s) end
    local art
    if b and b.qmBase and b.name~=b.qmBase then art=b.name
    elseif QM and QM.Art and QM.Art.name and s.tag then
        -- QM.Art can consume a pose or assign a random look. Query a copy.
        local proxy={}
        for k,v in pairs(s) do proxy[k]=v end
        if proxy.qmArt==nil then proxy.qmArt=false end
        local name=safe(QM.Art.name,proxy,"_dead",true)
        if name and name~=s.tag.."_dead" then art=name end
    elseif s.qmArt and type(s.qmArt)=="string" then art=s.qmArt.."_dead" end
    return {mudCarry=fx.carry(s),tag=tag,variant=variant,kit=kit,art=art,gsMountain=s.gsMountain,gasLook=s.gasLook,mudFaction=s.faction,mudWounds=s.mudWounds}
end
local rigImages={}
local function basePicture(d)
    if sources[d] then return sources[d] end
    local f=rawget(_G,"RealUniform")
    local ms=rawget(_G,"modularSoldiers")
    local gs=rawget(_G,"germanSide")
    local function get(n)
        if not n then return end
        if gs and gs.originalPicture then return gs.originalPicture(n) end
        return rawget(_G,n)
    end
    local img=d.gasLook=="glider" and GSJager and safe(GSJager.dead,d)
    if not img then img=d.kit and f and f.image and safe(f.image,d.kit,"dead") end
    if not img and (d.gsMountain or d.gasLook) and GSJager then img=safe(GSJager.dead,d) end
    if not img and ms and ms.decoFrame then
        img=safe(ms.decoFrame,{name=d.tag.."_dead",modularVariant=d.variant,fieldKit=d.kit})
    end
    if not img then img=get(d.art) or get(d.tag.."_dead") end
    -- Some units have a rig and no global _dead image. Never substitute a
    -- field-gray infantryman for an unknown or unavailable specialist.
    if not img and soldierKits and soldierPoses and soldierRig then
        local id=d.variant or d.tag
        if soldierKits[id] then
            local pose=soldierPoses.get("dead",id)
            if pose then
                rigImages[id]=rigImages[id] or safe(soldierRig.bake,soldierKits[id],pose)
                img=rigImages[id]
            end
        end
    end
    if img then sources[d]=img end
    return img
end

local function picture(d)
    local img=basePicture(d)
    if not img or not d.mudWounds then return img end
    return dressing.frame(img,d,"dead")
end

-- Shot classes use MnB and German Side weapon tags. Normalize display
-- names too, so "7.92x57" and ".30-06" work on custom guns.
local calibers={}
local function gunList(class,names)
    for n in names:gmatch("%S+") do calibers[n]=class end
end
gunList("9mm","9 9mm 9x19 9x19mm 9mmluger9x19 9mmpara 9mmluger mp38 mp40 mp41 sten stenmkvi m38 p38 p08 luger browninghp hipower")
gunList("pistol","m1911 1911 colt45 45acp 45 tommy thompson m3 greasegun ppsh41")
gunList("792","792 792mm 792x57 792x57mm 792x57mauser 792mmmauser 8mmmauser k98 kar98 k98k kar98k g98 g33 g41 g41w g41wb g43 gew43 scopedk98 scopedg33 scopedg43 fg42 zb26 mg15 mg34 mg42")
gunList("3006","3006 3006springfield 3006sprg 762x63 762x63mm m1 m1bay garand m1garand matchgarand scopedgarand m1941 t20 t22 springfield scopedspringfield m1903 1917 m1917 bar johnson m1919")
gunList("rifle","svt40 bren vicker vickers scopedenfield enfield mas36 chauchat")
gunList("intermediate","stg44 irstg44 mp44 vg15 m1carbine m2carbine m2carbinea1 m1carbinepara 792x33 30carbine")
gunList("heavy","shotgun")
gunList("cannon","boysrifle boys boysat boysantitankrifle pz39 pzb39 pzb1939 panzerbuchse39 panzerbchse39")
gunList("cannon","50 50cal cal50 50bmg 50caliber 50calibre fifty fiftycal 127mm 127x99 127x99mm m2hb m2 browningm2 m2browning m250 m250cal browning50cal zb60 zb60mg 15mm 15x104 flak30 20mm 2cm 20x138b 20x110 25mm 30mm 37mm 40mm 40x311r bofor bofors boforhit autocannon flak flak38 flakpanzer flakpanzeriv sdkfz222 kwk30 kwk38 mg151 drilling")
local function norm(name) return (tostring(name or ""):lower():gsub("[^%da-z]","")) end
local function classify(who,weapon)
    local n=norm(weapon)
    local gun=type(who)=="table" and who.weapon
    if (n=="pzexplosion" or n=="flakexplosion") and type(gun)=="table"
        and (norm(gun.tag)=="pz39" or norm(gun.tag)=="boysrifle" or norm(gun.tag)=="pzb39") then return "cannon" end
    if n=="explosion" and type(who)=="table" and calibers[norm(who.tag)]=="cannon" then
        return "cannon"
    end
    if n=="vehiclegun" and type(who)=="table" then
        local tag=norm(who.tag):gsub("^gsv",""):gsub("clear$","")
        local gs=rawget(_G,"germanSide")
        if tag=="m20" or (tag=="halftrack" and who.secondTurret==1) then return "cannon" end
        if (tag=="jeep" or tag=="halftrack") and not (gs and gs.active and gs.active() and
            who.faction=="allied" and not who.gsReal) and not gun then return "cannon" end
        if calibers[tag]=="cannon" then return "cannon" end
        if type(gun)=="table" then return calibers[norm(gun.tag)] or calibers[norm(gun.caliber)] end
        return calibers[norm(gun)]
    end
    if calibers[n] then return calibers[n] end
    if type(gun)=="table" and (n=="" or n==norm(gun.tag)) then
        return calibers[norm(gun.caliber or gun.calibre)] or calibers[norm(gun.tag)]
    end
end
local function geometry(s,killer)
    if type(killer)=="table" and valid(killer.x,killer.y) and valid(s.x,s.y) then
        local x,y=s.x-killer.x,s.y-killer.y
        return math.sqrt(x*x+y*y),math.atan2(y,x)
    end
end
local clock=0
-- Each soldier owns a small save-safe record. A mark has a body site,
-- size, shape, variation and treatment state. Coordinates belong to the
-- pose, never the hit. Only the visual part is copied to a fallen decal.
do
    local rows=weak()
    local fragment={blast=true,mine=true,fragment=true,shrapnel=true}
    local ignore={bleed=true,fire=true,gas=true,drown=true}
    local sites={leftarm=1,leftshoulder=1,arml=1,rightarm=2,rightshoulder=2,armr=2,
        leftchest=3,rightchest=4,leftleg=5,legl=5,leftthigh=5,rightleg=6,legr=6,rightthigh=6}
    function dressing.enabled()
        local o=options()
        return o.wounds~=false and o.living_wounds~=false
    end
    function dressing.visible(d)
        return d and d.mudWounds and dressing.enabled()
    end
    function dressing.clear(s)
        rows[s]=nil
        dressing.release(s)
        s.mudWounds,s.mudAid,s.mudLastHP,s.mudAge=nil,nil,nil,nil
    end
    local function store(s,row)
        local code,debt,age="","",""
        for _,v in ipairs(row.list) do
            code=code..v.site..v.size..v.shape..v.seed..v.state
            age=age..tostring(v.missions or 0)
            debt=debt..string.format("%03d",min(999,math.ceil(v.need)))
        end
        s.mudWounds,s.mudAid,s.mudAge=code,debt,age
    end
    local function restore(s,hp)
        local r={id=s.id,hp=hp,cap=s.maxHealth}
        local a,b=s.mudWounds,s.mudAid
        if type(a)=="string" and #a>0 and #a<=30 and #a%5==0 then
            r.hp=tonumber(s.mudLastHP) or hp
            r.list={}
            for z,n,k,j,t in a:gmatch("([1-6])([1-3])([1-3])(%d)([012345])") do
                local i=#r.list*3
                local debt=type(b)=="string" and tonumber(b:sub(i+1,i+3))
                r.list[#r.list+1]={site=tonumber(z),size=tonumber(n),shape=tonumber(k),
                    seed=tonumber(j),state=tonumber(t),need=debt or tonumber(n)*8,
                    missions=tonumber((s.mudAge or ""):sub(#r.list+1,#r.list+1)) or 0,
                    since=t=="1" and clock or nil}
            end
        end
        rows[s]=r
        return r
    end
    local function record(s,r,lost)
        local kind=r.kind
        if ignore[kind] or not kind and (r.hp<=10 or (tonumber(s.onFire) or 0)>0) then return end
        local shrap=fragment[kind]
        if shrap and options().fragment_wounds==false or kind=="melee" and options().melee_marks==false then return end
        local cut=kind=="melee" or kind=="wire"
        local seed=roll(tonumber(s.x) or 0,tonumber(s.y) or 0,s.id)+floor(r.hp*17+lost*29)
        local part=norm(r.part)
        local zone=sites[part]
        local base=(part=="leg" or kind=="wire") and 5 or part=="arm" and 1
            or (part=="chest" or part=="torso" or part=="abdomen") and 3
        local list=r.list or {}
        r.list=list
        -- With no location in the damage event, prefer unused sites. When
        -- all six are occupied, refresh one instead of piling up holes.
        local used={}
        for i,v in ipairs(list) do used[v.site]=i end
        if not zone then
            local start=base and base+seed%2 or 1+seed%6
            zone=start
            for i=1,(base and 1 or 5) do
                if not used[zone] then break end
                zone=base and base+1-(start-base) or 1+(start+i-1)%6
            end
        end
        local size=lost>=28 and 3 or lost>=12 and 2 or 1
        if r.class=="cannon" or r.class=="heavy" then size=3
        elseif r.class=="9mm" or r.class=="pistol" then size=max(1,size-1) end
        if used[zone] then
            local old=table.remove(list,used[zone])
            if old.state==0 then size=min(3,max(size,old.size+1)) end
        end
        list[#list+1]={site=zone,size=size,shape=shrap and 2 or cut and 3 or 1,
            seed=floor(seed/7)%10,state=0,need=lost}
        store(s,r)
        safe(fx.hit,s,r,list[#list],seed)
        fx.react(s,zone,seed,lost)
    end
    -- Pay healing into the newest injuries first. A field dressing starts
    -- when that wound first receives care. Subsequent hits get a new clock.
    local function heal(s,r,gain,hp)
        if hp>=(tonumber(s.maxHealth) or math.huge) then gain=math.huge end
        for i=#r.list,1,-1 do
            local v=r.list[i]
            if gain<=0 then break end
            if v.need>0 then
                if v.state==0 then v.state,v.since=1,clock end
                local paid=min(gain,v.need)
                v.need,gain=v.need-paid,gain-paid
            end
        end
        store(s,r)
    end
    local function settle(s)
        local hp=tonumber(s.health)
        if not hp or hp<=0 or s.dead==1 or s.dead==true then return end
        local r=rows[s]
        if r and r.id~=s.id then dressing.clear(s);r=nil end
        r=r or restore(s,hp)
        if r.cap==s.maxHealth then
            if r.hp>hp then record(s,r,r.hp-hp)
            elseif r.hp<hp and r.list then heal(s,r,hp-r.hp,hp) end
        end
        r.hp,r.cap,r.kind,r.part,r.class=hp,s.maxHealth,nil,nil,nil
        r.angle=nil
        if r.list then
            if hp~=s.mudLastHP then s.mudLastHP=hp end
            local delay=tonumber(options().bandage_delay) or 6
            local changed=false
            for _,v in ipairs(r.list) do
                if v.since and clock-v.since>=delay then
                    v.state,v.since,v.wrapped,changed=2,nil,clock,true
                elseif v.state>=2 and v.state<5 then
                    -- Bake three discrete fades. No per-frame readbacks.
                    v.wrapped=v.wrapped or (clock-(v.state-2)*60)
                    local stage=min(5,2+floor(max(0,clock-v.wrapped)/60))
                    if stage>v.state then v.state,changed=stage,true end
                end
            end
            if changed then store(s,r) end
        end
        return r
    end
    -- Damage handlers see a proposed amount. Reconcile the previous hit
    -- against actual HP first, including multiple rounds in one update.
    function dressing.observe(s,amount,source)
        if type(s)~="table" or not dressing.enabled() then return end
        local r=settle(s)
        if r and type(source)=="table" then
            r.kind=source.kind
            r.part=source.bodyPart or source.hitZone or source.body_part or source.location
            r.class=classify(source.by,source.weapon)
            local _,a=geometry(s,source.explosion or source.by)
            r.angle=a
        end
    end
    function dressing.bleed(s,weapon)
        if not dressing.visible(s) then return false end
        local r=rows[s]
        return weapon=="bleed" or r and (r.kind=="bleed" or
            (not r.kind and r.hp<=10 and (not weapon or weapon=="unknown"))) or false
    end
    -- One compact digit per wound, in exactly the same order as mudAid.
    -- Count completed campaign missions only, never reloads or menu visits.
    local counted=false
    function dressing.startMission() counted=false end
    function dressing.complete()
        if counted or not player or player.gameType~=0 or player.mazocore then return end
        counted=true
        local seen={}
        for _,roster in ipairs({player.deployedTroops or {},player.troopBin or {}}) do
            if type(roster)=="table" then for _,s in pairs(roster) do
                if type(s)=="table" and not seen[s] and type(s.mudWounds)=="string"
                  and (s.health or 0)>0 and s.dead~=true and s.dead~=1 then
                    seen[s]=true
                    local r=settle(s)
                    if r and r.list then
                        for i=#r.list,1,-1 do
                            local v=r.list[i]
                            if v.state>=2 then
                                v.missions=(v.missions or 0)+1
                                if v.missions>=3 then table.remove(r.list,i) end
                            end
                        end
                        if #r.list==0 then dressing.clear(s) else store(s,r) end
                    end
                end
            end end
        end
    end

    function dressing.sync(s)
        if dressing.enabled() then settle(s) end
    end
    function dressing.update()
        local on=dressing.enabled()
        local mode=tonumber(options().bleed_poses) or 2
        local move=mode>=2 and player and (player.gameState==0 or player.gameState==nil)
            and pause~=true and (tonumber(pause) or 0)==0
        for _,s in pairs(player and player.deployedTroops or {}) do
            if type(s)=="table" then
                if on then settle(s)
                elseif rows[s] or s.mudWounds then dressing.clear(s) end
                if move and (tonumber(s.health) or 0)<=10 and s.dead~=1 then fx.drag(s,mode) end
            end
        end
    end
    function dressing.reset()
        rows=weak()
        dressing.flush()
    end
end

-- QM reports native fragment rolls as non-lethal "blast" events. A
-- lethal blast is a different hook for the explosion's centre. Extra
-- Garands and Sturmzug rolls supply an explicit count and weapon ID.
local frag={}
do
    local rows=weak()
    local heavy={artyexplosion=true,hvyexplosion=true,mortarexplosion=true,
        bombexplosion=true,artillery=true,mortar=true,heavymortar=true,bomb=true}
    local zones={1,9,8,10,2,3}
    function frag.reset() rows=weak() end
    local function enabled()
        return options().wounds~=false and options().fragment_wounds~=false
    end
    -- A damage observer runs BEFORE the subtraction. Only commit a
    -- candidate when HP actually fell. Other mods may cancel or reduce it.
    local function settle(s,row)
        if not row then return end
        local hp=tonumber(s.health)
        if not hp or row.id~=s.id or not enabled() then rows[s]=nil;return end
        if row.before then
            local amount=row.before-hp
            if amount>0 then
                local f=row.pending
                if f then
                    local heavyHit=f.fragKind=="artillery"
                    local previous=row.hit
                    local count=f.fragCount or min(4,1+floor(amount/(heavyHit and 20 or 12)))
                    if previous and clock-row.time<.22 and previous.fragKind==f.fragKind then
                        count=count+previous.fragCount
                        amount=amount+previous.fragPower
                    end
                    f.fragPower=amount
                    f.fragCount=min(6,max(1,floor(count)))
                    f.zone=zones[1+floor(f.seed/7)%#zones]
                    row.time,row.downed=clock,hp<=10
                end
                row.hit=f
            end
            row.before,row.pending=nil,nil
        end
        if not row.hit or (row.downed and hp>10) or (not row.downed and clock-row.time>2.4) then
            rows[s]=nil;return
        end
        return row.hit
    end
    function frag.observe(s,amount,source)
        if type(s)~="table" or type(source)~="table" or not enabled() then return end
        local kind=source.kind
        local row=rows[s]
        if row and row.before then settle(s,row);row=rows[s] end
        if kind=="bleed" then return end
        if source.lethal or s.dead==1 or s.dead==true then rows[s]=nil;return end
        if (tonumber(amount) or 0)<=0 or not tonumber(s.health) then return end
        local e=type(source.explosion)=="table" and source.explosion or nil
        local tag=norm(source.weapon or (e and e.tag))
        local native=kind=="blast" and (not e or
            (tonumber(e.fragDamage)~=0 and tonumber(e.fragRadius)~=0))
        local hit
        if (native or kind=="shrapnel" or kind=="fragment" or kind=="mine") and valid(s.x,s.y) then
            local seed=roll(s.x,s.y,s.id)
            local _,angle=geometry(s,e)
            local shell=heavy[tag] or (e and heavy[norm(e.tag)])
            hit={shot="shrapnel",fragKind=source.gsCannon and source.gsTrauma~=false and "autocannon" or shell and "artillery" or "light",
                fragCount=tonumber(source.fragments),seed=seed,angle=angle or seed*.47,
                spread=(tonumber(options().spread) or 100)/100}
        elseif not row then return end
        row=row or {id=s.id}
        row.before,row.pending=tonumber(s.health),hit
        rows[s]=row
    end
    function frag.current(s) return settle(s,rows[s]) end
    function frag.fatal(s)
        local f=frag.current(s)
        if not f then return end
        -- Only a fallen soldier can lose a limb. Large hits tear one off,
        -- with a chance for medium shell fragments and none for grenades.
        if f.fragKind=="autocannon" and (f.fragPower>=16 or
            f.fragPower>=7 and (floor(f.seed/13)*47)%100<48) then
            f.style=5+floor(f.seed/19)%4
        end
        if f.fragKind=="artillery" and (f.fragPower>=32 or
            f.fragPower>=14 and (floor(f.seed/11)*73)%100<45) then
            f.style=10+floor(f.seed/17)%4
        end
        return f
    end
    function frag.tick(marks,broken)
        for s,row in pairs(rows) do
            -- Keep the impact until the delayed death callback has copied
            -- it to the decal. Discard stale records for removed soldiers.
            if marks[s] or broken[s] or not valid(s.x,s.y) then
                rows[s]=nil
            elseif settle(s,row) and (s.dead==1 or s.dead==true) and clock-row.time>2.4 then
                rows[s]=nil
            end
        end
    end
end

local impacts=weak()
local function shotInfo(s,killer,weapon,seed)
    local hit=impacts[s]
    local range,angle=geometry(s,killer)
    local caliber=classify(killer,weapon)
    if hit and hit.killer==killer and hit.weapon==weapon then
        range,angle,caliber=hit.range,hit.angle,hit.caliber
    end
    if not caliber then return end
    local close=range and range<=(tonumber(options().close_range) or 160)
    local style
    if caliber=="cannon" then style=10+seed%4
    elseif caliber=="heavy" then style=close and (10+seed%4) or 9
    elseif caliber=="792" or caliber=="3006" or caliber=="rifle" then
        style=close and (4+seed%5) or (9+5*(seed%2))
    elseif caliber=="intermediate" and close then style=9 end
    return {shot=caliber,style=style,range=range,angle=angle or seed*.47,seed=seed,
        zone=1+seed%#points,spread=(tonumber(options().spread) or 100)/100}
end

-- Partition the original 94 x 116 front view in normalized anatomical space.
-- Each opaque pixel belongs to exactly one piece. Use a torn boundary and
-- stain only the exposed edge. No sprite readback after the first split.
local fragments=weak()
local function cut(img,style)
    local w,h=img:getDimensions()
    if w<8 or h<8 or w>1024 or h>1024 then return end
    local canvas=g.newCanvas(w,h)
    g.setCanvas(canvas); g.origin(); g.setScissor(); g.setShader(); g.setStencilTest()
    g.setBlendMode("replace"); g.clear(0,0,0,0); g.setColor(1,1,1,1)
    g.draw(img,0,0)
    g.setCanvas(); local src=canvas:newImageData()
    canvas:release()
    local data,parts={},{}
    local count=style==20 and 8 or 4
    for i=1,count do data[i]=love.image.newImageData(w,h) end
    local function region(x,y)
        local u,v=x*94/w,y*116/h
        local edge=1.8*sin(u*1.73)+1.55*sin(.71*u)+sin(u*3.14)
        local side=1.4*cos(1.3*v)+1.6*sin(v*.66)
        -- Boots overlap near the ankles in the front-view rig. Follow the
        -- bent knee instead of cutting vertically through either boot.
        local leg=v<90 and 47+side*.48 or (v<97 and 47-(v-90)*.67 or 43.3)
        if style==20 then
            local rip=edge*1.42+1.9*sin(v*2.32+u*.8)
            if v>67+.13*(u-47)+rip then return u<leg and 2 or 3 end
            if v<25+edge and u>23 and u<65 then return 4 end
            if u<29+side*1.5 and v<56 then return 5 end
            if u>62+side*1.6 and v<56 then return 6 end
            if v>53-.20*(u-47)+rip then return 8 end
            if u>45+(v-39)*.31+side*1.6+sin(u*v)*1.7 then return 7 end
            return 1
        elseif style==15 then
            if u<30 and v>23 and v<58 then return 2 end
            if u>63 and v>22 and v<54 then return 3 end
        elseif style==1 then
            if v>65+.16*(u-47)+edge then return u<leg and 2 or 3 end
            if u>66+side and v>24 then return 4 end
        elseif style==2 then
            if v>53-.13*(u-47)+edge then return 2 end
            if v<24+edge and u>26 and u<60 then return 3 end
            if u<26+side and v>28 then return 4 end
        elseif style==3 then
            if v>74+.21*(u-47)+edge then return u<leg and 2 or 3 end
            if v<25+edge and u>26 and u<60 then return 4 end
        elseif style==4 then -- fractured head and helmet
            if v<24+edge*.64 and u>23 and u<62 then
                if v<13+edge*.3 then return 2 end
                return u<41+side and 3 or 4
            end
        elseif style==5 then
            if u<15+side*.62 and v>34 and v<61 then return 2 end
        elseif style==6 then
            if u>76+side*.72 and v>23 and v<55 then return 2 end
        elseif style==7 or style==8 then
            local x0=style==7 and 32 or 61
            if ((u-x0)/11)^2+((v-47)/10)^2 < 1+.15*edge+.08*side then
                return v<47+edge and 2 or 3
            end
        elseif style==9 or style==14 then
            local x0,y0=style==9 and 42 or 53,style==9 and 40 or 48
            if ((u-x0)/3.1)^2+((v-y0)/3.7)^2 < 1+.12*edge+.06*side then return 2 end
        elseif style==10 or style==11 then
            if v>68+edge and ((style==10 and u<leg) or (style==11 and u>=leg)) then return 2 end
        elseif style==12 then
            if u<30+side and v>23 and v<60 then return 2 end
        elseif style==13 then
            if u>63+side and v>23 and v<56 then return 2 end
        elseif style==16 or style==17 then
            -- Outer upper sleeves. The surrounding arm stays attached.
            local x0=style==16 and 26 or 66
            if v<36.5 and ((u-x0)/5.8)^2+((v-34)/5.5)^2<1+.11*edge+.08*side then return 2 end
        elseif style==18 or style==19 then
            local x0=style==18 and 34 or 58
            if ((u-x0)/5.4)^2+((v-76)/7)^2<1+.13*edge+.06*side then return 2 end
        end
        return 1
    end
    local inset=style==9 or style==14
    local dx=inset and 1 or max(1,floor(w*(style<4 and .039 or .026)))
    local dy=inset and 1 or max(1,floor(h*(style<4 and .035 or .022)))
    for y=0,h-1 do for x=0,w-1 do
        local r,green,blue,a=src:getPixel(x,y)
        if a>.02 then
            local i=region(x,y)
            local p=parts[i] or {x=0,y=0,n=0}
            parts[i]=p; p.x=p.x+x; p.y=p.y+y; p.n=p.n+1
            local function other(X,Y)
                if X<0 or Y<0 or X>=w or Y>=h or region(X,Y)==i then return false end
                return select(4,src:getPixel(X,Y))>.08
            end
            if style~=15 and not (style==4 and i==2) and (other(x,y+dy) or other(x,y-dy) or other(x+dx,y) or other(x-dx,y)) then
                local m=(x*73+y*29+x*y*11)%41/41
                r,green,blue=.27+.39*m,.014+.049*m,.021+.041*m
                if m>.96 then r,green,blue=.77,.47,.32 end
            end
            data[i]:setPixel(x,y,r,green,blue,a)
        end
    end end
    src:release()
    for i=1,count do
        local p=parts[i]
        if p then
            p.x,p.y=p.x/p.n,p.y/p.n
            p.img=g.newImage(data[i])
        end
        data[i]:release()
    end
    return parts
end
local function split(img,style)
    local cache=fragments[img] or {}; fragments[img]=cache
    if cache[style]==nil then cache[style]=saved(cut,img,style) or false end
    return cache[style]
end

local function paintPool(x,y,r,seed,alpha)
    if r<.12 then return end
    g.setColor(.24,.012,.018,alpha*.76)
    g.ellipse("fill",x,y,r,r*.74)
    for i=1,12 do
        local a=i*2.4+seed
        local t=r*(.19+.21*sin(a*6)^2)
        g.ellipse("fill",x+.79*r*cos(a),y+.57*r*sin(a),t,t*.78)
    end
    g.setColor(.33,.008,.013,alpha*.77)
    g.ellipse("fill",x-r*.08,y+r*.11,r*.71,r*.5)
    g.setColor(.18,.002,.008,alpha*.82)
    g.ellipse("fill",x+r*.16,y-r*.12,r*.52,r*.41)
end
local function paintSpray(seed,blast)
    for i=1,(blast and 39 or 23) do
        local f=(i*37+seed)%97/97
        local a=sin(i*39+seed)*(blast and pi or (.08+.38*f))
        local t=(5+f*f*(blast and 94 or 85))
        local x,y=t*cos(a),t*sin(a)
        local size=.55+(i*7%11)*.16
        g.setColor(.37+.13*sin(i),.009,.019,.87)
        if i%4==0 then
            g.polygon("fill",x-y*.014,y+x*.014,x+y*.014,y-x*.014,x*.52,y*.52)
        else g.ellipse("fill",x,y,size*1.15,size*.84) end
    end
end
-- Shared textures keep settled marks cheap even when a battle runs for hours.
-- Baked with premultiplied alpha on an isolated canvas, then retained as
-- images so a fullscreen toggle does not erase them.
local textures={}
local function bake(w,fn,...)
    local c=g.newCanvas(w,w)
    g.setCanvas(c); g.origin(); g.setScissor(); g.setShader(); g.setStencilTest()
    g.setBlendMode("alpha"); g.clear(0,0,0,0); g.translate(w/2,w/2)
    fn(...)
    g.setCanvas()
    local data=c:newImageData()
    local img=g.newImage(data)
    data:release(); c:release()
    return img
end
local function stamp(tex,x,y,s,a)
    local half=tex:getWidth()/2
    g.setBlendMode("alpha","premultiplied")
    g.setColor(a,a,a,a)
    g.draw(tex,x,y,0,s,s,half,half)
    g.setBlendMode("alpha")
end
local function stain(x,y,r,seed,alpha)
    if fx.ground<=0 then return end
    alpha=alpha*fx.ground
    if r<.12 then return end
    local n=seed%7
    if not textures[n] then textures[n]=saved(bake,96,paintPool,0,0,36,n,1) end
    stamp(textures[n],x,y,r/36,alpha)
end
local function spray(seed,blast)
    if fx.ground<=0 then return end
    local n=seed%11+(blast and 30 or 10)
    if not textures[n] then textures[n]=saved(bake,224,paintSpray,n,blast) end
    stamp(textures[n],0,0,1,fx.ground)
end
local function elapsed() return player and tonumber(player.mudGoreSeconds) or 0 end
-- First change after the configured interval. The final stage takes ten
-- intervals in total, measured on the same unpaused clock as the casualty.
local function progress(d)
    local at=tonumber(options().decay) or 720
    if at<=0 or not d.born then return 0 end
    local time=elapsed()-d.born
    if time<at then return 0 end
    return min(1,max(.000001,(time-at)/(at*9)))
end
M.decay=progress
local function phase(k)
    local t=1+k*9
    if t<1.5 then return 1 end
    if t<2 then return 2 end
    return min(11,floor(t+.00001)+1)
end

-- Always classify the unaged sprite. These bounds are the exposed side
-- profile, neck, open and closed hands, rolled sleeves and torn knee.
-- Neutral gloves, field gear and the helmet must survive every stage.
local function skin(x,y,r,gc,b,a)
    if a<.45 or r<.58 or r-gc<.075 or gc-b<.055 or r-b<.18 or gc<.32 then return false end
    if x>=35 and x<=53 and y>=10 and y<=25 then return true end
    if x>=40 and x<=48 and y>=26 and y<=30 then return true end
    if x>=40 and x<=47 and y>=31 and y<=35 and r>.81 and gc>.57 then return true end
    if x<=16 and y>=43 and y<=55 or x>=77 and y>=29 and y<=46 then return true end
    if r<.8 or gc<.55 then return false end
    return (x>=14 and x<=24 and y>=37 and y<=46) or
        (x>=69 and x<=76 and y>=34 and y<=41) or
        (x>=60 and x<=65 and y>=80 and y<=86)
end

-- A single small atlas for the exposed areas of the 94 x 116 pose.
-- No torso, leg or sleeve replacement. The original mask clips even the
-- jaw and wrist bones where a toque, chinstrap or glove covers them.
local atlas
local function bones()
    if atlas then return atlas end
    local c=g.newCanvas(94,116)
    g.setCanvas(c);g.origin();g.setScissor();g.setStencilTest();g.setShader()
    g.setBlendMode("replace","premultiplied");g.clear(.102,.078,.056,1)
    g.setLineStyle("rough");g.setLineJoin("bevel")
    local function ivory() g.setColor(.84,.78,.63,1) end
    local function shade() g.setColor(.56,.47,.34,1) end
    local function ink() g.setColor(.088,.071,.055,1) end
    local function bone(w,...)
        ink();g.setLineWidth(w+1.6);g.line(...)
        shade();g.setLineWidth(w);g.line(...)
        ivory();g.setLineWidth(max(1,w*.65));g.line(...)
    end
    bone(3.6,43,21,44,36)
    for y=25,35,2 do bone(1,41,y,47,y) end
    -- Three-quarter skull under the soldier's original headgear.
    shade();g.ellipse("fill",43,14,10,7)
    ivory();g.ellipse("fill",45,14,8,6)
    ivory();g.rectangle("fill",40,16,12,5)
    ink();g.ellipse("fill",44,15,3.25,3.2);g.ellipse("fill",52,15,1.65,2.6)
    g.polygon("fill",48.6,16,46.7,19.3,50.4,19.3)
    bone(2.2,38,17,40,22,46,24,51,24)
    for x=43,51,2 do
        ivory();g.rectangle("fill",x,20,1,2)
        shade();g.rectangle("fill",x,23,1,1)
    end
    -- Radius and ulna, wrist and individual fingers.
    bone(2.2,25,39,13,46,8,47);bone(1.4,25,42,14,49,9,50)
    bone(2.1,68,37,80,38,84,38);bone(1.5,68,40,80,41)
    bone(1.1,81,37,81,33,83,31)
    for j=0,2 do
        bone(1.25,84,37+j*2,88,35+j*4,93-j*2,35+j*5)
        bone(1.35,6+j*3,47,5+j*3,51,7+j*3,53)
    end
    bone(1.4,81,40,84,45,88,46)
    bone(3,59,78,63,84,61,87)
    ivory();g.ellipse("fill",62,83,2.3,2.2)
    g.setCanvas();atlas=c:newImageData();c:release()
    return atlas
end
-- Larger contiguous areas open around the fingertips, cheek, hands,
-- jaw and wrists in turn. Speckling follows a fixed map across saves.
local function uncover(x,y,n)
    local t
    if x<=24 then t=6.7+(x-6)*.18
    elseif x>=69 then t=6.1+(92-x)*.18
    elseif y>=80 then t=9.8
    elseif y>=25 then t=10.8
    else t=7.1+math.abs(47-x)*.2+math.abs(15-y)*.23 end
    return min(11,max(6,floor(t+(n-.45)*3)))
end
local function readSprite(img)
    local w,h=img:getDimensions()
    local canvas=g.newCanvas(w,h)
    g.setCanvas(canvas);g.origin();g.setScissor();g.setShader();g.setStencilTest()
    g.setBlendMode("replace","premultiplied");g.clear(0,0,0,0);g.setColor(1,1,1,1);g.draw(img)
    g.setCanvas();local data=canvas:newImageData();canvas:release()
    return data
end
fx.readGear=readSprite
-- Paint the actual resolved frame. This runs after the game's kit/pose
-- selection and before Mud and Gore's limb cuts, crawling and cover masks.
do
    -- Left and right sleeves, torso, thighs (the near hip when standing).
    -- Final triple is the helmet exclusion circle. Coordinates follow the
    -- frame, so the same mark moves with the arms during aim and reload.
    local dead={94,116,{23,38,1.13},{68,37,1.69},{38,37,-.24},{54,44,.27},{37,81,-.14},{58,79,-.42}}
    local idle={100,100,{29,44,1.2},{73,45,.35},{40,37,-.4},{64,36,.34},{44,29,-.1},{56,28,.1},{54,49,12}}
    local aim={100,100,{31,33,1.12},{63,62,1.1},{43,31,-.32},{69,44,.6},{53,28,.42},{64,34,.64},{50,50,12}}
    local load={100,100,{26,54,.35},{63,32,1.01},{34,36,-.57},{50,33,.33},{41,29,-.43},{49,23,-.37},{43,48,12}}
    local duck={100,100,{23,66,.84},{65,64,1.33},{34,49,-.32},{50,48,.25},{36,38,-.25},{53,37,.29},{44,68,12}}
    local prone={67,126,{12,99,.78},{58,92,1.08},{24,86,-.35},{43,84,.28},{18,46,-.48},{48,43,.12},{35,101,11}}
    local pinned={67,115,{14,91,1.1},{55,91,1.25},{24,82,-.24},{42,82,.24},{16,45,-.5},{44,43,.11},{32,100,12}}
    local throw={66,67,{24,10,-.55},{57,43,-.4},{31,16,-.21},{52,28,.3},{40,13,-.3},{48,18,.6},{39,33,12}}
    local function layout(state,w,h)
        if state=="dead" or (w==94 and h>=116 and h<=124) then return dead end
        if state=="pinCover" then return duck end
        if h>w*1.34 or state=="proneAim" or state=="proneFire" or state=="pinned" then
            return (state=="pinned" or h/w<1.79) and pinned or prone
        end
        if state=="aim" or state=="fire" or state=="shoot" or state=="call" then return aim end
        if type(state)=="string" and state:match("^reload") then return load end
        if w<=72 and h<=74 and type(state)=="string" and state:match("Throw") then return throw end
        return idle
    end
    dressing.layout=layout
    function dressing.offset(s,down,site)
        local state=s.state
        local prone=state=="proneAim" or state=="proneFire" or state=="pinned"
        local p=down and dead or layout(state,prone and 67 or 100,state=="pinned" and 115 or prone and 126 or 100)
        local pt=p[site+2]
        return (pt[1]-p[1]*.5)*.5,(pt[2]-p[2]*.5)*.5
    end
    local function place(data,p,v,w,h,seed)
        local pos=p[v+2]
        local dy=p==dead and (h==124 and 5 or h-116) or 0
        local sx,sy=w/p[1],p==dead and 1 or h/p[2]
        local cx,cy=(pos[1]+seed%3-1)*sx,(pos[2]+floor(seed/3)%3-1)*sy+dy
        local hat=p[9]
        local function usable(x,y)
            if x<0 or x>=w or y<0 or y>=h then return end
            if hat and (x/sx-hat[1])^2+(y/sy-hat[2])^2<=hat[3]^2 then return end
            local a,b,c,alpha=data:getPixel(x,y)
            if alpha>.66 then return a,b,c,alpha end
        end
        local px,py,dist
        for y=floor(cy)-6,floor(cy)+6 do
            for x=floor(cx)-6,floor(cx)+6 do
                local r=(x-cx)^2+(y-cy)^2
                if (not dist or r<dist) and usable(x,y) then px,py,dist=x,y,r end
            end
        end
        return px,py,pos[3],usable
    end
    local function paint(data,p,w,h,scale,site,size,shape,seed,state)
        local cx,cy,angle,pixel=place(data,p,site,w,h,seed)
        if not cx then return end
        local wrapped=state>=2
        local long=p.rear or p==dead or p==prone or p==pinned or p==duck
        local factor=min(1.6,max(.66,w/p[1]))*(long and 1 or .84)
        local c,s=cos(angle),sin(angle)
        local radius=(3.4+size*1.3)*(.53+.47*scale)
        local reach=math.ceil(max(9,radius*1.9)*factor)
        for y=cy-reach,cy+reach do for x=cx-reach,cx+reach do
            local r,gc,b,a=pixel(x,y)
            if r then
                local u=((x-cx)*c+(y-cy)*s)/factor
                local v=((y-cy)*c-(x-cx)*s)/factor
                local grain=((x*137+y*79+x*y*13+seed*59)%97)/97
                local d=(u*.96)^2+(v*.8)^2
                local tail=v*(seed%2==0 and 1 or -1)
                local seep=(u+.16*tail*(seed%3-1))^2*2.65+(tail-radius*.58)^2*.74
                if tail>0 then d=min(d,seep+radius*radius*.25) end
                local shade=r*.27+gc*.56+b*.17
                local opacity=max(0,min(1,(1-d/(radius*radius)+.71*(grain-.5))*1.3))
                if scale==0 then opacity=0 end
                local dark=(u+.27*v)^2*1.32+v*v*.92
                if shape==3 then dark=((u+.38*v)*1.7)^2+(v*.32)^2
                elseif shape==2 then
                    dark=min(dark,(u+3.6)^2+(v+1.5)^2,(u-1.9)^2+(v-3.1)^2)*1.9
                end
                local rim=1.23+size*.41
                if dark<rim*rim then opacity=max(opacity,.95) end
                local rr,gg,bb=.26+shade*.31+grain*.16,.017+.036*shade,.014+.029*shade
                if dark<rim*rim*.37 then rr,gg,bb=.13+.09*grain,.01,.014
                elseif dark<rim*rim then rr=.48+.13*grain
                elseif d<radius*radius*2.45 and grain>.972 and scale>0 then opacity=.86 end
                if wrapped then rr,opacity=rr*.71,opacity*.65 end
                local alpha=opacity*(.83+.15*grain)
                -- Two overlapping turns of linen with a dark lower fold,
                -- frayed seams, a little strike-through and old blood at the edges.
                if wrapped then
                    local edge=math.abs(v+u*.12)+grain*.46
                    local side=math.abs(u)+grain*.52
                    if edge<4.9 and side<6.8 then
                        local light=.63+shade*.29+.13*grain
                        if edge>4.03 or side>6.15 then light=.18+grain*.16
                        elseif math.abs(v-u*.22+.6)<.66 then light=light*.65
                        elseif v-u*.22<-.6 then light=light+.08 end
                        local stain=max(0,1-(u*u+v*v)/((size+1)^2))*(.32+.23*grain)
                        rr,gg,bb=light*(1-.24*stain),light*(.94-.82*stain),light*(.77-.63*stain)
                        alpha=state==2 and .97 or state==3 and .75 or state==4 and .54 or .33
                    end
                end
                if alpha>0 then data:setPixel(x,y,r+(rr-r)*alpha,gc+(gg-gc)*alpha,b+(bb-b)*alpha,a) end
            end
        end end
    end

    -- Face-down poses draw a new rear jacket over the front pockets.
    -- Reapply just the torso sites on that panel. Arms and legs have
    -- already moved with their own marked pixels.
    function dressing.rear(data,d,dy)
        if not dressing.visible(d) then return end
        local w,h=data:getDimensions()
        local panel={w,h,false,false,{54,53+dy,-.24},{70,60+dy,.27},rear=true}
        local scale=(tonumber(options().blood_smears) or 100)*.01
        for z,n,k,j,t in d.mudWounds:gmatch("([1-6])([1-3])([1-3])(%d)([012345])") do
            if z=="3" or z=="4" then
                paint(data,panel,w,h,scale,tonumber(z),tonumber(n),tonumber(k),tonumber(j),tonumber(t))
            end
        end
    end

    -- One readback per recently used uniform frame. Never tint a shared
    -- game image. Only keep a few poses per owner, including the dead frame.
    local cache,raw,ring,cursor
    function dressing.flush()
        cache,raw,ring,cursor=weak(),weak(),{},0
    end
    dressing.flush()
    function dressing.release(s) cache[s]=nil end
    local function bake(img,p,code,scale,w,h)
        if not raw[img] then
            local src=saved(readSprite,img)
            cursor=cursor%48+1
            if ring[cursor] then raw[ring[cursor]]=nil end
            ring[cursor],raw[img]=img,src
        end
        local data=raw[img]:clone()
        for z,n,k,j,t in code:gmatch("([1-6])([1-3])([1-3])(%d)([012345])") do
            paint(data,p,w,h,scale,tonumber(z),tonumber(n),tonumber(k),tonumber(j),tonumber(t))
        end
        local out=g.newImage(data)
        data:release()
        out:setFilter(img:getFilter())
        return out
    end
    function dressing.frame(img,d,state,demo)
        if not img or not (demo or dressing.visible(d)) then return img end
        local code=d.mudWounds
        if type(code)~="string" or #code>30 then return img end
        local w,h=img:getDimensions()
        if w<32 or h<32 or w>256 or h>256 then return img end
        local p=layout(state,w,h)
        local scale=(tonumber(options().blood_smears) or 100)*.01
        local a=cache[d]
        if not a or a.code~=code or a.scale~=scale then
            a={code=code,scale=scale,next=1};cache[d]=a
        end
        for i=1,#a do
            local row=a[i]
            if row.base==img and row.pose==p then return row.out end
        end
        local out=safe(bake,img,p,code,scale,w,h) or img
        a[a.next]={base=img,pose=p,out=out}
        a.next=a.next%6+1
        return out
    end
    function dressing.sleeve(s,frame,ax,ay)
        local a=cache[s]
        if not a then return end
        local src
        for _,row in ipairs(a) do
            if row.out==frame then src=raw[row.base];break end
        end
        if not src then return end
        local w,h=src:getDimensions()
        local r,g,b,count=0,0,0,0
        for j=max(0,floor(ay)-5),min(h-1,floor(ay)+5),2 do
            for i=max(0,floor(ax)-5),min(w-1,floor(ax)+5),2 do
                local red,green,blue,alpha=src:getPixel(i,j)
                if alpha>.8 and green>.13 and red<green*1.27 and blue>=green*.46 then
                    count=count+1
                    r,g,b=r+red,g+green,b+blue
                end
            end
        end
        if count>=3 then return r/count,g/count,b/count end
    end
    function dressing.show(s,frame)
        g.draw(frame,s.x,s.y,s.rotation or 0,.5,.5,frame:getWidth()/2,frame:getHeight()/2)
        return true
    end
end

-- Call the uniform calendar when available. Keep a standalone copy of
-- the map rules for users playing without RealUniform.
local climate
do
local monthEnds={30,61,92,122,153,183,214,245,273,304,334,365}
local months={jan=1,feb=2,mar=3,apr=4,may=5,jun=6,jul=7,aug=8,sep=9,oct=10,nov=11,dec=12}
-- The menu may advertise Xmas while a normal Classic battle is running.
-- Only the deployed event, or a map identified as Bastogne, is a winter map.
local function classicWinter(p)
    if p.gameType~=1 then return false end
    local mode=QM and QM.Mode
    local event=mode and mode.name and mode.name()
    if event=="event:xmas" or event=="event:christmas" then return true end
    if tonumber(p.mnb2SubGame)==99 then
        local name=tostring(rawget(_G,"specialEvent") or p.specialEvent or ""):lower()
        if name=="xmas" or name=="christmas" or name:find("bastogne",1,true) then return true end
    end
    return tostring(p.currentao or ""):lower():find("bastogne",1,true)~=nil
end
local function localSeason()
    local p=player or {}
    local gs=rawget(_G,"germanSide")
    local camp=p.gameType==0
    local step=tonumber(p.gainz) or 0
    if camp and QM and QM.Campaign and QM.Campaign.vanillaStep then
        step=QM.Campaign.vanillaStep(step) or step
    end
    local month=tonumber(p.month) or months[tostring(p.month):lower():sub(1,3)]
    local year=tonumber(p.year)
    if month and (month<1 or month>12) then month=nil end
    if year and year<=0 then year=nil end
    local war=camp and p.gsCampaign=="german" and type(p.gsWar)=="table" and p.gsWar
    if war and gs and gs.war and gs.war.date then
        local _,m,y=gs.war.date(tonumber(war.day) or 1)
        month,year=m,y
    elseif camp and not month then
        local day=tonumber(war and war.day or p.dayz)
        if not day or day<=0 then day=step end
        if day>0 then
            local n=(day+4)%365+1
            for i,limit in ipairs(monthEnds) do if n<=limit then month=(i+4)%12+1;break end end
            year=year or 1944+math.floor((day+4+151)/365)
        end
    end
    local name=tostring(p.season or ""):lower()
    local sky=tostring(p.qmSnow or ""):lower()
    local ardennes=camp and step>186 and step<216
    local bastogne=classicWinter(p)
    local snow=(bastogne and sky~="none" and p.qmSnow~=false) or sky=="full" or sky=="patchy" or p.qmSnow==true or
        (sky~="none" and p.qmSnow~=false and (tonumber(p.snowDay)==1 or p.snowDay==true or ardennes))
    -- Cold Day is condition 12 in both the game and QM. Snowfall can stop
    -- during a battle. Keep cold weather gear even on bare ground.
    local coldDay=false
    if not snow and type(checkBc)=="function" and p.gameState==0 then
        local ok,value=pcall(checkBc,12)
        coldDay=ok and (value==true or value==1)
    end
    local autumn=name=="fall" or name=="autumn"
    local explicit=autumn or name=="winter" or name=="summer" or name=="spring"
    local winter=bastogne or snow or coldDay or name=="winter" or (not explicit and
        (month==12 or month==1 or month==2 or ardennes))
    autumn=not winter and (autumn or (not explicit and month~=nil and month>=9 and month<=11))
    local late=year and (year>1944 or year==1944 and month and month>=9)
    return winter,autumn,late,snow,month,year
end
    local last,clock,kind
    local fields={"season","month","year","snowDay","qmSnow","mnb2SubGame","currentao","dayz","gainz","gameType","specialEvent"}
    local snapshot={}
    function climate(forGround)
        if not forGround and options().seasonal_decay==false then return 0 end
        local p=player or {}
        local now=elapsed()
        if p==last and now==clock and specialEvent==snapshot.event and (p.gsWar and p.gsWar.day)==snapshot.day then
            local same=true
            for _,field in ipairs(fields) do
                if p[field]~=snapshot[field] then same=false;break end
            end
            if same then return kind end
        end
        for _,field in ipairs(fields) do snapshot[field]=p[field] end
        snapshot.event,snapshot.day=specialEvent,p.gsWar and p.gsWar.day
        local winter,fall,_,_,month=(RealUniform and RealUniform.season or localSeason)()
        local name=tostring(p.season or ""):lower()
        local summer=name=="summer" or (name~="spring" and not fall and month and month>=6 and month<=8)
        kind=winter and 2 or summer and 1 or 0
        last,clock=p,now
        return kind
    end
end
-- Tiny curved ivory strokes. Only write pixels that passed the original
-- exposed-skin test. Attached to the source, they follow poses and splits.
local function infest(data,mask,w,dy,stage)
    local used={}
    local function mark(x,y,dx,dy2)
        local i=y*w+x
        local j=i+dy2*w+dx
        if not mask[i] or not mask[j] or used[i] or used[j] then return false end
        used[i],used[j]=true,true
        data:setPixel(x,y,.68,.55,.32,1)
        data:setPixel(x+dx,y+dy2,.91,.84,.58,1)
        local k=j+dx
        if mask[k] and not used[k] then
            used[k]=true;data:setPixel(x+2*dx,y+dy2,.84,.76,.53,1)
            local t=k+dx-dy2*w
            if not used[t] and mask[t] then
                used[t]=true;data:setPixel(x+3*dx,y,.64,.49,.28,1)
            end
        end
        return true
    end
    local count=({[4]=3,[5]=6,[6]=5,[7]=2})[stage]
    for n,v in ipairs({{43,21,7,7},{10,48,6,5},{83,38,6,5}}) do
        local left=n==1 and count or math.ceil(count*.5)
        for j=1,46 do
            local t=j*2.4+stage*1.8+n
            local x=v[1]+floor(cos(t)*(2+j%v[3]))
            local y=dy+v[2]+floor(sin(t)*(1+j%v[4]))
            if mark(x,y,j%2==1 and 1 or -1,j%3-1) then
                left=left-1;if left<=0 then break end
            end
        end
    end
end

local aged=weak()
local function ageFrame(img,stage,source,weather)
    local w,h=img:getDimensions()
    if w~=94 or h<116 or h>124 then return end
    local dy=h==124 and 5 or h-116
    local data=readSprite(img)
    local mask=source and readSprite(source) or data
    local bone=stage>=6 and bones()
    local swell={}
    local larvae=weather==1 and not source and stage>=4 and stage<=7 and {}
    data:mapPixel(function(x,row,r,gc,b,a)
        local y=row-dy
        if not skin(x,y,mask:getPixel(x,row)) then return r,gc,b,a end
        local n=love.math.noise(.27*x,.27*y)
        if larvae then larvae[row*w+x]=true end
        if bone and stage>=uncover(x,y,n) then
            local br,bg,bb=bone:getPixel(x,y)
            -- Tendons and shrunken tissue stay in irregular anchored
            -- clumps. Use a second noise field, independent of reveal time.
            local fleck=love.math.noise((x+19)*.74,(y+7)*.67)
            local patch=love.math.noise(.33*x+2,.34*y+16)
            local joint=(x>=36 and x<=46 and y>=18 and y<=29)
                or (x<=17 and x>=10 and y>=40) or (x>=76 and x<=83 and y>=35)
                or (y>=80 and x>=60)
            local tissue=patch*.72+fleck*.28
            if tissue>(joint and .50 or .71) and not source then
                local v=.15+.22*fleck+.065*n
                return v,v*(.27+.22*patch),v*.23,a
            end
            -- Ochre staining around pits, with brighter chipped edges.
            local wear=.58+.21*fleck+.16*n
            return br*wear,bg*wear*(.76+.2*patch),bb*wear*.73,a
        end
        if source then return r,gc,b,a end -- charred areas remain charred
        local l=r*.3+gc*.58+b*.12
        if weather==2 then
            -- Exposed fingers and cheek edges darken first. Bone reveal
            -- still uses the ordinary schedule above, even on frozen maps.
            local edge=(x<=12 or x>=82 or y<21) and .23 or 0
            local frost=min(1,max(0,(stage-1)*.31+edge+n*.55-.22))
            local v=l*(.86-.78*frost)+.022
            return v*(.96-.13*frost),v*(.98-.19*frost),v*1.08,a
        end
        if stage==1 then
            local v=.24+.77*l
            return v*1.02,v*.99,v*.88,a
        elseif stage==2 then
            local v=(.15+.15*n)*l
            return v*1.16,v*.82,v*.93,a
        elseif stage==3 then
            -- Swelling follows the exposed cheek and palms, tapering into
            -- untouched clothing. Only extend the edge into clear space.
            local cx,cy=x<25 and 10 or x>68 and 83 or 45,y<32 and 17 or x<25 and 48 or 38
            local bulge=max(0,1-((cx-x)^2+(cy-y)^2)/62)
            if y<55 and (x<=14 or x>=79 or x>=45 and y>=14 and y<=24) then
                local dx=x<=14 and -1 or 1
                for i=1,3 do
                    local xx,yy=x+dx*i,row+floor(i/2)
                    if xx<0 or xx>=w then break end
                    if select(4,mask:getPixel(xx,yy))<.01 then
                        swell[yy*w+xx]=max(swell[yy*w+xx] or 0,4-i)
                    end
                end
            end
            local v=.18*l+.1*n+.24*bulge
            return v*1.14,v*.72,v*.78,a
        end
        local grain=love.math.noise(1.46*x,y*1.37)
        local v=(.25+n*.50+grain*.17)*l*(1-min(.49,(stage-4)*.078))
        if grain+.57*n>.98 or n<.25 then
            return v*.78,v*.29,v*.19,a
        end
        return v*(.71+.26*grain),v*(.64+.34*n),v*.42,a
    end)
    for pos,v in pairs(swell) do
        local tone=.06+v*.066
        data:setPixel(pos%w,floor(pos/w),tone*1.13,tone*.70,tone*.76,1)
    end
    if larvae then infest(data,larvae,w,dy,stage) end
    if source then mask:release() end
    local out=g.newImage(data);data:release()
    return out
end
local function agedBody(d,k,material)
    local img=material or picture(d)
    if not img or k<=0 then return img end
    local stage=phase(k)
    if material and stage<6 then return img end
    local weather=not material and climate() or 0
    local cacheKey=stage+weather*16
    local cache=aged[img] or {};aged[img]=cache
    if cache[cacheKey]==nil then
        cache[cacheKey]=safe(saved,ageFrame,img,stage,material and picture(d),weather) or false
    end
    return cache[cacheKey] or img
end

-- Keep only two small supplemental marks. More hits instead take material
-- off the original sprite, with a separate cumulative threshold per body.
local impulse={["9mm"]=1.5,pistol=2,intermediate=3,heavy=6,cannon=12}
local markSize={["9mm"]=1.05,pistol=1.25,intermediate=1.5,heavy=2.15,cannon=2.35}
local sideOf={[5]=12,[6]=13,[7]=12,[8]=13,[16]=12,[17]=13,[18]=10,[19]=11}
local tear={[10]=18,[11]=19,[12]=16,[13]=17}
local stages={"sever","sever2","sever3"}
local function detach(d,gun)
    if d.sever3 or not (d.shot or d.burn) then return end
    local used={}
    if d.style then used[sideOf[d.style] or d.style]=true end
    for j,field in ipairs(stages) do
        local prior=d[field]
        if prior then
            used[sideOf[prior] or prior]=true
        else
            -- Never choose the limb the first shot has already removed.
            for offset=0,3 do
                local n=10+(d.seed+d.hits+offset)%4
                if not used[n] then
                    d[field]=(gun=="cannon" or j==3) and n or tear[n]
                    return
                end
            end
        end
    end
end
-- A casualty crawls on his back, head first. The saved decal and game's
-- own corpse stay at the impact point. Offset only the visible body and
-- its repeat-hit centre. Detached pieces and spatter stay on the ground.
local function struggle(d,now)
    if not d.motion then return 0 end
    local age=d.stopped or now or (d.born and elapsed()-d.born) or 0
    if d.sequence then
        local t=(age-.12)/d.hold
        local one=d.motion=="armL" or d.motion=="armR" or d.motion=="handL" or d.motion=="handR"
        local travel=d.stationary and 0 or t<.12 and 0 or one and 7 or t<.36 and 8 or t<.58 and 16 or 24
        if d.pronePull then
            local step=floor(max(0,min(age,d.hold*.78)-1.2)/.38)
            local count=floor(step/24)*6+floor((min(18,step%24)+2)/3)
            travel=min(128,count*7)
        end
        if d.interrupted or d.hits or d.sever or t<0 or t>=1 then return travel end
        local beat=(age+.07)%3.8
        local left=d.look and (age%4.9>=1.1 and age%4.9<2.6 and t<.91)
        local pose=beat<.72 and 1 or beat<1.45 and 2 or 3
        if t>.74 or d.stationary then pose=3 end
        if one then pose=t<.07 and 1 or 2 end
        if d.motion=="chest" and t<.88 and beat>2.1 then pose=4 end
        return travel,pose,left
    end

    local t=(age-.12)/((d.hold or 3)+1)
    local one=d.motion=="armL" or d.motion=="armR" or d.motion=="handL" or d.motion=="handR"
    local travel=t<.19 and 0 or one and 7 or t<.51 and 8 or t<.78 and 16 or 24
    if d.interrupted or d.hits or d.sever or t<0 or t>=1 then return travel end
    -- Plant the elbow, pull the body toward the planted hand, release.
    local pose=t<.19 and 1 or t<.36 and 2 or t<.51 and 1 or t<.65 and 2 or t<.78 and 1 or 3
    if one then pose=t<.19 and 1 or 2 end
    local left=d.look and ((t>=.24 and t<.54) or (t>=.78 and t<.91))
    local spit=d.spit and t>=.28 and t<.49 and (t<.33 and 1 or t<.40 and 2 or 3)
    return travel,pose,left,spit
end
-- Geometry is captured once per casualty. Saved bounds are relative to
-- the decal so a scrolling map or loading a save cannot move the wall.
local cover={}
do
    local abs=math.abs
    local function kind(s)
        local v=norm(s)
        if v:find("destroy") or v:find("ditch") or v:find("ruin") then return end
        if v:find("trench") or v:find("graben") then return "trench" end
        if v:find("sandbag") or v:find("barricade") or v:find("barrelwall") or v=="oldwall" or v=="achwall" or v=="wall" then return "wall" end
        if v:find("entanglement") or v=="wire" or v:find("barbwire") or v:find("barbedwire") then return "wire" end
    end
    local function rect(x,y,w,h)
        return {x=x,y=y,r=x+w,b=y+h}
    end
    local function inside(t,x,y)
        return x>=t.x and y>=t.y and x<=t.r and y<=t.b
    end
    local function linked(a,b)
        return a.x<=b.r+1 and b.x<=a.r+1 and a.y<=b.b+1 and b.y<=a.b+1
    end
    local function record(d,angle,dist)
        d.cFace=angle
        d.cX,d.cY=-sin(angle)*dist,cos(angle)*dist
    end
    local function trench(d,a,all,x,y)
        local strip={a}
        for _,r in ipairs(strip) do
            for _,z in ipairs(all) do
                if not z.joined and z~=a and linked(z,r) and #strip<16 then
                    strip[#strip+1]=z;z.joined=true
                end
            end
        end
        local floorPlan={}
        for _,t in ipairs(strip) do
            floorPlan[#floorPlan+1]=string.format("%.2f,%.2f,%.2f,%.2f",t.x-x,t.y-y,t.r-x,t.b-y)
        end
        d.cFloor=table.concat(floorPlan,"|")
        local tall=(a.b-a.y)>=(a.r-a.x)
        local near,far,start,stop,u,v=a.x,a.r,a.y,a.b,x,y
        if not tall then near,far,start,stop,u,v=a.y,a.b,a.x,a.r,y,x end
        local sign=u<=(near+far)/2 and 1 or -1
        local width=far-near
        local flat=width<33 or (d.seed%4==0 and stop-start>66) or min(u-near,far-u)>32
        local across=math.min(width*.5,17.5)
        local to=(sign==1 and near+across or far-across)
        local reach=flat and 29 or 18
        local along=stop-start<2*reach and (start+stop)/2 or min(stop-reach,max(start+reach,v))
        -- An interior join has no end wall. Keep the body near the hit.
        for _,z in ipairs(strip) do
            if z~=a and inside(z,x+(tall and 0 or v-along),y+(tall and v-along or 0)) then along=v end
        end
        if flat then
            to=max(near+min(18,width*.5),min(far-min(18,width*.5),u))
            d.cFace=(tall and 0 or pi*.5)+(d.seed%3==0 and pi or 0)
            d.cPose=3
        else
            d.cFace=tall and -sign*pi*.5 or (sign==1 and 0 or pi)
            d.cPose=1+d.seed%2
        end
        d.cX,d.cY=tall and to-u or along-v,tall and along-v or to-u
        d.cWidth=width
        d.cKind="trench"
    end

    -- Named ground entries, QM ground rectangles joined to their object
    -- by cheeseID, and MnB's unlabelled dirt strips beside an obstacle.
    -- The game's floors use upper-left coordinates. Prefer a floor with
    -- the matching building id. Boxcars, trucks and tents also use wood.
    local function room(x,y)
        local blocked,byId={},{}
        for _,b in ipairs(player.buildings or {}) do
            local id=b.cheeseID
            local name=norm(b.name or b.tag)
            if id and id~=0 then
                byId[id]=name
                if name=="boxcar" or name=="tent" or name=="camnet" or name=="truck" or b.destroyed==1 or b.destroyed==true then blocked[id]=true end
            end
        end
        local best,dist
        local function test(l,t,w,h,insideOnly)
            if not l or not t or not w or not h or w<35 or h<35 then return end
            local r,b=l+w,t+h
            local inner=x>=l and x<=r and y>=t and y<=b
            if not inner and (insideOnly or x<l-13 or x>r+13 or y<t-13 or y>b+13) then return end
            local function edge(v,u,low,high,a,vertical)
                if v<0 or v>(inner and 19 or 13) or u<low or u>high or dist and dist<=v then return end
                local side=min(18,(high-low)*.5)
                local adjust=max(low+side,min(high-side,u))-u
                local gap=16-v
                best={face=a,dx=-sin(a)*gap+(vertical and 0 or adjust),dy=cos(a)*gap+(vertical and adjust or 0)}
                if inner then best.plan=string.format("%.2f,%.2f,%.2f,%.2f",l-x,t-y,r-x,b-y) end
                dist=v
            end
            local side=inner and 1 or -1
            edge((x-l)*side,y,t,b,-side*pi/2,true);edge((r-x)*side,y,t,b,side*pi/2,true)
            edge((y-t)*side,x,l,r,inner and 0 or pi,false);edge((b-y)*side,x,l,r,inner and pi or 0,false)
        end
        local function house(n) return n:find("house") or n:find("farmstead") or n=="church" or n=="workshop" or n=="cityblock" end
        local floors={}
        for _,z in ipairs(player.groundType or {}) do
            local n,c,id=norm(z.name),tonumber(z.cover) or 0,z.cheeseID
            if not blocked[id] and (n=="wood" and c>=40 or n=="concrete" and c>40 and c<75 or house(n)
                or (z.roofed==1 or z.roofed==true) and house(byId[id] or "")) then
                if id then floors[id]=true end
                test(z.x,z.y,z.width,z.length or z.height)
            end
        end
        for _,b in ipairs(player.buildings or {}) do
            if not floors[b.cheeseID] and not blocked[b.cheeseID] and house(norm(b.name or b.tag)) and b.destroyed~=1 and not (b.destroyed==true) then
                local w,h=tonumber(b.width),tonumber(b.length or b.height)
                if b.x and b.y and w and h then test(b.x-w/2,b.y-h/2,w,h) end
            end
        end
        return best
    end
    function cover.bind(d,x,y,settled)
        if options().cover_poses==false or d.trackOnly or not player or not valid(x,y) then return end
        local refs,props,zones={}, {}, {}
        local function objects(list,decals)
            for _,obj in ipairs(list or {}) do
                local ox,oy=obj.x,obj.y
                if type(ox)=="number" and type(oy)=="number" and abs(ox-x)<155 and
                   (abs(oy-y)<190 or obj.name=="superTrench" or obj.name=="oldWall") then
                    local name=norm(obj.name)
                    local k=kind(obj.qmObject or name)
                    if k and not name:find("destroy") and not name:find("ruin") and obj.destroyed~=true and obj.destroyed~=1
                        and (not decals or k=="trench" or k=="wire") then
                        local entry={o=obj,k=k,big=name=="supertrench",x=ox,y=oy}
                        if obj.cheeseID and obj.cheeseID~=0 then refs[obj.cheeseID]=entry end
                        props[#props+1]=entry
                    end
                end
            end
        end
        objects(player.placeables)
        objects(player.deco,true)
        local chosen,wall,wire
        for _,z in ipairs(player.groundType or {}) do
            local xx,yy,w,h=tonumber(z.x),tonumber(z.y),tonumber(z.width),tonumber(z.length or z.height)
            if xx and yy and w and h and w>0 and h>0 and xx<x+72 and yy<y+72 and xx+w>x-72 and yy+h>y-72
                and (tonumber(z.radius) or 0)==0 and z.roofed~=true and z.roofed~=1 then
                local ref=refs[z.cheeseID]
                local k=kind(z.name) or (ref and ref.k)
                local mid=tonumber(z.midpoint) or 0
                local c=tonumber(z.cover) or 0
                if not k and (z.name==nil or z.name=="" or z.name=="dirt" or z.name=="ground") then
                    if mid>1 and c>=40 then k="wall"
                    elseif mid==0 and c>0 and min(w,h)>=20 and min(w,h)<=90 then
                        for _,p in ipairs(props) do
                            if p.k=="trench" and (p.big or (p.x>=xx-15 and p.x<=xx+w+15 and p.y>=yy-15 and p.y<=yy+h+15)) then
                                k="trench";ref=p;break
                            end
                        end
                        if not k and c==76 and (min(w,h)==40 or min(w,h)==65) then k="trench" end
                    end
                end
                if k then
                    if ref then ref.zoned=true end
                    local a=rect(xx,yy,w,h)
                    if k=="trench" then
                        zones[#zones+1]=a
                        if inside(a,x,y) and not chosen then chosen=a end
                    elseif inside(a,x,y) then
                        local vertical=h>=w
                        local u=vertical and x or y
                        local edge=vertical and xx or yy
                        local span=vertical and w or h
                        local center=ref and (vertical and ref.x or ref.y) or edge+span/2
                        if mid>1 and (vertical or not ref and mid>=yy-50 and mid<=yy+h+50) then center=mid end
                        local dist=abs(u-center)
                        local s=(u<center and -1 or 1)
                        local angle=vertical and -s*pi*.5 or (s==1 and 0 or pi)
                        if k=="wire" then
                            wire={angle=angle,dist=dist}
                        elseif dist<=46 and (not wall or dist<wall.dist) then
                            local gap=center>=edge+span and center-edge-span or center<=edge and edge-center or 0
                            wall={angle=angle,dist=dist,lip=max(6,min(40,gap>0 and gap or 9))}
                        end
                    end
                end
            end
        end
        for _,p in ipairs(props) do
            if not p.zoned and not p.big then
                local o=p.o
                local a=tonumber(o.rotation) or 0
                if p.k=="wire" and norm(o.qmObject or o.name):find("barb") then a=a-pi*.5 end
                local dx,dy=x-p.x,y-p.y
                local u=cos(a)*dx+sin(a)*dy
                local v=cos(a)*dy-sin(a)*dx
                local face=a+(u<0 and pi*.5 or -pi*.5)
                if p.k=="wire" and abs(u)<=16 and abs(v)<=60 then wire=wire or {angle=face,dist=abs(u)}
                elseif p.k=="wall" and abs(u)<=34 and abs(v)<=55 and not wall then wall={angle=face,dist=abs(u),lip=9}
                elseif p.k=="trench" and abs(a)<.01 and abs(u)<=20 and abs(v)<=100 then
                    local t=rect(p.x-20,p.y-100,40,200)
                    zones[#zones+1]=t;chosen=chosen or t
                end
            end
        end
        local house=not (wire or chosen) and room(x,y)
        if house then
            d.cKind,d.cPose="wall",1+d.seed%2
            d.cX,d.cY,d.cFace,d.cFloor=house.dx,house.dy,house.face,house.plan
        elseif wire then
            d.cKind,d.cPose="wire",4+d.seed%3
            record(d,wire.angle,5-wire.dist)
        elseif chosen then trench(d,chosen,zones,x,y)
        elseif wall then
            d.cKind,d.cPose="wall",1+d.seed%2
            record(d,wall.angle,wall.lip+16-wall.dist)
        end
        if d.cKind then d.cSettled=settled or nil end
    end

    function cover.on(d)
        return d and d.cKind and (d.cDemo or options().cover_poses~=false)
    end
    function cover.center(d)
        return d.x+d.cX,d.y+d.cY
    end
end

local function visibleCenter(d)
    if cover.on(d) then return cover.center(d) end
    if not d.motion then return d.x,d.y end
    local offset=struggle(d)*(tonumber(d.size) or 5.1)/10
    return d.x+sin(d.rotation or 0)*offset,d.y-cos(d.rotation or 0)*offset
end

-- A single mark owns the body, its detached pieces, wounds and blood.
-- Replace that draw pass atomically. Never clear a radius of other debris.
local graves={}
do
    local jobs,tiles={},{}
    local nextScan,nextSound,world=0,0,nil
    local function enabled() return options().burial~=false end
    function graves.covered(d) return d and d.buried and enabled() end
    function graves.link(d,b)
        if not d or not b then return end
        if not d.mudBodyNo then
            player.mudBurialId=(tonumber(player.mudBurialId) or 0)+1
            d.mudBodyNo=player.mudBurialId
        end
        b.mudBodyNo=d.mudBodyNo
        fx.link(d)
    end
    function graves.reset()
        jobs,world,nextScan,nextSound={},nil,0,0
    end
    local function dig(d)
        if player.option_volume==0 or player.option_volume==false or elapsed()<nextSound then return end
        local x,y=d.x-(player.screenx or 0),d.y-(player.screeny or 0)
        local w,h=g.getDimensions()
        if x< -50 or y< -50 or x>w+50 or y>h+50 then return end
        nextSound=elapsed()+.8
        -- The game's Pionier.dig uses buildSound. Never restart its source.
        local src=rawget(_G,"buildSound")
        if src and src.clone then
            local copy=src:clone()
            copy:setLooping(false);copy:setVolume(.48*min(1,copy:getVolume()));copy:play()
        elseif QM.Sounds and QM.Sounds.play then QM.Sounds.play("buildSound",.38) end
    end
    local function idle(s)
        return s and (s.faction=="allied" or s.faction=="axis") and valid(s.x,s.y)
            and s.dead~=1 and s.dead~=true and (tonumber(s.health) or 0)>10
            and (s.state=="idle" or s.state=="stand") and (s.aim or 0)==0
            and (s.onFire or 0)==0 and (s.pinned or 0)==0
            and (tonumber(s.targetPointer) or 0)<=0 and s.spec~="crew"
    end
    local function distance(s,d)
        local x,y=visibleCenter(d)
        return (x-s.x)^2+(y-s.y)^2
    end
    function graves.cancel(s) jobs[s]=nil end
    function graves.update()
        if world~=player or not enabled() then
            if world or next(jobs) then graves.reset() end
            if not enabled() then return end
            world=player
        end
        local now=elapsed()
        local reach=56
        -- Check ongoing watches every tick, including a short interruption.
        for s,j in pairs(jobs) do
            if not idle(s) or s.id~=j.id or s.faction~=j.d.mudFaction or
               (s.x-j.x)^2+(s.y-j.y)^2>4 or distance(s,j.d)>reach^2 then jobs[s]=nil end
        end
        if now<nextScan then return end
        nextScan=now+((tonumber(options().render_budget) or 2)==1 and .65 or .25)
        local seconds=max(45,tonumber(options().burial_time) or 45)
        local cells,present,taken,people={},{},{},{}
        for _,d in ipairs(player.qmDeco or {}) do
            if d.name==key and not d.buried and d.mudFaction and valid(d.x,d.y) and not fx.moving(d) then
                local x,y=visibleCenter(d)
                local c=floor(x/reach)+floor(y/reach)*65536
                local list=cells[c] or {};cells[c]=list;list[#list+1]=d;present[d]=true
            end
        end
        for _,s in ipairs(player.deployedTroops or {}) do people[s]=true end
        for s,j in pairs(jobs) do
            if not present[j.d] or not people[s] then jobs[s]=nil
            else
                taken[j.d]=true
                if now-j.start>=seconds then
                    j.d.buried=true
                    jobs[s]=nil
                    safe(dig,j.d)
                end
            end
        end
        for _,s in ipairs(player.deployedTroops or {}) do
            if not jobs[s] and idle(s) then
                local cell=floor(s.x/reach)+floor(s.y/reach)*65536
                local best,r=nil,reach^2
                for y=-1,1 do for x=-1,1 do
                    local list=cells[cell+x+y*65536]
                    if list then for _,d in ipairs(list) do
                        if not taken[d] and d.mudFaction==s.faction then
                            local rr=distance(s,d)
                            if rr<=r then best,r=d,rr end
                        end
                    end end
                end end
                if best then
                    jobs[s]={d=best,id=s.id,x=s.x,y=s.y,start=now}
                    taken[best]=true
                end
            end
        end
    end
    -- Relief only. The ground underneath supplies all the colour and texture,
    -- including seams, shadows, roads, snow and custom terrain packs.
    local function mound(seed,snow)
        local c=g.newCanvas(144,198)
        g.setCanvas(c);g.origin();g.setScissor();g.setShader();g.setStencilTest();g.clear(0,0,0,0)
        g.setBlendMode("alpha");g.translate(72,99);g.scale(2)
        local rng=love.math.newRandomGenerator(seed+6541)
        local function rand() return rng:random() end
        local function tint(n)
            if n<0 then g.setColor(.024,.03,snow and .12 or .02,-n)
            else g.setColor(1,1,snow and 1 or .83,n) end
        end
        local function span(x,y,r,k)
            tint(k);g.rectangle("fill",x,y,r,1)
        end
        for y=-36,36 do
            local v=y/37
            local r=(18+.8*sin(.51*y+seed)+rand())*math.sqrt(1-v^6)
            local bend=.8*sin(.25*y+seed)
            local left,right=bend-r,bend+r
            span(left+2,y+2,r*2+1,-.10)
            span(left-1,y,r*2+2,-.09)
            span(left+.3,y,1+r*.23,.16)
            span(left+1+r*.23,y,r*.83,.112)
            span(left+1+r*1.06,y,.58*r,.058)
            span(right-2,y,2+rand()*1.4,-.15)
            if y< -31 then span(left,y,r*1.8,.10) end
            if y>31 then span(left+2,y,r*2,-.08) end
        end
        for i=1,275 do
            local a=rand()*2*pi
            local x,y
            if i<130 then
                y=rand()*66-33;x=(rand()*2-1)*16
            else
                local s=1+rand()*.24
                x=sin(a)*19*s;y=cos(a)*36*s
            end
            local r=.44+rand()*1.7
            tint(-(.08+rand()*.2));g.ellipse("fill",x+.46,y+.76,r,r*.66,6)
            tint(.05+rand()*.12);g.ellipse("fill",x,y,r*.9,r*.49,6)
        end
        g.setCanvas()
        return c
    end

    function graves.draw(d)
        local snow=climate(true)==2
        local seed=(tonumber(d.seed) or 0)%7
        local n=seed+(snow and 7 or 0)
        if not tiles[n] then tiles[n]=saved(mound,seed,snow) end
        local x,y=visibleCenter(d)
        g.setBlendMode("alpha","premultiplied")
        g.setColor(1,1,1,1);g.draw(tiles[n],x,y,d.rotation or 0,.5,.5,72,99)
    end
end

-- All grids, atlases and moving drops are battle-local. Only scalar wound
-- and decay fields belong to the save. No writes to another mod's lists.
do
-- One snowfall clock per battlefield. Each body remembers the storm time
-- at its creation, so scrolling away and saving never stop accumulation.
function fx.burnEnd(d)
    return (tonumber(options().burn_seconds) or 16)*(.82+((d.seed or 0)%37)*.01)
end
function fx.flameTime(d)
    return (d.interrupted or d.sever) and 0 or fx.burnEnd(d)+1.6
end
function fx.weather(dt)
    local p=player
    if not p or (tonumber(options().snow_seconds) or 0)<=0 then return end
    local falling=p.snowing
    if falling==nil then
        falling=p.snowDay
        if p.qmSnow=="full" or p.qmSnow=="patchy" or p.qmSnow==true then
            falling=falling==nil or falling==1 or falling==true
        elseif falling==1 or falling==true then
            local step=tonumber(p.gainz)
            if step and p.gameType==0 and (step<=186 or step>=216) and type(checkBc)=="function" then
                local ok,cold=pcall(checkBc,12)
                if ok and cold~=true and cold~=1 then falling=false end
            end
        end
    end
    if falling~=1 and falling~=true then return end
    if p.qmSnow=="none" or p.qmSnow==false then return end
    p.mudSnowClock=(p.mudSnowClock or 0)+dt
end
function fx.snowStep(d)
    local duration=tonumber(options().snow_seconds) or 0
    if duration<=0 or not player or not player.mudSnowClock or d.trackOnly or d.buried or d.cKind=="house" then return 0 end
    local start=d.mudSnowStart or 0
    return min(12,max(0,floor((player.mudSnowClock-start)*12/duration)))
end
function fx.hot(d,age)
    return d.burn and age+(d.fireAge or 0)<fx.flameTime(d)+(tonumber(options().smoulder_seconds) or 60)
end
function fx.smoulder(d,t)
    local secs=tonumber(options().smoulder_seconds) or 60
    t=t-fx.flameTime(d)
    if t<0 or t>=secs then return end
    local pic=rawget(_G,"craterSmoke") or rawget(_G,"smokePic") or rawget(_G,"smoke1")
    if type(pic)~="userdata" or not pic.getWidth then pic=nil end
    g.push("all");g.translate(d.x,d.y);t=floor(t*7)/7
    for i=1,4 do
        local n=d.seed+i*17
        local u=(t*.28+i*.25+n*.013)%1
        local x=sin(n)*7+u*11+sin(5*u+n)*u*5
        local y=cos(n)*4-36*u
        local r=3+u*8
        local a=.27*(1-u)*min(1,(secs-t)*.18)
        if pic then
            g.setColor(.29,.28,.26,a*1.8)
            g.draw(pic,x,y,n,r*2/pic:getWidth(),r*2/pic:getHeight(),pic:getWidth()/2,pic:getHeight()/2)
        else
            for j=1,3 do g.setColor(.18,.17,.15,a*.42);g.circle("fill",x,y,r*j/3) end
        end
    end
    g.pop()
end

    local grid,byID,list,tail,count,stamp
    local stride=65536
    local function cell(x,y) return floor(x/128)+stride*floor(y/128) end
    local function add(d)
        if d.name~=key or not valid(d.x,d.y) then return end
        local i=cell(d.x,d.y)
        local bin=grid[i] or {};grid[i]=bin
        bin[#bin+1]=d
        if d.born and (d.hold or d.burn) then bin.untilTime=max(bin.untilTime or 0,d.born+(d.burn and fx.burnEnd(d)-(d.fireAge or 0) or d.hold or 4)+.2) end
        if d.mudBodyNo then byID[d.mudBodyNo]=d end
    end
    function fx.indexReset()
        grid,byID,list,tail,count,stamp={}, {},nil,nil,0,0
    end
    fx.indexReset()
    function fx.syncIndex()
        local a=player and player.qmDeco
        if not a then return end
        local n=#a
        if a~=list or count>n or tail~=a[count] or clock>=stamp then
            fx.indexReset();list=a;stamp=clock+2
        end
        for i=count+1,n do add(a[i]) end
        count,tail=n,a[n]
    end
    function fx.eachTread(x,y,fn,...)
        fx.syncIndex()
        local n=cell(x,y)
        for i=-1,1 do for j=-1,1 do
            local row=grid[n+i+j*stride]
            if row then for _,d in ipairs(row) do fn(d,...) end end
        end end
    end
    function fx.lookup(id)
        fx.syncIndex()
        return byID[id]
    end
    function fx.link(d)
        if d.mudBodyNo then byID[d.mudBodyNo]=d end
    end
    -- A reaction can be stopped without adding repeat wounds. Preserve
    -- its travel time so the hitbox and the settled figure stay together.
    function fx.moving(d)
        if not d or d.interrupted or d.hits or d.sever or d.buried or not d.born then return false end
        local duration=d.burn and fx.burnEnd(d)-(d.fireAge or 0) or d.hold and d.hold+.12
        return duration and elapsed()-d.born<duration
    end
    function fx.halt(d)
        if not fx.moving(d) then return end
        d.interrupted=true
        d.stopped=max(0,elapsed()-d.born)
        if d.pronePull and not cover.on(d) and d.stopped>=1.2 and d.stopped<d.hold*.78 and
            (tonumber(options().fallen_poses) or 1)==1 then d.rest=4+d.seed%2 end
        if cover.on(d) then cover.invalidate(d) end
    end
    -- Clip the finite shot segment in the figure's local coordinates.
    -- Stop every active reaction crossed, independent of the original
    -- nearest-body surface damage rule. Never reroll a shot or change HP.
    local function touches(d,cx,cy,x,y,dx,dy)
        local a=cover.on(d) and d.cFace or d.rotation or 0
        local c,s=cos(a),sin(a)
        local u,v=(x-cx)*c+(y-cy)*s,(y-cy)*c-(x-cx)*s
        local du,dv=dx*c+dy*s,dy*c-dx*s
        local w,h=10,cover.on(d) and 17 or 26
        local lo,hi=0,1
        if math.abs(du)<.00001 then
            if math.abs(u)>w then return false end
        else
            local l,r=(-w-u)/du,(w-u)/du
            lo,hi=max(lo,min(l,r)),min(hi,max(l,r))
        end
        if math.abs(dv)<.00001 then
            if math.abs(v)>h then return false end
        else
            local l,r=(-h-v)/dv,(h-v)/dv
            lo,hi=max(lo,min(l,r)),min(hi,max(l,r))
        end
        return lo<=hi
    end
    local radii={faust=50,panzerfaust=50,panzerschreck=50,shrek=50,bazooka=50,
        mine=75,frag=75,grenade=75,atgrenade=25,riflegrenade=25,arty=75,artillery=75,
        hvy=25,heavymortar=25,mortar=25,bomb=100,flak=10,strafe=10}
    local shocks={}
    -- All pressure effects apply to visual records. Never damage actors or
    -- change the game's kill attribution. Prefer the nearest intact limb.
    local handled=weak()
    function fx.clearShock() shocks,handled={},weak() end
    local function enabled()
        local o=options()
        return o.partial_blasts~=false and o.blasts~=false and o.repeat_hits~=false
    end
    local function shielded(d,q)
        if not cover.on(d) or d.cKind=="wire" then return false end
        if d.cFloor then
            local x,y=q.x-d.x,q.y-d.y
            for l,t,r,b in d.cFloor:gmatch("([%d%.%-]+),([%d%.%-]+),([%d%.%-]+),([%d%.%-]+)") do
                if x>=tonumber(l) and x<=tonumber(r) and y>=tonumber(t) and y<=tonumber(b) then return false end
            end
            return true
        end
        local x,y=cover.center(d)
        return (q.y-y)*cos(d.cFace)-(q.x-x)*sin(d.cFace)<-14
    end
    local joints={{10,-6,15},{11,6,15},{12,-15,-9},{13,15,-9}}
    local function cut(d,q,x,y,force,second)
        local angle=cover.on(d) and d.cFace or d.rotation or 0
        local u=(q.x-x)*cos(angle)+(q.y-y)*sin(angle)
        local v=(q.y-y)*cos(angle)-(q.x-x)*sin(angle)
        local style=d.style
        local one,two=d.sever,d.sever2
        local id,best
        for _,p in ipairs(joints) do
            local n=p[1]
            if n~=(sideOf[style] or style) and n~=(sideOf[one] or one) and n~=(sideOf[two] or two) then
                local dist=(p[2]-u)^2+(p[3]-v)^2
                if not best or dist<best then best,id=dist,n end
            end
        end
        if not id then return end
        local field=not one and "sever" or not two and "sever2" or "sever3"
        local styleID=(force>.57 and not second) and id or tear[id]
        local a=math.atan2(y-q.y,x-q.x)-angle
        if x==q.x and y==q.y then a=d.seed*.37 end
        d[field],d[field.."At"]=styleID,elapsed()
        d[field.."Dir"],d[field.."Throw"]=a+(second and .48 or -.23),.48+force*.87
        d.lastAngle=a
        return styleID
    end
    function fx.partial(d,q,x,y,force,forced)
        if not enabled() or not d or d.trackOnly or d.buried or d.sever3 or d.press or graves.covered(d)
           or d.style and (d.style<4 or d.style==20) or handled[d]==q then return end
        handled[d]=q
        if shielded(d,q) then force=force*.32 end
        local roll=((d.seed or 0)*31+floor(q.x)*19+floor(q.y)*17+(d.hits or 0)*47)%100
        if force<=0 or not forced and roll>=force*119 then return end
        if not picture(d) then return end
        local moving=fx.moving(d)
        fx.halt(d)
        local n=cut(d,q,x,y,force)
        if not n then return end
        if not d.burn then d.shot=d.shot or "cannon" end
        d.zone,d.angle=d.zone or 1,d.angle or math.atan2(y-q.y,x-q.x)
        d.hits,d.mudTear=(d.hits or 0)+1,elapsed()
        d.hole1,d.hole2=nil,nil
        if q.strong and force>.74 and not d.sever3 and roll<58 then cut(d,q,x,y,force,true) end
        if cover.on(d) then cover.invalidate(d) end
        safe(fx.fatal,d,n,true)
        if moving and fx.tearCry then safe(fx.tearCry,d,n) end
        return true
    end
    local function pressure(q,dist)
        return max(0,1-dist/q.r)*(q.heavy and 1.37 or q.strong and 1.19 or .99)
    end
    function fx.nearShock(x,y)
        local best,force,range=nil,0
        for i=#shocks,1,-1 do
            local q=shocks[i]
            if clock-q.time>.36 then break end
            local dist=math.sqrt((x-q.x)^2+(y-q.y)^2)
            local p=pressure(q,dist)
            if p>force then best,force,range=q,p,dist end
        end
        return best,force,range
    end
    function fx.alreadyHit(d)
        local q=d and handled[d]
        return q and clock-q.time<=.36 and d.sever
    end
    -- A fresh death on the edge of a blast can also come through gib().
    -- Keep direct hits on the existing full-destruction path.
    function fx.edgeKill(s,d)
        if not enabled() then return end
        local q,strength,distance=fx.nearShock(s.x,s.y)
        if not q or distance<min(24,q.r*.34) then return end
        d.style=nil
        d.rotation=tonumber(s.rotation) or 0
        d.shot,d.zone,d.angle="cannon",1,math.atan2(s.y-q.y,s.x-q.x)
        d.interrupted=true
        cut(d,q,s.x,s.y,strength)
    end

    function fx.shock(tag,x,y,e)
        if not valid(x,y) then return end
        e=e or (QM.Explosions and QM.Explosions.defs and QM.Explosions.defs[tag]) or {}
        local id=norm(e.tag or tag):gsub("explosion$","")
        local r=tonumber(e.blastRadius) or radii[id] or 0
        if r<=0 then return end
        -- Native creation, QM's notification and the animation list
        -- can all report the same shell. Coalesce them even in a salvo.
        for i=#shocks,1,-1 do
            local last=shocks[i]
            if clock-last.time>.08 then break end
            if last.x==x and last.y==y and (last.id==id or last.r==r) then return end
        end
        local heavy=id=="arty" or id=="artillery" or id=="bomb" or id=="hvy" or id=="heavymortar"
        local strong=heavy or id:find("faust") or id=="bazooka" or id=="shrek" or id=="panzerschreck"
            or (tonumber(e.atDamage) or 0)>=300
        local q={x=x,y=y,time=clock,r=r,strong=strong,heavy=heavy,id=id}
        shocks[#shocks+1]=q
        if #shocks>24 then table.remove(shocks,1) end
        if not player or not player.qmDeco or #player.qmDeco==0 then return end
        fx.syncIndex()
        local span=math.ceil((r+88)/128)
        local center=cell(x,y)
        local function check(d)
            if d.trackOnly or d.buried or d.press or not valid(d.x,d.y) then return end
            local u,v=visibleCenter(d)
            local r2=(u-x)^2+(v-y)^2
            if r2>r*r then return end
            if not fx.partial(d,q,u,v,pressure(q,math.sqrt(r2))) then fx.halt(d) end
        end
        if span>8 then
            for _,d in ipairs(player.qmDeco) do if d.name==key then check(d) end end
            return
        end
        for i=-span,span do for j=-span,span do
            local row=grid[center+i+j*stride]
            if row then for _,d in ipairs(row) do check(d) end end
        end end
    end
    function fx.launch(fields,x,y,s)
        local power,bias=1,nil
        for i=#shocks,1,-1 do
            local q=shocks[i]
            if clock-q.time>.36 then break end
            local dx,dy=x-q.x,y-q.y
            local dist=math.sqrt(dx*dx+dy*dy)
            if dist<=q.r then
                if q.heavy and dist<=min(24,q.r*.34) and options().trauma~=false then fields.style=20 end
                local value=1+(q.strong and .65 or .36)*(1-dist/q.r)
                if value>power then
                    power=value
                    bias=dist>1 and math.atan2(dy,dx) or nil
                end
            end
        end
        fields.kick,fields.away=power,bias
    end

    -- Use the same narrow-phase distance and frontmost test as before.
    -- Sample a cell-width at a time with a halo for animated body offsets.
    local visited=weak()
    local seq=0
    function fx.ray(x,y,dx,dy,len,onlyStop,skip)
        fx.syncIndex()
        seq=seq+1
        local near,best=1.01
        local steps=max(1,math.ceil(max(math.abs(dx),math.abs(dy))/112))
        local prev
        for j=0,steps do
            local c=cell(x+dx*j/steps,y+dy*j/steps)
            if c~=prev then
                prev=c
                for ix=-1,1 do for iy=-1,1 do
                    local row=grid[c+ix+iy*stride]
                    if row and visited[row]~=seq and (not onlyStop or (row.untilTime or 0)>=elapsed()) then
                        visited[row]=seq
                        for _,d in ipairs(row) do
                            if not d.trackOnly and not graves.covered(d) and (skip~=d or not d.born or elapsed()-d.born>.03) then
                                local cx,cy=visibleCenter(d)
                                if fx.moving(d) and touches(d,cx,cy,x,y,dx,dy) then fx.halt(d) end
                                local u,v=cx-x,cy-y
                                local along=(u*dx+v*dy)/len
                                if along>0 and along<=1 and along<near and (u*dy-v*dx)^2<=len*64 then
                                    best,near=d,along
                                end
                            end
                        end
                    end
                end end
            end
        end
        return best
    end
end

-- Cache finished compositions, not just their individual stains and
-- fragments. A sheet holds 16 poses. Reuse off-screen slots first and
-- never evict a visible body's slot to admit another in the same frame.
do
    local side=224
    local slots,pages,refs,frame,budget,hand,capacity={}, {},weak(),0,0,0,0
    local last,config={},0
    local watched={"blood_smears","trauma","spread","back_pool","chest_blood","seasonal_decay","burial",
        "living_wounds","wounds","cover_poses","water_blood","dry_pools","bleeding","flow_strength","pose_turns","burns"}
    -- Composite warm sprites in map-space sections. PerfKit passes our
    -- custom live decals down the public chain. Give back all other types
    -- and any moving, changed or newly visible soldier through pass().
    local chunks,active,rest={}, {},{}
    local width,height=640,512
    local function validEntry(d,t,wet)
        return t and t.ok and t.snow==fx.snowStep(d) and t.cfg==config and t.hits==d.hits and t.grave==d.buried
           and t.press==d.press and t.pose==d.rest and t.style==d.style and t.rot==d.rotation
           and t.wounds==d.mudWounds and t.cover==d.cKind and t.size==d.size
           and t.x0==d.x and t.y0==d.y and not d.buried and (not not t.water)==(not not wet)
           and (not d.mudTear or elapsed()-d.mudTear>=4)
           and t.stage==(progress(d)>0 and phase(progress(d)) or 0)
           and (t.stage==0 or t.weather==climate())
    end
    local function combine(c)
        if not c.img then c.img=g.newCanvas(width,height) end
        g.setCanvas(c.img);g.origin();g.setShader();g.setScissor();g.setStencilTest()
        g.clear(0,0,0,0);g.setColor(1,1,1,1);g.setBlendMode("alpha","premultiplied")
        for i=1,c.n do
            local t=c.seq[i]
            g.draw(t.tex,t.quad,floor(t.x0)-side/2+1-c.x,floor(t.y0)-side/2+1-c.y)
        end
        c.dirty=false
        return true
    end
    local function group(list)
        if stockMode() then return end
        local canvas=g.getCanvas()
        local w,h=g.getDimensions()
        if canvas then w,h=canvas:getDimensions() end
        local l,t=g.inverseTransformPoint(0,0)
        local r,b=g.inverseTransformPoint(w,h)
        if r<=l or b<=t or (r-l)*(b-t)>3800000 then return end
        local first,last=floor(l/width),floor((r-.001)/width)
        local top,bottom=floor(t/height),floor((b-.001)/height)
        local nr,ns=0,0
        for i=1,#list do
            local d=list[i]
            if d.name~=key then nr=nr+1;rest[nr]=d
            elseif d.x>=l-146 and d.x<=r+146 and d.y>=t-146 and d.y<=b+146 then
                local slot=refs[d]
                if validEntry(d,slot) then
                    slot.used=frame
                    for iy=max(top,floor((d.y-side/2)/height)),min(bottom,floor((d.y+side/2)/height)) do
                        for ix=max(first,floor((d.x-side/2)/width)),min(last,floor((d.x+side/2)/width)) do
                            local id=ix+iy*65536
                            local c=chunks[id]
                            if not c then c={x=ix*width,y=iy*height,seq={},rev={}};chunks[id]=c end
                            if not c.active then
                                c.active=true;c.n=0;ns=ns+1;active[ns]=c
                            end
                            c.n=c.n+1
                            if c.seq[c.n]~=slot or c.rev[c.n]~=slot.rev then
                                c.dirty=true;c.seq[c.n]=slot;c.rev[c.n]=slot.rev
                            end
                        end
                    end
                else nr=nr+1;rest[nr]=d end
            end
        end
        for j=#rest,nr+1,-1 do rest[j]=nil end
        for j=#active,ns+1,-1 do active[j]=nil end
        for id,c in pairs(chunks) do
            if not c.active then chunks[id]=nil end
        end
        g.setBlendMode("alpha","premultiplied");g.setColor(1,1,1,1)
        for j=1,ns do
            local c=active[j]
            c.active=false
            if c.dirty or c.last~=c.n then
                for i=#c.seq,c.n+1,-1 do c.seq[i],c.rev[i]=nil,nil end
                saved(combine,c);c.last=c.n
            end
            g.draw(c.img,c.x,c.y)
        end
        return rest
    end
    function fx.batch(list,draw,_,pass)
        local out
        if options().settled_cache~=false and #slots>0 and #list>=12 and g.inverseTransformPoint then
            out=safe(saved,group,list)
        end
        local go=pass or draw
        go(out or list)
    end
    function fx.flush()
        chunks,active,rest={},{},{}
        slots,pages,refs,hand={}, {},weak(),0
        config=config+1
    end
    function fx.begin()
        local o=options()
        local level=tonumber(o.render_budget) or 2
        local size=level==1 and 128 or level==3 and 320 or 192
        if o.settled_cache==false then size=0 end
        if size~=capacity then fx.flush();capacity=size end
        for _,k in ipairs(watched) do
            if o[k]~=last[k] then last[k]=o[k];config=config+1 end
        end
        frame=frame+1
        budget=level==1 and 4 or level==3 and 12 or 8
    end
    local function acquire(d)
        local slot=refs[d]
        if slot then return slot end
        if #slots<capacity then
            local n=#slots
            local j=floor(n/16)+1
            if not pages[j] then
                local tex=g.newCanvas(side*4,side*4)
                tex:setFilter("linear","linear")
                pages[j]=tex
            end
            local x,y=(n%4)*side,floor(n%16/4)*side
            slot={tex=pages[j],x=x,y=y,quad=g.newQuad(x+1,y+1,side-2,side-2,side*4,side*4)}
            slots[n+1]=slot
        else
            for i=1,min(20,capacity) do
                hand=hand%capacity+1
                if slots[hand].used<frame-1 then slot=slots[hand];break end
            end
            if not slot then return end
            refs[slot.d]=nil
        end
        slot.d,slot.ok,slot.used=d,false,frame
        refs[d]=slot
        return slot
    end
    local function bake(t,d,k,fn)
        g.setCanvas(t.tex);g.origin();g.setShader();g.setStencilTest()
        g.setScissor(t.x,t.y,side,side)
        g.setBlendMode("replace","premultiplied");g.setColor(0,0,0,0)
        g.rectangle("fill",t.x,t.y,side,side)
        g.setScissor(t.x+2,t.y+2,side-4,side-4)
        g.setBlendMode("alpha");g.setColor(1,1,1,1)
        local cx,cy=math.floor(d.x),math.floor(d.y)
        g.translate(t.x+side/2-cx,t.y+side/2-cy)
        fn(d,nil,k)
        return true
    end
    function fx.cached(d,k,age,fn)
        if fx.hot(d,age) or d.buried or (d.mudTear and elapsed()-d.mudTear<4) or not d.born or d.trackOnly or options().settled_cache==false or d.cDemo
          or age<max(6.2,(d.interrupted and 0 or d.hold or 0)+1.5) or (d.size or 5.1)>6.2 or (d.spread or 1)>1.4
          or not g.newQuad or capacity==0 then return end
        local t=refs[d]
        local step=k>0 and phase(k) or 0
        if t then t.used=frame end
        if not validEntry(d,t,fx.wet) then
            if budget<1 then return end
            t=t or acquire(d)
            if not t then return end
            budget=budget-1
            t.ok=safe(saved,bake,t,d,k,fn)
            if not t.ok then return end
            t.snow=fx.snowStep(d)
            t.press=d.press
            t.rev,t.x0,t.y0,t.weather=(t.rev or 0)+1,d.x,d.y,step>0 and climate() or 0
            t.cfg,t.stage,t.hits,t.grave,t.pose,t.style=config,step,d.hits,d.buried,d.rest,d.style
            t.rot,t.wounds,t.water,t.cover,t.size=d.rotation,d.mudWounds,fx.wet,d.cKind,d.size
        end
        g.setColor(1,1,1,1);g.setBlendMode("alpha","premultiplied")
        g.draw(t.tex,t.quad,floor(d.x)-side/2+1,floor(d.y)-side/2+1)
        g.setBlendMode("alpha")
        return true
    end
end

local function strike(d,gun,angle)
    if not d or graves.covered(d) or d.trackOnly then return end
    if d.name~=key then return end
    fx.halt(d)
    if not gun or options().repeat_hits==false then return end
    if d.motion and not d.stopped then d.stopped=max(0,elapsed()-(d.born or elapsed())) end
    d.hits=(d.hits or 0)+1
    d.lastAngle=(angle or 0)-(d.rotation or 0)
    if d.style and not d.shot then return true end -- already scattered by a blast
    d.stress=(d.stress or 0)+(impulse[gun] or 4)
    local previous=d.sever3 or d.sever2 or d.sever
    if d.stress>=12 then
        d.stress=d.stress-12
        -- A generic wound normally draws on top of the stock body.
        -- Only replace it when we can cut the same soldier's own sprite.
        if not d.shot and not d.burn and d.tag and picture(d) then d.shot=gun end
        detach(d,gun)
    end
    local fresh=d.sever3 or d.sever2 or d.sever
    if fresh~=previous then
        d[d.sever3 and "sever3At" or d.sever2 and "sever2At" or "severAt"]=elapsed()
        d.mudTear=elapsed()
    end
    safe(fx.fatal,d,fresh~=previous and fresh or nil,true)
    if d.sever then
        d.hole1,d.hole2=nil,nil
    else
        d["hole"..(1+(d.hits-1)%2)]=markSize[gun] or 1.8
    end
    return true
end
local sites={
    [4]={42,22},[5]={15,49},[6]={76,39},[7]={32,47},[8]={61,47},
    [9]={42,40},[10]={36,69},[11]={55,69},[12]={29,36},[13]={63,36},[14]={53,48},
    [16]={26,34},[17]={66,34},[18]={34,76},[19]={58,76}
}

-- Local stains are transparent patches clipped to the actual visible frame.
-- The patch uses the original colors for shadows, hems, straps and skin.
-- No edits to shared kit textures or state in the save file.
local blood={}
do
    local abs,sqrt=math.abs,math.sqrt
    local function limit(x) return min(1,max(0,x)) end
    -- Keep a bounded set of source masks and already painted patches. A
    -- long battle can go through many uniforms, poses and decay stages.
    local masks,queue,head={}, {},0
    local tiles,ring,index={}, {},0
    function blood.reset()
        masks,queue,head={}, {},0
        tiles,ring,index={}, {},0
    end
    local function pixels(img)
        local src=masks[img]
        if src then return src end
        src=saved(readSprite,img)
        head=head%96+1
        local old=queue[head]
        if old then masks[old]:release();masks[old]=nil end
        queue[head],masks[img]=img,src
        return src
    end
    local function paint(img,cx,cy,r,seed,dir)
        local src=pixels(img)
        local w,h=src:getDimensions()
        local pad=math.ceil(r*2.5)
        local x0,y0=max(0,cx-pad),max(0,cy-pad)
        local x1,y1=min(w-1,cx+pad),min(h-1,cy+pad)
        if x1<x0 or y1<y0 then return false end
        local out=love.image.newImageData(x1-x0+1,y1-y0+1)
        local a=dir*pi/12+.065*(seed%5-2)
        local ca,sa=cos(a),sin(a)
        local phase=seed*3.71
        local put=false
        for y=y0,y1 do for x=x0,x1 do
            local red,green,blue,alpha=src:getPixel(x,y)
            if alpha>.42 then
                local dx,dy=(x-cx+.5)/r,(y-cy+.5)/r
                local u,v=dx*ca+dy*sa,dy*ca-dx*sa
                if u> -1.52 and u<2.46 and abs(v)<1.56 then
                    local grain=love.math.noise(.72*x+phase,.83*y)
                    local blot=love.math.noise(.23*x,.23*y+phase)
                    local edge=(blot-.49)*.69+(grain-.5)*.40
                    -- Irregular soaked cloth around the puncture. A short
                    -- rub follows the limb or runs down across the jacket.
                    local center=v-.13*sin(u*3+phase)-.07*sin(7*u+phase)
                    local dist=sqrt(((u-.13)*.84)^2+(center*1.16)^2)
                    local soak=limit((1.01+edge-dist)*2.8)
                    local rub=0
                    if u>.04 then
                        for i=-1,1 do
                            local tip=1.43+.69*(.5+.5*sin(phase+3.9*i))
                            local t=limit(1-u/tip)
                            local track=abs(center-i*.29-.044*sin(12*u+i))
                            rub=max(rub,limit((.08+.21*t+edge*.37-track)*8)*min(1,t*6))
                        end
                    end
                    -- Small flecks, never another oversized entrance hole.
                    local fleck=grain>.736 and blot>.46 and limit((1.59-dist)*3) or 0
                    local wet=max(soak,rub*.86,fleck*.82)
                    if wet>0 then
                        local light=red*.32+green*.56+blue*.12
                        local dye=.19+light*.32+grain*.135+blot*.056
                        local shadow=limit(.16+light*4.7)
                        local rim=limit((.9-wet)*1.4)
                        local bright=grain>.68 and wet>.69 and .10 or 0
                        local opacity=wet*(.68+grain*.27)*alpha
                        out:setPixel(x-x0,y-y0,(dye+bright)*shadow,
                            (.012+.045*light+.021*rim)*shadow,(.018+.035*light)*shadow,opacity)
                        put=true
                    end
                end
            end
        end end
        local tile=put and {img=g.newImage(out),x=x0,y=y0} or false
        out:release()
        return tile
    end
    local function tileFor(img,cx,cy,r,seed,dir)
        local name=(((cx*1024+cy)*32+r)*16+seed)*24+dir
        local cache=tiles[img]
        if cache and cache[name]~=nil then return cache[name] end
        local t=safe(paint,img,cx,cy,r,seed,dir) or false
        index=index%1024+1
        local old=ring[index]
        if old then
            local prev=tiles[old[1]]
            prev[old[2]]=nil
            if not next(prev) then tiles[old[1]]=nil end
        end
        cache=tiles[img] or {}
        cache[name]=t
        tiles[img]=cache
        ring[index]={img,name}
        return t
    end
    function blood.mark(img,x,y,r,seed,angle,k,left,top)
        local strength=tonumber(options().blood_smears) or 100
        if strength<=0 or not img then return end
        local w,h=img:getDimensions()
        if w>512 or h>512 then return end
        left,top=left or -w/2,top or -h/2
        local cx,cy=floor(x-left+.5),floor(y-top+.5)
        if cx<0 or cy<0 or cx>=w or cy>=h then return end
        local size=min(29,max(3,floor(r*(.44+.0056*strength)+.5)))
        local t=tileFor(img,cx,cy,size,seed%16,floor(angle*12/pi+.5)%24)
        if not t then return end
        local a,b,c,d=g.getColor()
        -- Old stains become dull brown-red while the clothing stays in place.
        local dry=min(1,(k or 0)*2.2)
        g.setColor(1-dry*.52,1+dry*.24,1-dry*.53,min(1,.36+strength*.0064)*(1-dry*.19)*d)
        g.draw(t.img,left+t.x,top+t.y)
        g.setColor(a,b,c,d)
    end
    function blood.flow(d,x,y)
        if y>6 then return pi*.5+(x<0 and .22 or -.24) end
        if y< -29 then return pi*.5+(x<0 and -.26 or .26) end
        if x< -14 then return -.21 end
        if x>14 then return pi+.21 end
        return pi*.5+.82*sin(d.seed*1.63)
    end
    function blood.width(d,style)
        if style and style~=9 and style~=14 then
            return (style==5 or style==6) and 9 or 15
        end
        if d.shot=="9mm" then return 8 end
        if d.shot=="pistol" then return 9 end
        if d.shot=="intermediate" then return 11 end
        return style and 14 or 12
    end
end
-- Parts still use full-frame coordinates before the game spins them.
-- Stain the torn end of the piece, never the relocated helmet.
function blood.edge(img,style,i,seed,k)
    local w,h=img:getDimensions()
    local function mark(x,y,r,angle)
        blood.mark(img,x*w/94,y*h/116,r,seed+i,angle,k,0,0)
    end
    if style<=3 then
        local y=style==1 and 65 or style==2 and 53 or 74
        if i==1 then
            mark(42,y-3,17,-1.87)
            mark(55,y-2,13,-1.17)
        elseif i==4 then
            if style==3 then mark(44,21,11,-1.6)
            elseif style==2 then mark(22,36,10,2.8)
            else mark(69,36,10,.1) end
        elseif style==2 then
            if i==2 then mark(46,56,17,1.28) else mark(44,21,10,-1.65) end
        else mark(i==2 and 36 or 55,y+4,13,1.7) end
    elseif style==4 then
        if i~=2 then mark(i==3 and 37 or 47,19,8,-1.5) end
    else
        local p=sites[style]
        if p then mark(p[1],p[2],style>=10 and 12 or 8,
            (style==10 or style==11) and 1.5 or p[1]<47 and 3 or .2) end
    end
end

function blood.hole(d,i)
    local seed=d.seed+i*67
    local x=(i==1 and -7 or 7)+sin(seed)*2
    local y=-11+cos(seed*3.64)*10
    if d.style==9 and i==1 then y=-5
    elseif d.style==14 and i==2 then y=-20 end
    return x,y,seed,min(2.15,d["hole"..i] or 1.5)
end
local function again(d)
    if not d.hits or d.sever or (d.style and not d.shot) then return end
    for i=1,min(2,d.hits) do
        local x,y,seed,r=blood.hole(d,i)
        stain(x,y,r*1.26,seed,.7)
        g.setColor(.079,.006,.008,.96);g.ellipse("fill",x,y,r*.56,r*.72)
        g.setColor(.55,.062,.038,.83);g.circle("fill",x+.42,y+r*.48,r*.26)
        if d.lastAngle and i==1+(d.hits-1)%2 then
            g.push();g.translate(x,y);g.rotate(d.lastAngle);g.scale(r*.11);spray(seed,false);g.pop()
        end
    end
end
-- Split a long detached limb once, at its actual joint. The two rigid
-- segments keep the original cloth, cuffs and boots. Never bend the torso.
local function joint(p,style,i,w,h)
    local leg=((style==1 or style==3) and (i==2 or i==3)) or ((style==10 or style==11) and i==2)
    local arm=((style==1 or style==2) and i==4) or ((style==12 or style==13) and i==2)
    if not leg and not arm then return end
    local left=p.x<w/2
    local x=leg and (left and 35 or 56) or (left and 20 or 71)
    local y=leg and 88 or (left and 42 or 37)
    return x*w/94,y*h/116,leg,left
end
local function hinge(p,style,i)
    if p.joint~=nil then return p.joint end
    local w,h=p.img:getDimensions()
    local x,y,leg,left=joint(p,style,i,w,h)
    if not x or w~=94 or h<116 or h>124 then p.joint=false;return end
    local img=saved(readSprite,p.img)
    local tip=love.image.newImageData(w,h)
    local count=0
    for j=0,h-1 do for k=0,w-1 do
        local distal=leg and j>=y or (not leg and ((left and k<x) or (not left and k>x)))
        if distal then
            local r,c,b,a=img:getPixel(k,j)
            if a>.08 then
                count=count+1
                tip:setPixel(k,j,r,c,b,a);img:setPixel(k,j,0,0,0,0)
            end
        end
    end end
    p.joint=count>=22 and p.n-count>=18 and {upper=g.newImage(img),lower=g.newImage(tip),x=x,y=y,left=left} or false
    img:release();tip:release()
    return p.joint
end
local function shard(p,style,i,x,y,spin,seed,k)
    local bend=options().trauma~=false and (seed+i)%3~=0 and hinge(p,style,i)
    if not bend then
        g.draw(p.img,x,y,spin,1,1,p.x,p.y)
        if k then
            g.push();g.translate(x,y);g.rotate(spin);g.translate(-p.x,-p.y)
            blood.edge(p.img,style,i,seed,k)
            g.pop()
        end
        return
    end
    local angle=(bend.left and 1 or -1)*(.68+(seed%7)*.105)
    g.push();g.translate(x,y);g.rotate(spin);g.translate(-p.x,-p.y)
    g.draw(bend.upper)
    if k then blood.edge(bend.upper,style,i,seed,k) end
    g.draw(bend.lower,bend.x,bend.y,angle,1,1,bend.x,bend.y)
    local r,c,b,a=g.getColor()
    if a>.8 then
        g.setColor(.26,.012,.012,1);g.circle("fill",bend.x,bend.y,3.4)
        g.setColor(.78,.55,.36,1);g.setLineWidth(1.6)
        g.line(bend.x-2,bend.y+1,bend.x+1,bend.y-2)
        g.setColor(r,c,b,a)
    end
    g.pop()
end
local function fleshLine(coords,width,r,gc,b)
    g.setColor(.13,.008,.013,.98);g.setLineWidth(width+1.6);g.line(coords)
    g.setColor(r,gc,b,.97);g.setLineWidth(width);g.line(coords)
    g.setColor(.87,.43,.32,.66);g.setLineWidth(.75);g.line(coords)
end
local function tissue(x,y,tx,ty,seed,loops)
    local dx,dy=tx-x,ty-y
    local length=math.sqrt(dx*dx+dy*dy)
    if length<2 then return end
    local nx,ny=-dy/length,dx/length
    for j=1,(loops and 3 or 2) do
        local arc=sin(seed+j*2.2)*min(11,length*.27)
        local coords={}
        for k=0,9 do
            local u=k/9
            local a=sin(u*math.pi)*arc+sin(u*6+j)*1.4+(j-2)*2
            coords[#coords+1]=x+dx*u+nx*a
            coords[#coords+1]=y+dy*u+ny*a
        end
        fleshLine(coords,j==2 and 2 or 1.15,.42,.045,.041)
    end
    if loops then
        for j=1,3 do
            local coords={}
            local shift=sin(seed+1.8*j)*6
            for k=0,14 do
                local a=k*.54+seed+j*.89
                local span=4.3+.86*j+1.6*sin(2*a)
                local u=sin(a)*span+shift
                local v=cos(a)*span*.62+k*.6+j*1.8
                coords[#coords+1]=x+nx*u+dx/length*v
                coords[#coords+1]=y+ny*u+dy/length*v
            end
            fleshLine(coords,2.6+j*.2,.41+j*.05,.077+j*.014,.06+j*.012)
        end
    end
end
local function project(p,x,y,angle,px,py)
    px,py=px-p.x,py-p.y
    return x+px*cos(angle)-py*sin(angle),y+px*sin(angle)+py*cos(angle)
end

local function removePieces(d,img)
    if not d.sever then return img end
    local w,h=img:getDimensions()
    for j,field in ipairs(stages) do
        local n=d[field]
        if not n then break end
        local parts=split(img,n)
        if parts and parts[1] and parts[2] then
            local piece=parts[2]
            local a=math.atan2(piece.y-h/2,piece.x-w/2)+.29*sin(d.seed+j)
            local dist=(n>=16 and 25 or 49)*(d.spread or 1)
            if d[field.."Dir"] then
                a=d[field.."Dir"]
                local age=elapsed()-(d[field.."At"] or 0)
                local step=age<.08 and .17 or age<.16 and .47 or age<.25 and .76 or age<.34 and .93 or 1
                dist=dist*(d[field.."Throw"] or 1)*step
            end
            local x,y=piece.x-w/2+cos(a)*dist,piece.y-h/2+sin(a)*dist
            stain(x,y,n>=16 and 4 or 7,d.seed+j,.77)
            g.setColor(1,1,1,1);shard(piece,n,2,x,y,a+1.65,d.seed+j,progress(d))
            img=parts[1].img
        end
    end
    return img
end

-- Final resting frames. Only the pose number goes in the saved decal.
-- Each angle is a fixed joint position, in the coordinate system of the
-- game's fallen sprite. No animation clock or gameplay RNG is involved.
local fallen={}
do
    -- Shoulder and forearm on the left and right of the image, hips,
    -- tilt at the neck and direction of the profile.
    local layouts={
        { 1.39, 1.67,  .60,  .86,  .44,-.04, -.26,-1}, -- arm above head
        {-.47,-.68,  1.29, 2.64, -.14, .07,  .31, 1}, -- hand at belt
        {-.20,-.56, -.93,-2.34,  .22,-.59, -.10,-1}, -- knee out
        { 1.19, 2.19,  .07,  .30,  .31,-.11, -.29,-1}, -- prone on forearm
        {-.54,-.79, -1.23,-1.41,  .08,-.71,  .34, 1}, -- prone, leg bent
    }
    -- Keep a strong reference only to the visible stage of each body.
    -- Corpses in the same pose and kit share a single baked texture.
    local frames,current=weak(),weak()
    function fallen.choose(d,settled)
        if d.style and d.style~=9 and d.style~=14 then return end
        local mode=tonumber(options().fallen_poses) or 1
        if mode==0 then return end
        local s=d.seed or 0
        local n=(s*73+floor(s/17)*47+floor(s/233)*31)%997
        -- Soldiers who just moved on their backs should come to rest on
        -- their backs. The explicit face-down setting overrides this.
        local id
        if mode==3 then id=4+n%2
        elseif mode==2 then id=1+n%3
        elseif d.hold or settled or d.burn then id=n%4
        else id=n%6 end
        if id~=0 then d.rest=id end
    end

    local function pivot(x,y,px,py,a,mirror)
        x,y=(x-px)*(mirror or 1),y-py
        return px+x*cos(a)-y*sin(a),py+x*sin(a)+y*cos(a)
    end
    -- Follow a leg or head wound onto the new frame. Torso anchors stay
    -- put even when a soldier has crawled or turned his head.
    function fallen.point(d,x,y)
        local p=layouts[d.rest]
        if not p then return x,y end
        if y<27 then
            if d.rest>=4 then return x+(p[8]*3),y+2 end
            return pivot(x,y,44,26,p[7],p[8])
        elseif y>=69 then
            local left=x<46
            return pivot(x,y,left and 38 or 54,69,left and p[5] or p[6])
        end
        return x,y
    end

    -- Use the same elbow and shoulder pivots as the resting arms, so
    -- a hand that held a wound keeps its stain when it falls away.
    function fallen.palm(d,left,posed)
        local x,y=left and 8 or 83,left and 48 or 38
        local p=posed and layouts[d.rest]
        if p then
            local a,b=left and p[1] or p[3],left and p[2] or p[4]
            x,y=pivot(x,y,left and 18 or 74,left and 42 or 38,b-a)
            x,y=pivot(x,y,left and 30 or 62,left and 35 or 36,a)
        end
        return x,y
    end

    local function ink(c,brightness)
        local b=brightness or 1
        g.setColor(c[1]*b,c[2]*b,c[3]*b,1)
    end
    local edge={.045,.044,.037}
    local function line(c,b,width,...)
        ink(c,b);g.setLineWidth(width);g.line(...)
    end
    local function patch(c,b,x,y,w,h)
        ink(edge);g.rectangle("fill",x-1,y-1,w+2,h+2,2)
        ink(c,b);g.rectangle("fill",x,y,w,h,1)
    end
    -- A back panel in the uniform's own colors. The crossed harness,
    -- belt, rolled pouch and canteen hide front pockets and the buckle.
    local function rear(c)
        local coat,web=c.coat,c.web
        ink(edge)
        g.polygon("fill",29,29,37,25,54,25,62,29,63,66,30,66)
        ink(coat)
        g.polygon("fill",31,30,38,27,54,27,60,30,61,65,32,65)
        line(coat,.71,2,33,37,42,41,59,35)
        line(coat,.64,1.6,46,36,46,59)
        line(coat,1.2,1.5,35,49,43,46,55,48)
        line(coat,.58,2,34,58,41,54,58,57)
        for _,a in ipairs({{34,28,38,36,46,44,46,59},{57,28,54,36,46,44}}) do
            line(edge,1,5,unpack(a));line(web,1,2.7,unpack(a))
        end
        patch(web,.63,44,42,4,4)
        line(web,1.41,1,44,43,47,43)
        patch(web,.66,28,58,36,6)
        patch(web,.98,29,56,15,11)
        line(edge,1,1.6,29,59,36,62,44,59)
        line(web,1.24,1,30,57,42,57)
        patch(web,.54,35,60,2,4)
        patch(web,.68,54,53,4,6)
        ink(edge);g.ellipse("fill",56,62,7,7)
        ink(web,.92);g.ellipse("fill",56,62,5.5,5.5)
        line(web,.48,2,52,58,59,66)
        line(web,1.35,1,56,57,60,60)
        line(edge,1,6,36,28,45,31,55,28)
        line(coat,1.27,3,36,28,45,31,55,28)
    end

    fallen.back=rear
    local function build(img,id,d)
        local p=layouts[id]
        local w,h=img:getDimensions()
        if w~=94 or h<116 or h>124 then return end
        local dy=h==124 and 5 or h-116
        local data=readSprite(img)
        -- A missing face/torso or an unrelated shape should use its
        -- existing frame. Missing limbs are fine: they were cut first.
        for _,a in ipairs({{42,13},{46,32},{39,54},{53,62}}) do
            if select(4,data:getPixel(a[1],a[2]+dy))<.4 then data:release();return end
        end
        if select(4,data:getPixel(4,3+dy))>.4 or select(4,data:getPixel(87,105+dy))>.4 then
            data:release();return
        end
        local function color(x,y)
            local r,green,b=data:getPixel(x,y+dy)
            return {r,green,b}
        end
        local function cloth(x,y)
            local best,value
            for i=x-2,x+2 do for j=y-2,y+2 do
                local r,green,b,a=data:getPixel(i,j+dy)
                local l=r+2*green+b
                if a>.78 and (not value or l>value) and not (r>green*1.9) then
                    best,value={r,green,b},l
                end
            end end
            return best or color(x,y)
        end
        local c={coat=cloth(32,35),web=cloth(38,39),trouser=cloth(37,72),
            cheek=color(46,15),hair=cloth(41,4)}
        local prone=id>=4
        local function present(x,y) return select(4,data:getPixel(x,y+dy))>.66 end
        local hat=present(30,11) or present(31,6) or present(55,7)
        local hips=present(36,83) and present(58,83)
        local upperL,upperR=present(22,38),present(67,37)
        local scarf=not skin(44,23,data:getPixel(44,23+dy)) and not skin(41,22,data:getPixel(41,22+dy))
        -- Split the original silhouette into tiles. Leave a clear gutter
        -- between pieces so an adjacent pixel can't bleed into a cuff.
        local sheet=love.image.newImageData(160,128)
        local tiles={}
        local function tile(name,l,t,r,b,x,y)
            sheet:paste(data,x,y,l,t+dy,r-l,b-t)
            tiles[name]={g.newQuad(x,y,r-l,b-t,160,128),l,t}
        end
        tile("coat",30,26,62,69,2,2)
        tile("belt",26,51,67,69,2,49)
        tile("head",19,-dy,69,26,2,72)
        tile("armL",15,28,31,50,49,2)
        tile("handL",0,34,20,57,70,2)
        tile("armR",61,28,77,47,96,2)
        tile("handR",72,24,94,49,117,2)
        tile("legL",13,69,47,116,56,54)
        tile("legR",40,69,84,116,97,54)
        local extend=id==2 or id==4
        if extend then
            tile("shin",42,90,75,116,58,102)
            for y=90,115 do for x=42,74 do
                if x<47 and y<97 or x<44 and y>105 or x<43 and y>102 then
                    sheet:setPixel(58+x-42,102+y-90,0,0,0,0)
                end
                if y>=94 then sheet:setPixel(97+x-40,54+y-69,0,0,0,0) end
            end end
        end
        local function clear(x,y) sheet:setPixel(x,y,0,0,0,0) end
        for y=69,115 do
            local edgeX=y<97 and 46 or y<102 and 42 or y<106 and 43 or 46
            for x=40,46 do
                if x>=edgeX then clear(56+x-13,54+y-69) else clear(97+x-40,54+y-69) end
            end
        end
        -- The top two rows of the collar belong to the shoulders.
        for y=23,25 do for x=19,68 do
            if x<36 or x>52 then clear(2+x-19,72+y+dy) end
        end end
        -- Keep pockets out of the sleeves, and patches out of the collar.
        for y=28,49 do
            clear(49+15,2+y-28)
            if y>=47 then for x=15,29 do clear(49+x-15,2+y-28) end end
        end
        for y=28,46 do
            clear(96,2+y-28)
            if y>=43 then for x=62,76 do clear(96+x-61,2+y-28) end end
        end
        for y=51,55 do for x=26,29 do clear(2+x-26,49+y-51) end end
        if prone then
            -- Retain the real cap, helmet cover or hair above the brow.
            -- The face turns into the ground, leaving only the cheek and nape.
            for y=7,25 do for x=19,68 do
                if y>14 or not hat or y>8 and x>=36+max(0,14-y)*2 then clear(2+x-19,72+y+dy) end
            end end
        end
        -- Keep the inside edge of a touching pair of boots on its owner.
        for y=96,111 do
            for x=39,45 do
                if (x>39 and y<102) or x>41 and y<104 or x>43 and y>=104 then clear(56+x-13,54+y-69) end
            end
        end
        data:release()
        local atlas=g.newImage(sheet);sheet:release()
        atlas:setFilter("linear","linear")
        local function part(name)
            local t=tiles[name]
            g.setColor(1,1,1,1);g.draw(atlas,t[1],t[2],t[3])
        end
        local function joint(x,y,a)
            g.translate(x,y);g.rotate(a);g.translate(-x,-y)
        end
        local function arm(l)
            local x,y=l and 30 or 62,l and 35 or 36
            local ex,ey=l and 18 or 74,l and 42 or 38
            local a,b=l and p[1] or p[3],l and p[2] or p[4]
            g.push();joint(x,y,a)
            part(l and "armL" or "armR")
            joint(ex,ey,b-a);part(l and "handL" or "handR")
            g.pop()
        end
        -- Pad around the body, keeping the original anchor and pixel size.
        local out=g.newCanvas(w+32,h+32)
        g.setCanvas(out);g.origin();g.setScissor();g.setShader();g.setStencilTest()
        g.clear(0,0,0,0);g.setBlendMode("alpha");g.setLineStyle("smooth");g.setLineJoin("bevel")
        g.translate(16,16+dy)
        if hips then
            ink(edge);g.polygon("fill",31,66,61,66,57,76,45,80,33,75)
            ink(c.trouser);g.polygon("fill",32,66,60,66,56,75,45,78,34,74)
        end
        g.push();joint(38,69,p[5]);part("legL");g.pop()
        g.push();joint(54,69,p[6]);part("legR")
        if extend then
            joint(60,92,id==4 and -.96 or -.74);part("shin")
        end
        g.pop()
        if upperL then
            ink(edge);g.ellipse("fill",29,35,7,7)
            ink(c.coat);g.ellipse("fill",29,35,5.5,5.5)
        end
        if upperR then
            ink(edge);g.ellipse("fill",61,36,5.5,5.5)
            ink(c.coat);g.ellipse("fill",61,36,4,4)
        end
        arm(true)
        arm(false)
        part("coat");part("belt")
        if prone then rear(c) end
        g.push()
        g.translate(44,26);g.rotate(p[7]);g.scale(p[8],1);g.translate(-44,-26)
        if prone then
            g.translate(2,3)
            ink(edge);g.ellipse("fill",44,16,10.4,10.8)
            ink(scarf and c.coat or c.cheek,.88);g.ellipse("fill",44,16,8.7,9.2)
            ink(edge);g.ellipse("fill",42,12,10.3,10.6)
            ink(c.hair,hat and .74 or .55);g.ellipse("fill",42,12,9,9)
            ink(c.hair,.55);g.polygon("fill",35,16,48,14,47,21,39,22)
            line(edge,1,1.5,48,13,47,18,51,20)
            if not hat then
                line(c.hair,.91,2,34,12,38,7,44,6)
                line(c.hair,.35,1.3,37,19,36,16,40,20,39,17,43,20)
            end
        end
        part("head");g.pop()
        if id==2 then
            g.push();joint(62,36,p[3]);joint(74,38,p[4]-p[3]);part("handR");g.pop()
        end
        g.setCanvas();atlas:release()
        for _,t in pairs(tiles) do t[1]:release() end
        -- Like the pool textures, keep an Image so a display-mode change
        -- cannot clear the saved pose along with the canvas.
        local pixels=out:newImageData();out:release()
        if prone then dressing.rear(pixels,d,dy) end
        local frame=g.newImage(pixels);pixels:release()
        return frame
    end

    function fallen.image(d,img)
        if not img or not layouts[d.rest] then return img end
        local f=frames[img]
        if not f then f=setmetatable({},{__mode="v"});frames[img]=f end
        if f[d.rest]==nil then f[d.rest]=safe(saved,build,img,d.rest,d) or false end
        current[d]=f[d.rest]
        return current[d] or img
    end
end

-- Reuse exactly the centres of the small follow-up marks. When an
-- additional hit removes a piece, use its exposed edge instead.
function blood.follow(d,img,k,posed)
    if not img or not d.hits then return end
    if d.sever then
        for i,field in ipairs(stages) do
            local n=d[field]
            if not n then break end
            local p=sites[n]
            if p then
                local x,y=p[1],p[2]
                if posed then x,y=fallen.point(d,x,y) end
                local dir=(n==10 or n==11) and -1.52 or x<47 and .1 or 3.02
                blood.mark(img,x-47,y-58,n>=16 and 9 or 13,d.seed+i,dir,k)
            end
        end
    else
        for i=1,min(2,d.hits) do
            local x,y,seed,r=blood.hole(d,i)
            blood.mark(img,x,y,4+2*r,seed,1.5+.74*sin(seed),k)
        end
    end
end

-- The sleeve and fingers occupy their own layer. A hand that touches
-- the wound carries a smaller trace when it moves to the face.
function blood.hand(arm,d,ax,ay,w,h,pose,grip,k,dy)
    local x,y,angle=45,40,.36
    local site=d.motion
    if pose and site and site~="chest" then
        local sign=site:sub(-1)=="R" and 1 or -1
        if site=="legL" or site=="legR" then
            x,y,angle=45+sign*10,d.style and 65 or 71,-1.38
        elseif site=="handL" or site=="handR" then x,y=45+sign*4,47
        elseif pose==1 then return
        else x,y=45+sign*14,36 end
    elseif grip=="face" or pose==4 then x,y=47,20
    elseif grip=="throat" and not pose then x,y=45,27 end
    blood.mark(arm,x-w/2,y+dy-h/2,4.5,d.seed+19,angle,k,ax-w/2,ay+dy-h/2)
end

-- Compact irregular punctures, in the local coordinate space of the
-- displayed layer. Directions and offsets stay identical after a reload.
do
    local sequence={{44,36},{54,49},{35,39},{42,54},{55,36},{38,47}}
    local function pin(img,x,y,r,seed,angle,k)
        blood.mark(img,x,y,3.4+r*1.82,seed,angle,k)
        if k>=1 then return end
        g.push();g.translate(x,y);g.rotate(angle)
        g.setColor(.29,.012,.018,.92)
        g.polygon("fill",-r*1.25,-r*.4,r*.6,-r,r*1.5,.14,r*.5,r*.87,-r,r*.59)
        g.setColor(.061,.013,.008,1);g.ellipse("fill",0,0,r*.78,r*.61)
        g.setColor(.69,.08,.046,.92);g.setLineWidth(.83)
        g.line(-r*.56,r*.53,r*.08,r*.72,r*.64,r*.36)
        g.pop()
    end
    function frag.draw(d,img,k,posed,h)
        local n=min(6,tonumber(d.fragCount) or 1)
        local a=(d.angle or 0)-(d.rotation or 0)
        local off=floor(d.seed/7)%6
        for i=1,n do
            local seed=d.seed+29*i
            local p=sequence[1+(off+i-1)%6]
            local u,v=p[1]+sin(seed*2.1)*1.4,p[2]+cos(seed*.7)*1.5
            if posed then u,v=fallen.point(d,u,v) end
            local r=(d.fragKind=="artillery" and 2.46 or 1.84)+.36*sin(seed)
            local x,y=(u/94-.5)*img:getWidth(),(v/116-.5)*h
            if posed then x,y=u-47,v+(h==124 and 5 or h-116)-h/2 end
            pin(img,x,y,r,seed,a+.82*sin(seed*4),k)
        end
    end
    -- Brief feedback on a survivor's current overhead frame. Never
    -- change his selected pose, AI state, health or equipped weapon.
    function frag.standing(s,img,d)
        local w,h=img:getDimensions()
        g.translate(s.x,s.y);g.rotate(tonumber(s.rotation) or 0);g.scale(.5)
        g.draw(img,0,0,0,1,1,w/2,h/2)
        local angle=d.angle-(tonumber(s.rotation) or 0)
        for i=1,min(3,d.fragCount) do
            local side=(i%2==0 and -1 or 1)
            local x=side*(6+sin(d.seed+i)*3)
            local y=5+5*i+sin(d.seed+4*i)*2
            blood.mark(img,x,y,6,d.seed+i,angle,0)
        end
        return true
    end
end

local function wound(d,posed,img,k)
    local pos=points[d.zone]
    if not pos then return end
    local x,y=pos[1],pos[2]
    if posed then x,y=fallen.point(d,x,y) end
    x,y=x-47,y-58
    blood.mark(img,x,y,11,d.seed,blood.flow(d,x,y),k)
    if k>=1 then return end
    local side=x<0 and -1 or 1
    g.translate(x,y)
    g.push(); g.rotate(d.angle-d.rotation); spray(d.seed,false); g.pop()
    local head=d.zone==5 or d.zone==4
    local bleed=head and 18 or 14
    stain(side*bleed,5,1+bleed,d.seed,.69)
    g.setColor(.31,.006,.011,.89*fx.ground); g.setLineWidth(1.1)
    g.line(0,0,side*bleed*.38,4,side*bleed*.71,2,side*bleed,6)
    stain(0,0,head and 9.2 or 6.9,d.seed,.91)
    g.setColor(.105,.005,.01,1); g.ellipse("fill",0,0,2.9,2.3)
    g.setColor(.67,.07,.045,.96); g.ellipse("fill",1.5,1.4,1.4,.76)
    for j=1,5 do
        local a=d.seed+1.72*j
        g.setColor(.32,.007,.015,.93)
        g.circle("fill",cos(a)*(4+j),sin(a)*(5+j),.7+.2*j)
    end
    if d.zone==8 or d.zone==10 then
        stain(10,6,5.7,d.seed+1,.88)
        g.setColor(.11,.003,.009,1); g.circle("fill",10,6,1.9)
    end
end
-- Stamp the original body at its exact transform and the pieces at their final positions.
-- A separate ground layer in body coordinates. Anchor one lobe below
-- the shoulders and the other below the jacket, biased toward the hit.
-- Leave the small marks painted on the fabric at their original size.
local poolWidth={shrapnel=23,["9mm"]=20,pistol=23,intermediate=26,heavy=31,cannon=33}
local function backPool(d,x,y)
    local setting=tonumber(options().back_pool) or 100
    if setting<=0 then return end
    local s=(poolWidth[d.shot] or 29)*min(setting,130)/100
    local side=x<0 and -1 or 1
    local cx=side*3+x*.18
    local cy=-14+max(-10,min(10,(y+14)*.42))
    stain(cx,cy,s,d.seed+2,.88)
    stain(cx*.25-side*3,cy+13,s*.78,d.seed+5,.78)
end
-- Discrete casualty poses. Pick once at the event. Only primitive values
-- travel with the decal, so loading a battle never restarts a reaction.
-- A save contains the chosen location, timing and pose. No gameplay dice.
local injuries={[5]="handL",[6]="handR",[10]="legL",[11]="legR",[12]="armL",[13]="armR"}
local function choosePose(d)
    local o=options()
    local mode=tonumber(o.poses) or 1
    if mode==0 then return end
    local site=injuries[d.style]
    if d.style and not site and d.style~=9 and d.style~=14 then return end
    if not d.style and d.zone==5 then return end
    if not d.style and (d.zone==6 or d.zone==7) then site=d.zone==6 and "legL" or "legR" end
    if site and mode~=1 then return end
    site=site or ((mode==2 or (mode==1 and not d.style and d.zone==4)) and "throat" or "chest")
    local leg=site=="legL" or site=="legR"
    local long=leg or site=="throat"
    local freq=tonumber(o.death_frequency) or 0
    if freq==0 then freq=long and 84 or site=="chest" and 63 or 46 end
    local seed=d.seed
    if (floor(seed/10)*73+floor(seed/997)*41)%100>=freq then return end
    local img=picture(d)
    if not img or img:getWidth()~=94 or img:getHeight()<116 or img:getHeight()>124 then return end
    local seconds=tonumber(o.death_seconds) or 0
    local r=floor(seed/13)+floor(seed/103)*5
    d.hold=(seconds>=10 and seconds<=120) and seconds or
        long and (54+r%37) or site=="chest" and (26+r%25) or (36+r%30)
    d.extended=true
    d.sequence=true
    local turns=tonumber(o.pose_turns) or 1
    d.look=turns==2 or (turns==1 and floor(seed/7)%4~=0)
    local crawl=mode==1 and (tonumber(o.crawl_reactions) or 1) or 0
    if site=="chest" then d.spit=o.chest_blood~=false end
    if site=="throat" or (site=="chest" and (crawl==0 or (crawl==1 and floor(seed/37)%2==0))) then
        d.grip=site
    else
        d.motion=site
        d.stationary=crawl==0
        d.pronePull=(site=="chest" and crawl>0) or nil
    end
    d.turnSide=mode==1 and crawl>0 or nil
end

-- A small closed grip, with fingers pointed in toward the collar. Use
-- the open hand's own midtone, including gloves and rolled sleeves.
local fingers={
    ".........##....",
    "....#####hh#...",
    "..##hhhhhhm#...",
    ".#hmmmmmmmm#...",
    "..##ssmmmmm#...",
    ".#hhhhmmmmm#...",
    ".#mmssmmmmm##..",
    "..#hhmmmmmmms#.",
    "..#mssmmmmmss#.",
    "...#hmmmmsss#..",
    "....####sss#...",
    "........###...."
}
local function bentArm(src,dy,throat)
    local face=throat=="face"
    local top=face and 12 or 20
    -- Three fixed elbow and wrist placements, in the 94 x 116 front view.
    -- Sample the upper sleeve and cuff separately to keep insignia and camo.
    local data=love.image.newImageData(36,53-top)
    local function pixel(x,y,...)
        data:setPixel(x-36,y-top,...)
    end
    local function sleeve(ax,ay,bx,by,r1,r2,u1,u2)
        local dx,dy2=bx-ax,by-ay
        local len=math.sqrt(dx*dx+dy2*dy2)
        for y=top,52 do for x=36,71 do
            local along=((x-ax)*dx+(y-ay)*dy2)/len
            local t=max(0,min(1,along/len))
            local across=((y-ay)*dx-(x-ax)*dy2)/len
            local radius=r1+(r2-r1)*t
            local d=(along-len*t)^2+across^2
            if d<=radius^2 then
                if d>(radius-1.15)^2 then pixel(x,y,.079,.073,.062,1)
                else
                    local sx=floor(u1+(u2-u1)*t+.5)
                    local sy=37+floor((sx-62)*.095+across*2.5/radius+.5)
                    local r,green,b,a=src:getPixel(sx,sy+dy)
                    if a<.82 then r,green,b=src:getPixel(sx,37+dy) end
                    local factor=1-.22*math.abs(across/radius)
                    pixel(x,y,r*factor,green*factor,b*factor,1)
                end
            end
        end end
    end
    local ex,ey=face and 66 or 65,face and 35 or throat and 43 or 47
    local wx,wy=face and 54 or throat and 52 or 51,face and 24 or throat and 32 or 44
    sleeve(59,34,ex,ey,5.1,4.8,62,69)
    sleeve(ex,ey,wx,wy,4.7,4,69,76)
    local r,gc,b=src:getPixel(82,37+dy)
    local ink={["#"]={.08,.065,.055,1},m={r,gc,b,1},s={r*.72,gc*.67,b*.66,1},
        h={min(1,r*1.09+.04),min(1,gc*1.09+.04),min(1,b*1.09+.04),1}}
    for row,line in ipairs(fingers) do
        for col=1,#line do
            local color=ink[line:sub(col,col)]
            if color then pixel(wx-13+col,wy-9+row,unpack(color)) end
        end
    end
    local arm=g.newImage(data);data:release()
    return arm
end
local function buildPoses(img)
    local w,h=img:getDimensions()
    -- Native dead frames, taller officer frames and RealUniform's padded
    -- canvas. Leave unrelated shapes and replacement art alone.
    if w~=94 or h<116 or h>124 then return end
    local dy=h==124 and 5 or h-116
    local c=g.newCanvas(w,h)
    g.setCanvas(c);g.origin();g.setScissor();g.setShader();g.setStencilTest()
    g.setBlendMode("replace","premultiplied");g.clear(0,0,0,0);g.setColor(1,1,1,1);g.draw(img)
    g.setCanvas()
    local data=c:newImageData();c:release()
    for _,p in ipairs({{42,13},{46,33},{64,37},{73,38},{82,37}}) do
        if select(4,data:getPixel(p[1],p[2]+dy))<.55 then data:release();return end
    end
    local f={dy=dy,throat=bentArm(data,dy,true),chest=bentArm(data,dy,false),face=bentArm(data,dy,"face")}
    -- Leave the far arm, belt, shoulders and legs exactly where they are.
    for y=27+dy,48+dy do
        for x=62,93 do data:setPixel(x,y,0,0,0,0) end
    end
    f.front=g.newImage(data)
    -- Reflect the profile about the neck. Keep the helmet, chinstrap and
    -- face together, and stop above the jacket and shoulder patches.
    for y=0,26+dy do
        local left=y<24+dy and 21 or 36
        for x=left,44 do
            local r,gc,b,a=data:getPixel(x,y)
            data:setPixel(x,y,data:getPixel(90-x,y))
            data:setPixel(90-x,y,r,gc,b,a)
        end
    end
    f.turned=g.newImage(data)
    data:release()
    return f
end
local poses=weak()
local function frameAt(d,img,previewTime)
    if not d.grip or d.interrupted or d.hits or d.sever then return img end
    if not previewTime and (not d.born or tonumber(options().poses)==0) then return img end
    local age=previewTime or (elapsed()-d.born)
    local t=age-.12
    local duration=d.hold or 2
    if t<0 or t>=duration then return img end
    -- Fixed cels only. There is no intermediate arm angle or body movement.
    local left=d.look and ((t>=duration*.24 and t<duration*.45)
        or (t>=duration*.67 and t<duration*.86))
    if poses[img]==nil then poses[img]=safe(saved,buildPoses,img) or false end
    local f=poses[img]
    if not f or not f[d.grip] then return img end
    local grip=d.grip
    if d.sequence then
        local beat=t%4.1
        local turned=d.look and t%4.9>=1.1 and t%4.9<2.6 and t<duration*.91
        if t>=duration-1.1 then grip="chest"
        elseif grip=="chest" and beat>=.85 and beat<2.15 then grip="face"
        elseif grip=="throat" and t%6.6>5.6 then grip="chest" end
        return turned and f.turned or f.front,f[grip],f.dy,turned,grip=="face" and 12 or 20,grip
    end

    if duration>=4 then
        -- On the last held frame the raised hand falls to the chest.
        -- No interpolation, and no change to the one-to-three-second poses.
        if grip=="throat" and t>=duration-.64 then grip="chest" end
        left=d.look and ((t>=.55 and t<1.15) or (t>=2.2 and t<duration-.44))
    end
    return left and f.turned or f.front,f[grip],f.dy,left,20,grip
end

-- Fixed elbow and wrist coordinates on the fallen pose. Build the arms
-- from the uncut sleeve and hand colors, but ONLY draw intact limbs.
-- The separate layer lets a hand cover a wound without covering debris.
local cells=weak()
local function elbowLayer(src,dy,which,pose,cut)
    local layer=love.image.newImageData(94,80)
    local useLeft=false
    local function segment(ax,ay,bx,by,r1,r2,u,v)
        local dx,dy2=bx-ax,by-ay
        local length=math.sqrt(dx*dx+dy2*dy2)
        for y=max(0,min(ay,by)-6),min(75,max(ay,by)+6) do
            for x=max(0,min(ax,bx)-6),min(93,max(ax,bx)+6) do
                local p=((x-ax)*dx+(y-ay)*dy2)/length
                local t=max(0,min(1,p/length))
                local q=((y-ay)*dx-(x-ax)*dy2)/length
                local radius=r1+(r2-r1)*t
                local dist=(p-length*t)^2+q*q
                if dist<=radius*radius then
                    if dist>(radius-1.22)^2 then layer:setPixel(x,y,.07,.063,.056,1)
                    else
                        local sx=floor(u+(v-u)*t+.5)
                        local sy=37+floor((sx-62)*.095+q*2.1/radius+.5)
                        if useLeft then
                            sx=90-sx
                            sy=floor(34+(28-sx)*.68+q*2/radius+.5)
                        end
                        local r,gc,b,a=src:getPixel(sx,sy+dy)
                        if a<.6 then r,gc,b=src:getPixel(64,37+dy) end
                        local sh=1-.23*math.abs(q/radius)
                        layer:setPixel(x,y,r*sh,gc*sh,b*sh,1)
                    end
                end
            end
        end
    end
    local function hand(cx,cy,right,blood)
        local r,gc,b=src:getPixel(82,37+dy)
        local palette={["#"]={.07,.064,.06},h={min(1,r*1.12),min(1,gc*1.12),min(1,b*1.12)},
            m={r,gc,b},s={r*.6,gc*.6,b*.6}}
        for j,row in ipairs(fingers) do for i=1,#row do
            local tone=palette[row:sub(i,i)]
            if tone then
                local x,y=cx+(right and i-8 or 8-i),cy+j-6
                if blood and i<6 and j>5 then layer:setPixel(x,y,.34,.033,.016,1)
                else layer:setPixel(x,y,tone[1],tone[2],tone[3],1) end
            end
        end end
    end
    local function arm(right,ex,ey,wx,wy,hx,hy,stump)
        useLeft=not right
        segment(right and 60 or 30,34,ex,ey,5.5,4.8,62,69)
        segment(ex,ey,wx,wy,4.6,4,69,76)
        if stump=="open" then
            -- Plant an open palm. Rotate the source hand by a quarter turn
            -- and mirror it on the other side. Keep the thumb inward.
            for x=77,93 do for y=29,46 do
                local r,gc,b,a=src:getPixel(x,y+dy)
                if a>.33 then
                    local xx=wx+(right and y-38 or 38-y)
                    local yy=wy-(x-78)
                    if yy>=0 and xx>=0 and xx<94 then layer:setPixel(xx,yy,r,gc,b,a) end
                end
            end end
        elseif stump then
            for i=-3,3 do for j=-2,2 do layer:setPixel(wx+i,wy+j,.29+(i*j%4)*.08,.012,.018,1) end end
        else hand(hx,hy,right,which~="chest" and pose>1) end
    end
    local function brace(right)
        local x=right and 90 or 0
        local sign=right and -1 or 1
        local ex=pose==1 and 17 or pose==2 and 15 or 20
        local ey=pose==1 and 30 or pose==2 and 38 or 45
        local wx=pose==1 and 12 or pose==2 and 11 or 12
        local wy=pose==1 and 19 or pose==2 and 27 or 34
        arm(right,x+sign*ex,ey,x+sign*wx,wy,x+sign*wx,wy-4,"open")
    end
    local right=which:sub(-1)=="R"
    if which=="prone" then
        local function reach(r,n)
            local function xp(x) return r and 90-x or x end
            local height=n==1 and 30 or n==2 and 37 or 46
            arm(r,xp(n==1 and 18 or 13),height,xp(n==1 and 23 or 14),height-14,nil,nil,"open")
        end
        reach(false,pose<=3 and pose or 3)
        reach(true,pose>3 and pose-3 or 3)
    elseif which=="belly" or which=="throat" or which=="rollChest" then
        local y=which=="throat" and 26 or which=="belly" and 53 or 42
        local l=pose==1
        arm(l,l and 65 or 25,which=="throat" and 40 or 49,l and 52 or 39,y,l and 47 or 44,y)
        arm(not l,l and 26 or 64,which=="throat" and 43 or 51,l and 37 or 53,y+6,l and 42 or 49,y+6)
    elseif which=="chest" then
        brace(false)
        if pose==4 then arm(true,66,35,53,22,48,20) else arm(true,67,47,51,44,46,42) end
    elseif which=="legL" or which=="legR" then
        brace(not right)
        local side=right and 1 or -1
        -- Contact the upper thigh, just above a missing leg if severed.
        arm(right,45+side*20,cut and 49 or 51,45+side*13,cut and 62 or 67,45+side*10,cut and 65 or 71)
    else
        local wrist=which=="handL" or which=="handR"
        if wrist then
            if right then arm(true,65,47,52,48,nil,nil,true)
            else arm(false,25,47,38,48,nil,nil,true) end
        end
        if not cut and not wrist then brace(right) end
        if pose==1 then brace(not right)
        elseif right then
            if wrist then arm(false,32,48,44,48,49,47)
            else arm(false,41,43,54,38,59,36) end
        elseif wrist then arm(true,58,48,46,48,41,47)
        else arm(true,49,43,36,38,31,36) end
    end
    local out=g.newImage(layer);layer:release()
    return out
end
local function prepareCell(img,source,which,pose)
    local w,h=img:getDimensions()
    if w~=94 or h<116 or h>124 then return end
    local dy=h==124 and 5 or h-116
    local data=readSprite(img)
    local src=readSprite(source)
    local f={dy=dy,arm=elbowLayer(src,dy,which,pose,img~=source)}
    src:release()
    -- Keep any existing torn edges on the side missing an arm.
    for y=28,55 do
        if which~="armL" then
            for x=0,(y<49 and 29 or 18) do data:setPixel(x,y+dy,0,0,0,0) end
        end
        if which~="armR" and y<=47 then
            for x=62,93 do data:setPixel(x,y+dy,0,0,0,0) end
        end
    end
    f.front=g.newImage(data)
    for y=0,26+dy do for x=(y<24+dy and 21 or 36),44 do
        local r,gc,b,a=data:getPixel(x,y)
        data:setPixel(x,y,data:getPixel(90-x,y))
        data:setPixel(90-x,y,r,gc,b,a)
    end end
    f.turned=g.newImage(data);data:release()
    return f
end
local function motionCell(d,img,source,pose,left)
    local cache=cells[img] or {};cells[img]=cache
    local name=d.motion..pose
    if cache[name]==nil then cache[name]=safe(saved,prepareCell,img,source,d.motion,pose) or false end
    local f=cache[name]
    if f then return left and f.turned or f.front,f.arm,f.dy end
    return img
end
local function cough(left,step,dy,h)
    if not step or not dy then return end
    local side=left and -1 or 1
    local mx=(left and 40 or 51)-47
    local my=20+dy-h/2
    for j=1,8 do
        local t=step*.31
        local x=mx+side*t*(12+j*2.3)
        local y=my+(j%4-1.5)*5*t+12*t*t-6*t
        g.setColor(.36+.045*(j%4),.006,.017,.96)
        g.circle("fill",x,y,1.15+(j%3)*.44)
        if j%2==1 then g.setLineWidth(1.2);g.line(x,y,x-5*side,y-1.4) end
    end
end
local function dragMarks(d,n)
    if n<=0 or fx.ground<=0 then return end
    for j=0,n,3 do
        local w=3+sin(j+d.seed)*1.2
        g.setLineWidth(w);g.setColor(.25,.01,.013,.56*fx.ground)
        g.line(-10+sin(j*.2),5-j,9,4-j)
        if j%2==0 then stain(10+2*sin(j),13-j,4,d.seed+j,.56) end
    end
    if d.spit and n>=16 then
        local side=d.look and -1 or 1
        for j=1,5 do stain(side*(17+3*j),-39+j*1.4,1+j%3,d.seed+j,.84) end
    end
end

local cheek={{0,0,1.55},{1.3,.6,1.34},{1.8,2.1,1.48},{3.7,3.4,1.12},
        {4.8,3.6,.84},{6.6,4.9,1.58},{8,6.9,1.3},{9.6,7.4,.8}}
-- Fixed cels, with a short run along the cheek and a few separate drops.
local function mouth(d,left,dy,h,t)
    if not d.spit or not dy or not d.sequence or d.hits or d.sever or t<.7 then return end
    local side=left and -1 or 1
    local x=(left and 40 or 51)-47
    local y=20+dy-h/2
    local phase=(t-.7)%4.1
    local n=min(8,1+floor((t-.7)*5))
    if n>4 then stain(x+side*11,y+8,1.5+min(5,floor(t*.8)),d.seed+4,.74) end
    for i=1,n do
        local p=cheek[i]
        local a,b=x+side*p[1],y+p[2]
        g.setColor(.21,.006,.009,.93);g.circle("fill",a,b,p[3])
        g.setColor(.55,.032,.023,.91);g.circle("fill",a,b-.28,p[3]*.62)
    end
    if n==8 then
        for j=1,7 do
            local a=d.seed+j*2.4
            g.setColor(.34,.014,.008,.81)
            g.circle("fill",x+side*(10+j*1.65),y+6+sin(a)*5,.36+j%3*.28)
        end
    end
    if phase<.55 and t<d.hold*.8 then cough(left,1+floor(phase*5),dy,h) end
end

local function ballistic(d,k,previewTime)
    local img=agedBody(d,k)
    if not img then return end
    local w,h=img:getDimensions()
    -- Jacket perforations persist. Age the skin before splitting the
    -- sprite so a missing limb never grows back during a stage change.
    local parts=d.style and split(img,d.style)
    local style=parts and parts[1] and parts[2] and d.style
    local main=removePieces(d,parts and style and parts[1].img or img)
    local n,pose,left,spit=struggle(d,previewTime)
    local body,arm,dy,handY,grip
    if pose then body,arm,dy=motionCell(d,main,img,pose,left)
    elseif d.motion then body=main
    else body,arm,dy,left,handY,grip=frameAt(d,main,previewTime) end
    local ax,ay=pose and 0 or 36,pose and 0 or handY or 20
    local age=previewTime or (d.born and elapsed()-d.born) or 100
    local site=sites[style] or points[d.zone]
    local x,y=(site[1]/94-.5)*w,(site[2]/116-.5)*h
    -- The initial beat and the hold use the original reaction cels.
    -- Only change frames when the reaction finishes or is interrupted.
    if d.rest and not arm and (not d.hold or age>=d.hold+.12 or d.interrupted or d.hits or d.sever) then
        local rest=fallen.image(d,body)
        if rest~=body then
            body=rest
            local u,v=fallen.point(d,site[1],site[2])
            x,y=u-47,v+(h==124 and 5 or h-116)-h/2
        end
    end
    local exit=style==9 or style==14
    local radius=d.fragKind and not style and 2 or style and (exit and 3.9 or (style>=10 and 13 or (style==5 or style==6) and 6.5 or 10)) or
        (d.shot=="9mm" and 1.6 or d.shot=="pistol" and 2.1 or 2.9)
    local dir=d.angle-d.rotation
    local side=x<0 and -1 or 1
    backPool(d,x,y)
    if n>0 then dragMarks(d,n) end
    fx.stump(d,age)
    stain(x+side*5,y+4,radius*1.8+1,d.seed,.86)
    g.push();g.translate(x,y);g.rotate(dir)
    local scale=min(1.23,radius/8)
    g.scale(scale,scale);spray(d.seed,false);g.pop()
    if n>0 then g.translate(0,-n) end
    local action,step,roll=fx.action(d,age,false)
    if not action and d.extended and (d.stopped or not d.hold or age>=d.hold-.9) then fx.releasePose(d) end
    if action then
        g.push();g.translate(2,3);fx.cel(d,main,img,action,step,roll,true,false,k);g.pop()
        fx.cel(d,main,img,action,step,roll,false,false,k)
        if not style or exit then return end
    else
    local cx,cy=body:getWidth()/2,body:getHeight()/2
    g.setColor(.04,.03,.02,.42);g.draw(body,2,3,0,1,1,cx,cy)
    if arm then g.draw(arm,ax+2-w/2,ay+3+dy-h/2) end
    g.setColor(1,1,1,1);g.draw(body,0,0,0,1,1,cx,cy)
    fx.kit(d,(d.rest or 0)>=4,0,-14)
    local flow=blood.flow(d,x,y)
    if style==10 or style==11 then flow=-pi*.5 end
    local posed=body:getWidth()~=w
    if not d.fragKind or style then blood.mark(body,x,y,blood.width(d,style),d.seed,flow,k) end
    if d.fragKind then frag.draw(d,body,k,posed,h) end
    blood.follow(d,body,k,posed)
    if d.hold and not arm and age>=.8 and w==94 and h>=116 and h<=124 then
        local motion=d.motion
        local handLeft=motion=="legL" or motion=="armR" or motion=="handR"
        local px,py=fallen.palm(d,handLeft,posed)
        blood.mark(body,px-47,py+(h==124 and 5 or h-116)-h/2,4.4,d.seed+19,handLeft and 0 or pi,k)
    end
    if d.spit and age>=.7 and arm and options().chest_blood~=false then
        blood.mark(body,(left and 40 or 51)-47,20+dy-h/2,6,d.seed+3,left and 1.0 or 2.06,k)
    end
    if spit then cough(left,spit,dy,h) end
    if k<1 and arm then mouth(d,left,dy,h,age) end
    if d.fragKind and not style then
        if arm then
            g.setColor(1,1,1,1);g.draw(arm,ax-w/2,ay+dy-h/2)
            blood.hand(arm,d,ax,ay,w,h,pose,grip,k,dy)
        end
        return
    end
    if k>=1 and (not style or exit) then return end
    if k<1 then stain(x,y,radius*(exit and .94 or 1.12),d.seed,.7) end
    if not style or exit then
        g.setColor(.08,.006,.008,.98)
        g.ellipse("fill",x,y,radius*.48,radius*.58)
        g.setColor(.63,.045,.032,.98)
        g.ellipse("fill",x+radius*.21,y+radius*.42,radius*.26,radius*.13)
        -- Put the hand over the wound. The same wound is visible again at rest.
        if arm then
            g.setColor(1,1,1,1);g.draw(arm,ax-w/2,ay+dy-h/2)
            blood.hand(arm,d,ax,ay,w,h,pose,grip,k,dy)
        end
        return
    end
    -- Streaks of torn cloth and short runoff at the exposed edge.
    for j=1,k<1 and 9 or 0 do
        local a=j*2.399+d.seed
        local r=radius*(.16+.06*j)
        local sx,sy=x+cos(a)*r,y+sin(a)*r
        g.setLineWidth(1.1+j%3*.29)
        g.setColor(.29+.057*(j%5),.012,.018,.88)
        g.line(sx,sy,sx+cos(dir)*j*.87,sy+sin(dir)*j*.87)
        g.setColor(.12,.005,.011,.83);g.circle("fill",sx,sy,1.05)
    end
    if arm then
        g.setColor(1,1,1,1);g.draw(arm,ax-w/2,ay+dy-h/2)
        blood.hand(arm,d,ax,ay,w,h,pose,grip,k,dy)
    end
    if style==4 and options().trauma~=false and k<1 and fx.ground>0 then
        local n=max(0,min(28,floor(age*4)))
        local direction=d.seed%2==0 and -1 or 1
        local reach=n*.72
        g.setColor(.28,.008,.011,.91);g.setLineWidth(2.4)
        g.line(x,y+5,x+direction*reach*.6,y-1,x+direction*reach,y+reach*.32)
        stain(x+direction*reach,y+reach*.32,3+n*.22,d.seed+8,.83)
    end
    end
    -- Fragments stay at the point of impact as the casualty pulls away.
    if n>0 then g.translate(0,n) end
    for i=2,4 do
        local p=parts[i]
        if p then
            local a=dir+sin(i*9+d.seed)*.74
            local dist=d.spread*(style>=10 and 60 or 32+i*5)
            local px,py=p.x-w/2+cos(a)*dist,p.y-h/2+sin(a)*dist
            local spin=sin(d.seed+i*5.7)*3.2
            if style==4 and i==2 and options().trauma~=false then
                local f=min(1,max(0,floor(age*9)/4))
                local side=d.seed%2==0 and 1 or -1
                px=p.x-w/2+side*f*48*d.spread
                py=p.y-h/2+f*13-sin(f*math.pi)*15
                spin=f*side*1.9
            end
            stain(px,py,min(10,math.sqrt(p.n)*.39),d.seed+i,.82)
            g.setColor(.05,.04,.03,.32);shard(p,style,i,px+1,py+2,spin,d.seed)
            g.setColor(1,1,1,1);shard(p,style,i,px,py,spin,d.seed,k)
            if options().trauma~=false and k<1 and (style==10 or style==11) and i==2 and d.seed%9==0 then
                local tx,ty=project(p,px,py,spin,site[1]*w/94,70*h/116)
                tissue(x,y-n,tx,ty,d.seed,false)
            end
        end
    end
end
-- Fragment directions are separated in local space even on a direct
-- impact. Ground position, height and spin use the same discrete clock.
local function blast(d,k,previewTime)
    local img=agedBody(d,k)
    if not img then return end
    local parts=split(img,d.style)
    if not parts then return end
    local w,h=img:getDimensions()
    local age=previewTime or (d.born and max(0,elapsed()-d.born)) or 5
    local power=d.kick or 0
    stain(0,0,35,d.seed,.9)
    spray(d.seed,true)
    local tx,ty
    local linked=options().trauma~=false and d.style~=20 and d.seed%9==0 and power<1.18
    local start=(d.away and d.away-d.rotation or d.seed*2.399)+sin(d.seed*3)*.25
    for i=1,(d.style==20 and 8 or 4) do
        local p=parts[i]
        if p then
            local vx,vy=p.x-w*.5,p.y-h*.5
            local dist=(i==1 and 18 or 40+i*8)*d.spread
            local a=math.atan2(vy,vx)+sin(i+d.seed)*.42
            local spin=sin(i*7.2+d.seed)*(i==1 and .7 or 2.4)
            local rise,t=0,1
            if power>0 then
                local flight=(.54+.055*i+(d.seed%4)*.036)*math.sqrt(power)
                t=min(1,floor(age*14)/14/flight)
                local carry=1-(1-t)^1.55
                local hop=min(1,max(0,(age-flight)*4.5))
                hop=floor(hop*4)*.25
                rise=(i==1 and 30 or 44)*power*4*t*(1-t)+7*4*hop*(1-hop)
                local distance=(i==1 and 49 or 74+((i*13+d.seed)%21))
                dist=min(131*d.spread,distance*power*d.spread)*(carry+.057*hop)
                a=start+(i-1)*pi*(d.style==20 and .25 or .5)+sin(i*4.6+d.seed)*.15
                if linked and i==2 then a=start+.86 end
                spin=(i%2==1 and 1 or -1)*(i==1 and 1.25 or 3.4+sin(d.seed+i)*1.9)*(t+.07*hop)
            elseif linked and i==2 then dist=dist*.48 end
            local x,y=vx+cos(a)*dist,vy+sin(a)*dist
            local ox,oy=-sin(d.rotation)*rise,-cos(d.rotation)*rise
            if t>=1 then stain(x-6*cos(a),y-6*sin(a),i==1 and 22 or 13,d.seed+i,.79) end
            g.setColor(.06,.04,.03,.44/(1+rise*.036))
            shard(p,d.style,i,x+2,y+3,spin,d.seed)
            x,y=x+ox,y+oy
            g.setColor(1,1,1,1)
            shard(p,d.style,i,x,y,spin,d.seed,k)
            if linked and k<1 then
                local v=(d.style==1 and 65 or d.style==2 and 53 or 74)*h/116
                if i==1 then tx,ty=project(p,x,y,spin,.47*w,v-2)
                elseif i==2 and tx then
                    local bx,by=project(p,x,y,spin,(d.style==2 and .45 or .37)*w,v+2)
                    if (tx-bx)^2+(ty-by)^2<112^2 then tissue(tx,ty,bx,by,d.seed,d.style~=3) end
                end
            end
        end
    end
end

-- Flame progression is cosmetic. Damage, death timing, voice, rewards and
-- survival are still decided by the game. Only movement is optionally held.
local active,flamer,remains,marks,broken=weak(),weak(),weak(),weak(),weak()
local function light(s,viewing)
    if type(s)~="table" or not valid(s.x,s.y) or options().burns==false then return end
    if active[s] then return active[s] end
    local d=identity(s)
    if not picture(d) then return end
    d.x,d.y,d.rotation,d.size=s.x,s.y,tonumber(s.rotation) or 0,5.1
    d.seed,d.burn=roll(s.x,s.y,s.id),true
    d.reaction="down"
    -- One timer per ignition. Fire damage can arrive before the first AI tick.
    d.runner=((tonumber(s.health) or 0)>10 or (flamer[s] or -1)>=clock) and s.inVehicle~=1 and s.inVehicle~=true
        and s.pinned~=true and (tonumber(s.pinned) or 0)==0
    d.begin=clock
    safe(cover.bind,d,d.x,d.y)
    active[s]=d
    if not viewing and fx.fireCall then safe(fx.fireCall,s,d) end
    return d
end
local tongues={}
local function tongue(frame)
    if tongues[frame] then return tongues[frame] end
    local data=love.image.newImageData(32,48)
    local noise=love.math.noise
    local phase=frame*.27
    for y=0,47 do
        local rise=(41-y)/41
        local lean=7*rise*sin(phase+rise*8)
        for x=0,31 do
            local u=(x-16-lean)/15
            local n=noise(x*.16,(y+frame*3)*.089,phase*.32)
            local small=noise(x*.36,y*.18+phase,phase)
            local heat=.68-math.abs(u)*.68-max(0,rise)*.77+(.74*n+.26*small-.5)*.95
            heat=heat-max(0,-rise)*4
            if heat>-.11 then
                local a=min(1,(heat+.11)*3.6)*min(1,y*.21)*min(1,(47-y)*.3)
                local v=min(1,max(0,heat*2.2))
                data:setPixel(x,y,1,.45+.48*v,.04+.32*v*v,.89*a)
            end
        end
    end
    local img=g.newImage(data);data:release()
    tongues[frame]=img;return img
end
local function flicker(x,y,h,t,i)
    local a=.17*sin(t*9+i)
    g.setColor(1,1,1,.93)
    g.draw(tongue(floor(t*15+i)%17),x,y,a,h/40,h/38,16,40)
end
local ash=weak()
local function charred(img)
    if ash[img] then return ash[img] end
    local w,h=img:getDimensions()
    if w>1024 or h>1024 then return img end
    local data=saved(function()
        local c=g.newCanvas(w,h)
        g.setCanvas(c); g.origin();g.setShader();g.setStencilTest();g.setScissor()
        g.setBlendMode("replace");g.clear(0,0,0,0);g.setColor(1,1,1,1);g.draw(img)
        g.setCanvas()
        local pixels=c:newImageData();c:release();return pixels
    end)
    data:mapPixel(function(x,y,r,green,b,a)
        if a<.02 then return 0,0,0,0 end
        local m=love.math.noise(x*.19,y*.22)
        local f=love.math.noise(x*1.31,y*2.51)
        local l=(r+green+b)/3
        local v=.017+min(l,.39)*.39+(f-.5)*.083+(m-.5)*.115
        if f>.78 and m>.55 and l>.14 then v=v+.18 end
        return max(.018,v*1.05),max(.016,v*.99),max(.014,v*.94),a
    end)
    local out=g.newImage(data);data:release();ash[img]=out
    return out
end
local fireSpots={{-9,-15},{13,-14},{-2,-26},{-18,-20},{8,-6},{-9,1},{-3,-9},
    {-24,-11},{21,-16},{11,11},{-8,15},{-4,-36},{-2,4},{-11,-28},{6,-19},{17,22},{-30,-11},{28,-16},{-35,-8},{32,-15}}
-- Fixed cels share the same sleeve and hand shapes as the gunshot sequence.
-- Quantize flames and smoke too. The final pose is a charred copy of the kit.
local function burn(d,t,k)
    local img=picture(d)
    if not img then return end
    local w,h=img:getDimensions()
    local live=k==nil
    t=floor(max(0,t)*6)/6
    local finish=fx.burnEnd(d)
    local stage=live and min(2,t) or t*3.5/finish
    local power=live and min(1,.23+t*.7) or min(1,.23+t*.7,max(0,(finish+1.6-t)*.65))
    local ca,sa=cos(d.rotation),sin(d.rotation)
    g.translate(d.x,d.y);g.scale((tonumber(d.size) or 5.1)/10)
    local exposed=k and k>0 and phase(k)>=6
    local body,arm,ay=img
    if stage>=3.5 then
        body=removePieces(d,exposed and agedBody(d,k,charred(img)) or charred(img))
        body=fallen.image(d,body)
        w,h=body:getDimensions()
    elseif stage>=.16 then
        if poses[img]==nil then poses[img]=safe(saved,buildPoses,img) or false end
        local f=poses[img]
        if f then
            local pose=(t*(live and 1 or 1.28+d.seed%8*.09))%3.5
            local grip=pose<.84 and "face" or pose<1.5 and "throat" or
                pose<2.34 and "face" or "chest"
            body=(pose>=.67 and pose<1.67 or pose>=2 and pose<2.68) and f.turned or f.front
            arm=f[grip];ay=(grip=="face" and 12 or 20)+f.dy
        end
    end
    local tint=stage>=3.5 and 1 or stage>=2.67 and .37 or stage>=1.5 and .6 or stage>=.5 and .84 or 1
    g.push();g.rotate(d.rotation)
    g.setColor(.04,.03,.02,.46)
    g.draw(body,2,3,0,1,1,w/2,h/2)
    if arm then g.draw(arm,38-w/2,ay+3-h/2) end
    g.setColor(tint,tint,tint,1);g.draw(body,0,0,0,1,1,w/2,h/2)
    if arm then g.draw(arm,36-w/2,ay-h/2) end
    if not live then blood.follow(d,body,k,w~=img:getWidth()) end
    g.pop()
    if not live and t>=finish+1.6 then return end
    for i,p in ipairs(fireSpots) do
        local x,y=p[1]*ca-p[2]*sa,p[1]*sa+p[2]*ca
        local a=i*9+d.seed
        if i<=power*#fireSpots+1 and power>0 then
            local height=(12+power*26)*(.78+.21*sin(t*17+a)+.1*sin(t*29-a))
            flicker(x,y,height*min(1,power*3),t,a)
        end
        local f=(t*1.2+i*.61)%1
        local fade=live and 1 or min(1,max(0,(finish+1.6-t)*.7))
        g.setColor(.14,.13,.115,fade*(1-f)*.32)
        g.circle("fill",x+16*f+4*sin(t*4+a),y-f*62-10,4+f*10)
        g.setColor(1,.56,.11,fade*(1-f))
        g.circle("fill",x+8*sin(t*4+a),y-f*48,1.25)
    end
end
-- A negative ground age means the last upright frames still need drawing.
-- Store only an offset on the decal, never a reference to a dead soldier.
fx.runTime=2.4
local function fireAge(d)
    local age=max(0,clock-d.begin)
    if d.runner and not cover.on(d) and not d.interrupted then
        return min(2,age-fx.runTime)
    end
    return min(2,age)
end

-- Live casualties use transient poses only. MnB's medic threshold is ten
-- health. A bandage can stop bleeding without getting the patient up.
local patients=weak()
-- Death may be reported a tick after the engine stopped drawing the
-- patient. Retain only that soldier's visual identity through the swap.
cover.last=weak()
function cover.identity(s)
    local prior=cover.last[s]
    if not s.ruGunKit and prior and prior.id==s.id and cover.on(prior) and prior.shown then
        local f={mudCarry=prior.mudCarry or fx.carry(s),tag=prior.tag,kit=prior.kit,variant=prior.variant,art=prior.art,gsMountain=prior.gsMountain or s.gsMountain,gasLook=prior.gasLook or s.gasLook,
            mudFaction=prior.mudFaction,cSettled=true,mudWounds=s.mudWounds}
        sources[f]=sources[prior]
        return f
    end
    return identity(s)
end
local function isBleeding(s)
    local hp=tonumber(s.health)
    return hp and hp>0 and hp<=10 and s.dead~=1 and s.dead~=true
        and s.noBleed~=1 and s.noBleed~=true and s.gsCaptured~=true and s.gsCaptured~=1
        and (tonumber(s.onFire) or 0)<=0 and not active[s] and not broken[s]
        and s.state~="deadBBQ" and valid(s.x,s.y)
end
local function clearPatients()
    for s,d in pairs(patients) do
        if d.id~=s.id or not isBleeding(s) or tonumber(options().bleed_poses)==0 then
            if (tonumber(s.health) or 0)>0 and s.dead~=true and s.dead~=1 then cover.last[s]=nil end
            patients[s]=nil
        end
    end
end

-- Blast and wound reactions stay local to this battle. Detection uses the
-- game's stun and damage results, without writing to soldiers or rolling AI dice.
local nausea={}
do
    local marksKey="mud_and_gore_vomit"
    local episodes,last,damage,stuns=weak(),weak(),weak(),weak()
    local known,near,spills=weak(),{},weak()
    local ranges={artyexplosion=100,hvyexplosion=200,bombexplosion=100,
        howitzerexplosion=100,artillery=100,heavymortar=200,bomb=100}
    local weights={shot=.2,vehicle_gun=.2,melee=.2,mine=.6,gas=1,
        blast=.6,fragment=.6,shrapnel=.6}
    local function stunned(s)
        local n=max(tonumber(s.stunned) or 0,tonumber(s.stun) or 0,tonumber(s.stunTimer) or 0)
        if n>0 then return n end
        if s.stunned==true or s.stun==true or s.isStunned==true or s.isStunned==1
            or s.state=="stunned" or s.state=="stun" or s.state=="stuned" then return 1 end
        if s.stunned==nil and s.stun==nil and s.stunTimer==nil then return tonumber(s.stunTime) or 0 end
        return 0
    end
    local function eligible(s,down)
        if down then return isBleeding(s) end
        return s.dead~=1 and s.dead~=true and (tonumber(s.health) or 0)>10
            and (tonumber(s.onFire) or 0)<=0 and not active[s] and not broken[s]
            and s.gsCaptured~=true and s.gsCaptured~=1 and valid(s.x,s.y) and stunned(s)>0
    end
    local function chance(down)
        if down then return tonumber(options().downed_vomit) or 5 end
        return tonumber(options().stun_vomit) or 8
    end
    local function consider(s,down,weight,cause)
        local p=chance(down)
        if p<=0 or not eligible(s,down) then return end
        local prev=last[s]
        if prev and prev.id==s.id and clock-prev.time<18 then return end
        local seed=roll(s.x,s.y,s.id)+floor(clock*29)+(down and 17 or 0)
        local result=((seed*25173+13849)%65536)*100/65536
        local odds=p==100 and 100 or p*weight
        if options().trace then
            log("vomit "..cause.." id="..tostring(s.id).." chance="..odds.."% "..(result<odds and "selected" or "skipped"))
        end
        if result>=odds then return end
        last[s]={time=clock,id=s.id}
        episodes[s]={id=s.id,seed=seed,down=down,side=seed%2==0 and -1 or 1,
            start=clock+(down and .70 or .18)+(seed%6)*.055}
    end
    -- Record one exposure for a new blast. An explosion animation can
    -- remain in player.explosions for many frames after detonation.
    local function exposure(tag,x,y,range,time)
        if not valid(x,y) or chance(false)<=0 then return end
        local typical=ranges[norm(tag)]
        local radius=tonumber(range) or typical or 0
        if radius<=0 or tonumber(time)==0 or not (typical or
            (radius>=100 and (tonumber(time) or 0)>=7)) then return end
        near[#near+1]={x=x,y=y,r2=radius*radius,expires=clock+.35}
    end
    function nausea.blast(tag,x,y)
        fx.shock(tag,x,y)
        local def=QM.Explosions and QM.Explosions.defs and QM.Explosions.defs[tag]
        exposure(tag,x,y,def and def.stunRange,def and def.stunTime)
    end
    local function observeBlast(e)
        if type(e)~="table" or known[e] then return end
        known[e]=true
        fx.shock(e.tag,e.x,e.y,e)
        exposure(e.tag,e.x,e.y,e.stunRange,e.stunTime)
    end
    local function commit(s)
        local d=damage[s]
        if not d then return end
        damage[s]=nil
        local hp=tonumber(s.health)
        if s.id==d.id and hp and hp>0 and hp<=10 and d.hp>10 then
            consider(s,true,d.weight,d.kind)
        end
    end
    function nausea.observe(s,amount,source)
        if type(s)~="table" or type(source)~="table" then return end
        if damage[s] then commit(s) end
        if source.kind=="blast" then observeBlast(source.explosion) end
        local hp=tonumber(s.health)
        local weight=weights[source.kind]
        if not weight or not hp or hp<=10 or (tonumber(amount) or 0)<=0 or chance(true)<=0 then return end
        local e=type(source.explosion)=="table" and source.explosion or nil
        local tag=norm((e and e.tag) or source.weapon)
        if ranges[tag] or tag=="mortarexplosion" or tag=="mortar" then weight=1 end
        damage[s]={hp=hp,id=s.id,weight=weight,kind=source.kind}
    end
    function nausea.current(s)
        local q=episodes[s]
        if not q then return end
        local age=clock-q.start
        if q.id~=s.id or age>=2.25 or chance(q.down)<=0 or not eligible(s,q.down) then
            episodes[s]=nil
        elseif age>=0 then
            q.age=age
            return q
        end
    end
    function nausea.reset()
        episodes,last,damage,stuns=weak(),weak(),weak(),weak()
        known,near,spills=weak(),{},weak()
        if player then
            for _,e in pairs(player.explosions or {}) do if type(e)=="table" then known[e]=true end end
            for _,s in pairs(player.deployedTroops or {}) do
                if type(s)=="table" then stuns[s]=stunned(s) end
            end
            for _,d in ipairs(player.qmDeco or {}) do if d.name==marksKey then spills[d]=true end end
        end
    end
    function nausea.shift(dx)
        for _,e in ipairs(near) do e.x=e.x-dx end
        for _,q in pairs(episodes) do if q.x then q.x=q.x-dx end end
    end
    function nausea.update()
        if not player or (player.gameState~=nil and player.gameState~=0) or (tonumber(pause) or 0)~=0 then return end
        for s in pairs(damage) do commit(s) end
        for _,e in pairs(player.explosions or {}) do observeBlast(e) end
        for i=#near,1,-1 do if clock>near[i].expires then table.remove(near,i) end end
        -- A fresh stun or a timer extension must coincide with a blast in
        -- range. Suppression, going prone and existing stuns alone do nothing.
        if chance(false)>0 then
            for _,s in pairs(player.deployedTroops or {}) do
                if type(s)=="table" and s.dead~=1 and s.dead~=true then
                    local value=stunned(s)
                    if #near>0 and value>(stuns[s] or 0) and valid(s.x,s.y) then
                        for _,e in ipairs(near) do
                            if (s.x-e.x)^2+(s.y-e.y)^2<=e.r2 then
                                consider(s,false,1,"stun")
                                break
                            end
                        end
                    end
                    stuns[s]=value
                end
            end
        end
        for s in pairs(episodes) do
            local q=nausea.current(s)
            if q and q.x and not q.placed and q.age>=.68 then
                local d=QM.Decals.add(marksKey,q.x,q.y,q.r,5,{seed=q.seed,born=elapsed()})
                if d then spills[d]=true end
                q.placed=true
            end
        end
        for d in pairs(spills) do
            if elapsed()-(d.born or 0)>36 then QM.Decals.remove(d);spills[d]=nil end
        end
    end
    -- Reuse the stepped timing of the other casualty sprites. The droplets
    -- leave the mouth in two short bursts and land on a single ground mark.
    local function patch(seed,t)
        if t<0 or t>=36 then return end
        g.push("all")
        local fade=min(1,(36-t)/8)
        local scale=t<.16 and .54 or t<.78 and .81 or 1
        g.scale(scale,scale)
        g.setColor(.18,.135,.053,.54*fade)
        g.ellipse("fill",1,1,12,7.5)
        for j=1,20 do
            local a=seed+j*2.4
            local x,y=cos(a)*(j<16 and 7 or 15),sin(a)*(j<16 and 4.2 or 10)
            local r=j<16 and 3+j%3 or 1.2
            g.setColor(.33+.034*(j%3),.295+.035*(j%4),.08,.91*fade)
            g.ellipse("fill",x,y,r*1.18,r*.8)
        end
        g.setColor(.52,.48,.145,.94*fade)
        g.ellipse("fill",-.7,0,7.3,3.8)
        for j=1,21 do
            local a=seed+j*2.15
            local r=j%3==0 and .83 or .54
            if j%3==1 then g.setColor(.28,.23,.045,.8*fade)
            else g.setColor(.8,.72,.36,.86*fade) end
            g.ellipse("fill",cos(a)*(1+j%10),sin(a)*(1+j%5),1.55*r,r)
        end
        g.pop()
    end
    function nausea.decal(d)
        g.push("all")
        g.translate(d.x,d.y);g.rotate(d.rotation);g.scale(.5)
        patch(d.seed,elapsed()-d.born)
        g.pop()
    end
    local function sprayFrame(q)
        local t=q.age
        local pulse=t<1.08 and t-.30 or t-1.13
        if pulse<0 or pulse>=.84 then return end
        local n=floor(pulse*10)
        local first=n<6 and 0 or (n-5)*2
        local last=min(5,n+1)
        local dx=q.down and 32 or 29
        local function point(k)
            local u=k/5
            return dx*u,10*u*u-6*sin(u*pi)
        end
        for layer=1,2 do
            for j=first,last-1 do
                local a,b=point(j)
                local c,e=point(j+1)
                local width=3.7-.27*j+sin(j*1.52+n)*.86
                if layer==1 then g.setColor(.245,.188,.06,.95)
                else g.setColor(.55,.5,.16,.99);width=width*.71 end
                g.setLineWidth(width)
                g.line(a,b,c,e)
            end
        end
        for j=first,last-1 do
            local x,y=point(j+.37)
            local jitter=sin(q.seed+j*2+n*4)
            g.setColor(.68,.62,.24,.94)
            g.ellipse("fill",x,y+jitter,1.5+jitter*.7,1.1)
            g.setColor(.36,.29,.065,.91)
            g.ellipse("fill",x-1,y+2*jitter,1.19,.86)
        end
        for j=1,11 do
            local k=(n+1)*.91-(j%5)*.57
            if k>0 and k<6 then
                local x,y=point(k)
                local a=q.seed+j*7.9
                g.setColor(.56+.067*(j%4),.5+.068*(j%4),.16+.045*(j%3),.99)
                g.ellipse("fill",x+sin(a)*k,y+cos(a)*1.93*k,1+j%3*.42,.73+j%3*.26)
            end
        end
    end
    -- Position in the current sprite's coordinates, before the game's
    -- half-scale transform. Short overhead and long prone frames differ.
    nausea.liveSpray=sprayFrame
    function nausea.draw(q,w,h,s)
        local profile=q.down and w==94 and h>=116 and h<=124
        local side=q.side
        local x,y,a
        if profile then
            x,y=(side<0 and -7 or 4),20+(h==124 and 5 or h-116)-h/2
            a=0
        else
            x,y=side*4,(h>115 and h/2-15 or 11)
            a=1.03
        end
        local reach=q.down and 32 or 29
        local u,v=x+side*(reach*cos(a)-10*sin(a)),y+reach*sin(a)+10*cos(a)
        if s and not q.placed then
            local r=tonumber(s.rotation) or 0
            q.x=s.x+.5*(u*cos(r)-v*sin(r))
            q.y=s.y+.5*(u*sin(r)+v*cos(r))
            q.r=r+side*a
        end
        g.push("all")
        g.translate(x,y);g.scale(side,1);g.rotate(a)
        if not s then
            g.push();g.translate(reach,10);patch(q.seed,q.age-.68);g.pop()
        end
        sprayFrame(q)
        if q.age>=.3 and q.age<2.04 then
            g.setColor(.56,.49,.115,.89)
            g.ellipse("fill",1,1,2,1.35)
            if q.age>1.54 then g.circle("fill",3,3,.91) end
        end
        g.pop()
    end
    function nausea.frame(s,img,q,drawn)
        local w,h=img:getDimensions()
        g.translate(s.x,s.y);g.rotate(tonumber(s.rotation) or 0);g.scale(.5)
        if not drawn then g.draw(img,0,0,0,1,1,w/2,h/2) end
        if q.down and w==94 and h>=116 and h<=124 then q.side=1 end
        nausea.draw(q,w,h,s)
        return true
    end
end

-- One movement clock, independent of rendering. Only living, untreated
-- casualties change map coordinates. Dead reactions use local offsets.
do
    local function site(s,d)
        local last=s.mudWounds and s.mudWounds:sub(-5,-5)
        return ({["1"]="armL",["2"]="armR",["3"]="chest",["4"]="belly",
            ["5"]="legL",["6"]="legR"})[last] or (d.seed%3==0 and "throat" or "belly")
    end
    function fx.patient(s)
        local d=patients[s]
        if d and d.id==s.id then return d end
        d=identity(s)
        d.id,d.seed,d.start=s.id,roll(s.x,s.y,s.id),clock
        d.motion="chest"
        d.period=5.5+(d.seed%5)*.28+(tonumber(s.health)<=3 and 1.1 or 0)
        d.clutch=site(s,d)
        patients[s]=d
        return d
    end
    -- A fixed sequence of planted elbows, pulls, pauses and releases.
    -- A pull advances only on frames two and five, even at low FPS.
    local pulls={0,1,1,1,2,2,2,3,3,3,4,4,4,4,4,4}
    function fx.gait(d,t,mode)
        if mode<2 or t<1.2 then return 0,0 end
        local interval=mode==3 and .29 or .36
        local step=floor((t-1.2)/interval)
        local lap=floor(step/16)
        local n=step%16+1
        local span=mode==3 and 5 or 4
        local cycles=floor(lap/span)*(span-1)+min(lap%span,span-1)
        if lap%span==span-1 then return 0,cycles*4 end
        return n<=12 and (n-1)%6+1 or 0,cycles*4+pulls[n]
    end
    local abs,sqrt=math.abs,math.sqrt
    local function clamp(v,a,b) return max(a,min(b,v)) end
    local function nearby(s)
        local block,goal={},{}
        local function box(x,y,w,h)
            block[#block+1]={x-5,y-5,x+w+5,y+h+5}
        end
        local function aim(x,y,bonus)
            local ds=(x-s.x)^2+(y-s.y)^2
            if ds<=236*236 then goal[#goal+1]={x=x,y=y,score=sqrt(ds)+bonus} end
        end
        local function wall(x,y,w,h)
            local across=h>=w
            if across then
                local cx=x+w*.5
                box(cx-3,y,6,h)
                aim(cx+(s.x<cx and -16 or 16),clamp(s.y,y,y+h),-22)
            else
                local cy=y+h*.5
                box(x,cy-3,w,6)
                aim(clamp(s.x,x,x+w),cy+(s.y<cy and -16 or 16),-22)
            end
        end
        for _,a in ipairs(player.groundType or {}) do
            local x,y,w,h=a.x,a.y,tonumber(a.width),tonumber(a.length or a.height)
            local r=tonumber(a.radius) or 0
            if x and y and r>0 then x,y,w,h=x-r,y-r,2*r,2*r end
            if x and y and w and h and w>0 and h>0 and x<s.x+270 and y<s.y+270 and x+w>s.x-270 and y+h>s.y-270 then
                local name=norm(a.name)
                local mid=tonumber(a.midpoint) or 0
                if a.impassable==1 or a.impassable==true or a.roofed==true or a.roofed==1 or
                    name:find("wire") or name:find("entanglement") or name:find("water") or name:find("river")
                    or a.water==1 or a.water==true or a.water=="yes" or name:find("building") then
                    box(x,y,w,h)
                elseif mid>1 and (tonumber(a.cover) or 0)>=40 then
                    if h>=w then wall(mid-3,y,6,h) else wall(x,mid-3,w,6) end
                elseif name:find("wall") or name:find("sandbag") or name:find("barricade") then
                    wall(x,y,w,h)
                elseif name:find("trench") or name:find("graben") or (tonumber(a.cover) or 0)>=35 then
                    local u,v=min(13,w*.5),min(13,h*.5)
                    aim(clamp(s.x,x+u,x+w-u),clamp(s.y,y+v,y+h-v),-28)
                end
            end
        end
        for _,a in ipairs(player.placeables or {}) do
            local x,y=a.x,a.y
            if x and y and abs(x-s.x)<275 and abs(y-s.y)<275 and a.destroyed~=1 and a.destroyed~=true then
                local name=norm(a.qmObject or a.name)
                local turn=abs(sin(tonumber(a.rotation) or 0))>.7
                if name:find("wire") or name:find("entanglement") then
                    if name:find("barb") then turn=not turn end
                    if turn then box(x-60,y-16,120,32) else box(x-16,y-60,32,120) end
                elseif name:find("trench") then aim(x,y,-25)
                elseif name:find("sandbag") or name:find("barricade") or name:find("wall") then
                    if turn then wall(x-55,y-3,110,6) else wall(x-3,y-55,6,110) end
                elseif name:find("bunker") or name:find("house") or name:find("pillbox") then box(x-32,y-32,64,64)
                elseif name:find("tree") or name:find("rock") then box(x-10,y-10,20,20) end
            end
        end
        local buddy,medic=false,false
        for _,f in ipairs(player.deployedTroops or {}) do
            if f~=s and f.faction==s.faction and valid(f.x,f.y) and (f.health or 0)>10 and f.dead~=1
                and f.dead~=true and f.gsCaptured~=1 and f.gsCaptured~=true and (tonumber(f.onFire) or 0)<=0 then
                local dx,dy=s.x-f.x,s.y-f.y
                local len=sqrt(dx*dx+dy*dy)
                local doc=f.spec=="medic" or f.gsRole=="medic" or f.tag=="medic"
                if len<=21 and doc then return block,{},true end
                if len<=21 then buddy=true end
                if doc and len<=250 then medic=true end
                if len>21 and len<=250 then aim(f.x+dx*17/len,f.y+dy*17/len,doc and -260 or 0) end
            end
        end
        if buddy and not medic then return block,{},true end
        table.sort(goal,function(a,b) return a.score<b.score end)
        return block,goal
    end

    -- Short local paths. Try a clear segment first, then a bounded
    -- eight-neighbour search. No global navigation mesh or path per draw.
    local function route(s,d)
        d.path=nil
        local block,goal,treating=nearby(s)
        if treating then d.safeRest=true;return end
        local function clear(x,y)
            if x<0 or y<0 then return false end
            for _,b in ipairs(block) do
                if x>=b[1] and x<=b[3] and y>=b[2] and y<=b[4] then return false end
            end
            return true
        end
        if not clear(s.x,s.y) then return end
        local function open(x,y,u,v)
            local n=max(1,math.ceil(max(abs(u-x),abs(v-y))/4))
            for i=1,n do if not clear(x+(u-x)*i/n,y+(v-y)*i/n) then return false end end
            return true
        end
        if #goal==0 then
            -- An isolated casualty still makes short, collision-checked pulls
            -- toward friendly lines. Stop once the retreat limit is reached.
            d.originX,d.originY=d.originX or s.x,d.originY or s.y
            if (s.x-d.originX)^2+(s.y-d.originY)^2>=110^2 then return end
            local sign=s.faction=="allied" and -1 or 1
            for _,offset in ipairs({0,1,-1,2,-2,3,-3}) do
                local a=offset*.56+((d.seed%5)-2)*.11
                local x,y=s.x+sign*24*cos(a),s.y+24*sin(a)
                if x>=10 and y>=12 and y<=708 and open(s.x,s.y,x,y) then d.path={x=x,y=y};return end
            end
            return
        end
        local a
        for _,p in ipairs(goal) do if clear(p.x,p.y) then a=p;break end end
        if not a or (s.x-a.x)^2+(s.y-a.y)^2<=16 then return end
        if open(s.x,s.y,a.x,a.y) then d.path=a;return end
        local root={x=s.x,y=s.y,cost=0,rank=0}
        local seen,queue={[0]=true},{root}
        for n=1,140 do
            local at=1
            for i=2,#queue do if queue[i].rank<queue[at].rank then at=i end end
            local q=table.remove(queue,at)
            if not q then break end
            if open(q.x,q.y,a.x,a.y) then
                local p={x=a.x,y=a.y}
                while q~=root do p={x=q.x,y=q.y,more=p};q=q.prev end
                d.path=p;return
            end
            for i=-1,1 do for j=-1,1 do
                local x,y=q.x+i*10,q.y+j*10
                local id=floor((x-s.x)/10+.5)+128*floor((y-s.y)/10+.5)
                if not seen[id] and abs(x-s.x)<=250 and abs(y-s.y)<=250 and open(q.x,q.y,x,y) then
                    seen[id]=true
                    local dist=q.cost+(i*j==0 and 10 or 14)
                    queue[#queue+1]={prev=q,x=x,y=y,cost=dist,rank=dist+sqrt((x-a.x)^2+(y-a.y)^2)}
                end
            end end
        end
        for _,p in ipairs(goal) do if open(s.x,s.y,p.x,p.y) then d.path=p;return end end
    end
    function fx.drag(s,mode)
        if not isBleeding(s) or s.inVehicle==true or s.inVehicle==1 or s.carried==1 or s.carried==true
            or s.dragged==true or s.dragged==1 or (s.faction~="allied" and s.faction~="axis") then return end
        local d=fx.patient(s)
        local _,n=fx.gait(d,clock-d.start,mode)
        if d.lastPull==n then return end
        local amount=min(2,n-(d.lastPull or 0))
        d.lastPull=n
        if d.safeRest or amount<=0 or options().seek_safety==false or nausea.current(s) or s.state=="healing"
          or (d.held and clock<d.held) then return end
        if d.lastX and (abs(s.x-d.lastX)>1 or abs(s.y-d.lastY)>1) then d.path=nil;d.plan=nil;d.held=clock+1;d.lastX=nil;return end
        if d.layout~=player.groundType or d.props~=#(player.placeables or {}) then
            d.plan=nil;d.layout=player.groundType;d.props=#(player.placeables or {})
        end
        if not d.plan or clock>=d.plan then
            local seat={seed=d.seed}
            cover.bind(seat,s.x,s.y)
            d.path=nil;d.plan=clock+3.2
            if seat.cKind then d.safeRest=true;return end
            route(s,d)
        end
        local p=d.path
        if not p then return end
        local dx,dy=p.x-s.x,p.y-s.y
        local len=sqrt(dx*dx+dy*dy)
        local reach=amount*((tonumber(s.health) or 0)<=3 and 3.3 or 5.4)
        if len<.01 then d.path=p.more;return end
        local t=min(1,reach/len)
        d.facing=math.atan2(dy,dx)+pi*.5
        if options().wounds~=false then
            for i=0,2 do fx.trail(s.x+dx*t*i/3,s.y+dy*t*i/3,d.facing,d.seed+n+i) end
        end
        s.x,s.y=s.x+dx*t,s.y+dy*t
        d.lastX,d.lastY=s.x,s.y
        if t==1 then d.path=p.more end
    end
end

-- Confirmed nonfatal hits only. All reaction state stays outside soldiers.
-- One fixed pose at a time, keeping the original action, aim and hitbox.
do
    local reactions=weak()
    function fx.react(s,site,seed,lost)
        local mode=tonumber(options().live_reactions) or 1
        if mode==0 or not player or player.gameState~=0 or not s.health or s.health<=10 or s.inVehicle==1 or s.inVehicle==true
            or s.gsCaptured==1 or s.gsCaptured==true or (tonumber(s.onFire) or 0)>0 then return end
        local n=(floor(seed/3)*29+floor(seed/71)*13)%100
        local chest=site==3 or site==4
        local kind=chest and lost>=12 and n<(mode==2 and 7 or 1) and "sick"
            or chest and n<(mode==2 and 29 or 5) and "spit" or "hold"
        if mode==1 and n>=42 then return end
        local prior=reactions[s]
        if prior and clock-prior.start<.85 then return end
        reactions[s]={id=s.id,seed=seed,start=clock,site=site,kind=kind,age=0,side=site%2==0 and 1 or -1}
    end
    function fx.reacting(s,frame,shadow)
        local r=reactions[s]
        if not r then return end
        local age=clock-r.start
        if r.id~=s.id or age>(r.kind=="sick" and 2.2 or 1.35) or not frame or
            (s.health or 0)<=10 or s.dead==1 or s.dead==true or (tonumber(s.onFire) or 0)>0
            or s.inVehicle==1 or s.inVehicle==true or options().live_reactions==0 then
            reactions[s]=nil;return
        end
        if age<.04 then return end
        local w,h=frame:getDimensions()
        local p=dressing.layout(s.state,w,h)
        if not p[9] or w<50 or h<50 then return end
        local side=r.side
        local beat=age<.23 and 1 or age<.94 and 2 or 3
        local tilt=beat==1 and -.095 or beat==2 and .19 or .08
        if h>w*1.25 then tilt=tilt*.45 end
        local shift=shadow and 2 or 0
        g.translate(s.x+shift,s.y+shift);g.rotate(s.rotation or 0);g.scale(.5)
        g.translate(beat==2 and side*3 or 0,beat==2 and 3 or -1)
        g.rotate(tilt*side)
        g.translate(-w/2,-h/2)
        local at=p[r.site+2]
        local x,y=at[1]*w/p[1],at[2]*h/p[2]
        local from=p[side<0 and 4 or 3]
        if r.site>=5 then from=p[side<0 and 3 or 4] end
        local ax,ay=from[1]*w/p[1],from[2]*h/p[2]
        local hx,hy=p[9][1]*w/p[1],p[9][2]*h/p[2]
        local direction=math.atan2(y-ay,x-ax)
        local len=min(31,math.sqrt((x-ax)^2+(y-ay)^2))
        if beat==1 then len=len*.52 elseif beat==3 and r.kind=="hold" then len=len*.83 end
        x,y=ax+len*cos(direction),ay+len*sin(direction)
        local ex,ey=ax+(x-ax)*.42,ay+(y-ay)*.42-6
        local fit=RealUniform
        local full
        if fit and fit.actionFrame and fit.frameKits and (s.state=="idle" or s.state=="aim" or s.state=="fire"
            or s.state=="proneAim" or s.state=="proneFire" or s.state=="pinned") then
            local code=fit.frameKits[frame] or fit.capture(s)
            local limb=ax<w/2 and -1 or 1
            if code then
                full=safe(fit.actionFrame,code,s.state,"hold"..r.site,beat,x-w/2,y-h/2,limb)
                if full and (full:getWidth()~=w or full:getHeight()~=h) then full=nil end
            end
        end
        if full then
            g.draw(shadow and full or dressing.frame(full,s,s.state))
        else
            -- For unrigged poses retain the helmet, coat and original upper
            -- sleeve. Mask the trailing grip before drawing its new position.
            local idle=s.state=="idle" and w==100 and h==100
            local aim=(s.state=="aim" or s.state=="fire") and w==100 and h==100
            if shadow then g.draw(frame);return true end
            local prone=w==67 and (h==126 or h==115)
            if idle or aim or prone then
                if frame~=r.base then
                    local pix=saved(readSprite,frame)
                    local function fabric(cx,cy,hand)
                        local sum,count={0,0,0},0
                        for py=max(0,floor(cy)-4),min(h-1,floor(cy)+4) do
                            for px=max(0,floor(cx)-4),min(w-1,floor(cx)+4) do
                                local a,b,c,alpha=pix:getPixel(px,py)
                                if alpha>.9 and b>.135 and a<.97 and (hand or a<b*1.43) then
                                    sum[1],sum[2],sum[3],count=sum[1]+a,sum[2]+b,sum[3]+c,count+1
                                end
                            end
                        end
                        if count>1 then return {sum[1]/count,sum[2]/count,sum[3]/count} end
                    end
                    r.coat=fabric(ax,ay)
                    r.knuckles=prone and fabric(42,h-6,true) or fabric(w/2-9,h/2+18,true)
                    for j=0,h-1 do for i=0,w-1 do
                        local dx,dy=i-w/2,j-h/2
                        if (prone and h==126 and ax<w/2 and j>107 and (i-36)^2+(j-101)^2>13*13)
                          or (not prone and dx*dx+dy*dy>14*14 and ((idle and (ax<w/2 and dx<0 or ax>=w/2 and dx>=0) and dy>6)
                             or (aim and ax>=w/2 and dy>=12 and dx<18))) then
                            pix:setPixel(i,j,0,0,0,0)
                        end
                    end end
                    r.base,r.cut=frame,g.newImage(pix);pix:release()
                end
                g.draw(r.cut)
            else g.draw(frame) end
        end
        if shadow then return true end
        if not full then
            if w==100 and h==100 and (s.state=="idle" or s.state=="fire" or s.state=="aim") then
                if (ax-w/2)*(x-w/2)<0 or ((x-hx)^2+(y-hy)^2)<16^2 then
                    -- Route past the crown so the wrist stays on the jacket.
                    x=max(hx-13,min(hx+13,x))
                    y=min(hy-16,y)
                    ex,ey=ax<w/2 and hx-20 or hx+20,hy-13
                end
            end
            g.setLineStyle("smooth");g.setLineJoin("bevel")
            g.setColor(.063,.06,.051,1);g.setLineWidth(9);g.line(ax,ay,ex,ey,x,y)
            if not r.coat then
                if RealUniform and RealUniform.armPalette then r.palette=RealUniform.armPalette(RealUniform.capture(s)) end
                local cr,cg,cb=dressing.sleeve(s,frame,ax,ay)
                r.coat=r.palette and r.palette.cloth or {cr or .28,cg or .30,cb or .237}
            end
            local cr,cg,cb=unpack(r.coat)
            g.setColor(cr,cg,cb,1);g.setLineWidth(6);g.line(ax,ay,ex,ey,x,y)
            g.setColor(min(1,cr+.105),min(1,cg+.105),min(1,cb+.094),1);g.setLineWidth(1.5);g.line(ax,ay-2,ex,ey-2,x,y-2)
            if r.palette and r.palette.spot then
                g.setColor(r.palette.spot);g.ellipse("fill",ex,ey,3,2)
                g.setColor(r.palette.fleck);g.ellipse("fill",(ex+x)*.5,(ey+y)*.5,2,1.5)
            end
            g.setColor(.07,.055,.04,1);g.ellipse("fill",x,y,5,4.3)
            if r.palette then g.setColor(r.palette.hand) elseif r.knuckles then g.setColor(r.knuckles) else g.setColor(.76,.566,.40,1) end
            g.ellipse("fill",x,y,4,3.2)
            g.setLineWidth(.85);g.setColor(.16,.105,.08,.78)
            g.line(x-side*2,y-2,x-side*2,y+1);g.line(x,y-2,x,y+1)
            g.setColor(.39,.044,.027,.85);g.line(x+2*side,y-2,x+side,y+2)
        end
        if r.kind=="spit" and age>.3 then
            local step=min(6,floor((age-.3)*8)+1)
            for i=1,6 do
                local dx=side*(10+step*(2+i*.66))
                g.setColor(.37+.023*i,.014,.02,1)
                g.circle("fill",hx+dx,hy+7+sin(i*1.6)*step+step^2*.36,1+i%3*.42)
            end
        elseif r.kind=="sick" then
            r.age=age
            g.translate(hx+side*9,hy+8);g.scale(side,1)
            nausea.liveSpray(r)
        end
        return true
    end
    function fx.clearReactions() reactions=weak() end
    function fx.reaction(s) return reactions[s] end
end

-- The hand moves in single steps. Each repeat starts with a different
-- hold. Starting at low health gives the soldier longer pauses between efforts.
local holds={"face","chest","throat","chest","face","throat"}
local function patientPose(d,img,age,mode,shadow,turns,q,s)
    if poses[img]==nil then poses[img]=safe(saved,buildPoses,img) or false end
    local f=poses[img]
    if not f then return false end
    if not q then
        local kind,n,side=fx.action(d,age,true,mode)
        if kind then
            fx.cel(d,img,img,kind,n,side,shadow,true,0)
            return true
        end
    end
    local step=age/d.period
    local n=floor(step)
    local t=step-n
    local face=holds[1+(d.seed+n)%#holds]
    local left=turns==2 or (turns==1 and (n+floor(d.seed/7))%3~=0)
    left=left and ((t>=.19 and t<.43) or (t>=.71 and t<.94))
    local body,arm,ax,ay
    local w,h=img:getDimensions()
    local lift=0
    -- Short pulls, then settle back onto the elbows. No accumulating
    -- displacement and no edits to the game position or the medic target.
    if q then
        left=turns~=0 and q.side<0
        if not left then q.side=1 end
        face=(q.age<.28 or (q.age>=.98 and q.age<1.13) or q.age>=1.98) and "face" or "chest"
        body=f.front
        if left then body=f.turned end
        arm,ax,ay=f[face],36,(face=="face" and 12 or 20)+f.dy
    elseif mode>=2 and not d.safeRest and not d.clutch and (mode==3 or (n+floor(d.seed/11))%2==0) and t<.60 then
        local pose=t<.12 and 1 or t<.21 and 2 or t<.30 and 1 or t<.44 and 2 or 3
        lift=t<.12 and 0 or t<.30 and 5 or t<.44 and 10 or t<.53 and 7 or 3
        local dy
        body,arm,dy=motionCell(d,img,img,pose,left)
        if arm then ax,ay=0,dy else body=nil;lift=0 end
    end
    if not body then
        if t>=.55 and t<.89 then face=face=="chest" and "face" or "chest" end
        if t>=.89 then face="chest" end
        body=left and f.turned or f.front
        arm,ax,ay=f[face],36,(face=="face" and 12 or 20)+f.dy
    end
    if not body or not arm then return false end
    local r,green,b,a=g.getColor()
    if shadow then g.setColor(.045,.04,.03,min(.42,a)) else g.setColor(r,green,b,a) end
    g.draw(body,0,-lift,0,1,1,w/2,h/2)
    if not shadow then
        g.push();g.translate(0,-lift)
        if d.fragment then frag.draw(d.fragment,body,0,false,h)
        elseif not dressing.visible(d) then blood.mark(body,-1,-17,10,d.seed,1.42+.53*sin(d.seed),0) end
        g.pop()
    end
    if not shadow then g.setColor(r,green,b,a) end
    if not shadow then fx.kit(d,false,0,-15-lift) end
    g.draw(arm,ax-w/2,ay-h/2-lift)
    if not shadow then
        g.push();g.translate(0,-lift)
        blood.hand(arm,d,ax,ay-f.dy,w,h,ax==0 and 1 or nil,ax==36 and face or "chest",0,f.dy)
        if q then nausea.draw(q,w,h,s) end
        g.pop()
    end
    return true
end
-- QuarterMaster calls damage listeners before other mods can block damage.
-- Confirm HP loss before painting a live wound. Never return a damage value.
local slashes=weak()
local function injury(seed,tag)
    tag=norm(tag)
    if tag=="m1bay" or tag=="g41wb" or tag=="bayonet" or tag=="stab" then return "stab" end
    return seed%2==0 and "cut" or "stab"
end
local function meleeHit(s,amount,source)
    if source and source.kind=="melee" and options().melee_marks~=false and amount>0
        and s and s.health and valid(s.x,s.y) then
        local seed=roll(s.x,s.y,s.id)+floor(clock*5)
        slashes[s]={hp=s.health,id=s.id,time=clock,mark=injury(seed,source.weapon),seed=seed}
    end
end
local function incision(kind,seed,x,y)
    local sign=seed%3==0 and -1 or 1
    local w=kind=="stab" and 2 or 8
    local h=kind=="stab" and 3 or 5
    stain(x,y,kind=="stab" and 4 or 6,seed,.78)
    g.setColor(.27,.008,.014,.92);g.setLineWidth(1.25)
    g.line(x,y,x+sign*3,y+6,x+sign*2,y+10)
    g.setColor(.09,.009,.008,.97);g.setLineWidth(kind=="stab" and 3.1 or 2.3)
    g.line(x-sign*w,y+h,x,y,x+sign*w,y-h)
    g.setColor(.76,.063,.038,1);g.setLineWidth(.94)
    g.line(x-sign*w,y+h+1,x+sign*w,y-h+1)
end
-- Rebuild a seated or snagged figure from the already damaged frame.
-- The belt is the fixed point. A forearm can fold without moving the
-- shoulder, and the intact half of a pair of legs stays on its own hip.
do
    local half=128
    local tiles,atlas,ring,slot=weak(),weak(),{},0
    local hats=weak()
    local function plane(d)
        local f=rawget(_G,"RealUniform")
        if d.kit and f and f.image then return safe(f.image,d.kit,"idle") end
        if d.variant or d.art then return end
        local n=d.tag.."_idle"
        if germanSide and germanSide.originalPicture then return germanSide.originalPicture(n) end
        return rawget(_G,n)
    end
    local function cap(d)
        local img=plane(d)
        if not img or img:getWidth()~=100 or img:getHeight()~=100 then return end
        if hats[img]~=nil then return hats[img] end
        local src=saved(readSprite,img)
        local pic=love.image.newImageData(26,26)
        local count=0
        -- Crop only the crown. No shoulders, pack, hands or weapon.
        for y=0,25 do for x=0,25 do
            local u,v=x-12.5,y-12.5
            local r,c,b,a=src:getPixel(x+41,y+37)
            if (u/11.1)^2+(v/11.4)^2<1 and a>.25 then
                pic:setPixel(x,y,r,c,b,a);count=count+1
            end
        end end
        hats[img]=count>230 and g.newImage(pic) or false
        src:release();pic:release()
        return hats[img]
    end
    local function source(d,k,fire)
        local img=fire and charred(picture(d)) or picture(d)
        if not img then return end
        if k>0 then img=agedBody(d,k,fire and img or nil) end
        local w,h=img:getDimensions()
        if w<24 or h<32 or w>512 or h>512 then return end
        local out={}
        local function take(style)
            local t=split(img,style)
            if not t or not t[1] then return end
            img=t[1].img
            for j=2,(style==20 and 8 or 4) do
                if t[j] then out[#out+1]={p=t[j],n=style,i=j} end
            end
        end
        if d.style then take(d.style) end
        for _,field in ipairs(stages) do if d[field] then take(d[field]) end end
        return img,out
    end
    local function painted(d,img,k,live)
        local w,h=img:getDimensions()
        local c=g.newCanvas(w,h)
        g.setCanvas(c);g.origin();g.setScissor();g.setShader();g.setStencilTest()
        g.setBlendMode("replace","premultiplied");g.clear();g.setColor(1,1,1,1);g.draw(img)
        g.setBlendMode("alpha");g.translate(w/2,h/2)
        local hit=live and d.fragment or d
        if not d.burn and not ((live or d.mudBleed) and dressing.visible(d)) then
            local pos=sites[d.style] or points[d.zone or 1]
            local x,y=(pos[1]/94-.5)*w,(pos[2]/116-.5)*h
            if hit.fragKind then frag.draw(hit,img,k,false,h) end
            if not hit.fragKind or d.style then
                blood.mark(img,x,y,blood.width(d,d.style),d.seed,blood.flow(d,x,y),k)
                if k<1 and not d.style and not d.melee then
                    local r=d.shot=="9mm" and .85 or 1.45
                    g.setColor(.105,.012,.007,1);g.ellipse("fill",x,y,r,r*1.25)
                    g.setColor(.59,.036,.024,.94);g.circle("fill",x+.42,y+r,r*.52)
                end
            end
            if d.melee and k<1 then incision(d.melee,d.seed,0,-15) end
        end
        blood.follow(d,img,k,false)
        if k<1 and d.hits and not d.sever then
            for i=1,min(2,d.hits) do
                local x,y,_,r=blood.hole(d,i)
                g.setColor(.11,.006,.008,1);g.ellipse("fill",x,y,r*.64,r*.73)
            end
        end
        g.setCanvas()
        local src=c:newImageData();c:release()
        return src
    end

    local function prepare(d,img,k,live)
        local data=painted(d,img,k,live)
        local w,h=data:getDimensions()
        local top=h==124 and 5 or h>=116 and h<=123 and h-116 or 0
        local unit=(top>0 and 116 or h)/116
        -- Alpha-separated pieces with a gutter around each part.
        local sheet=love.image.newImageData(192,144)
        local parts={}
        local function piece(id,ox,oy,x,y,width,height)
            parts[id]={ox=ox,oy=oy,x=x,y=y,w=width,h=height,count=0}
        end
        piece("head",0,0,16,-6,55,33)
        piece("body",0,36,20,26,55,44)
        piece("left",59,0,15,24,19,31)
        piece("right",82,0,60,24,20,31)
        piece("handL",108,0,0,25,21,32)
        piece("handR",133,0,72,22,22,33)
        piece("legL",60,62,10,67,40,50)
        piece("legR",104,62,38,67,47,50)
        local function put(id,x,y,r,c,b,a)
            local p=parts[id]
            local u,v=x-p.x,y-p.y
            if u<0 or v<0 or u>=p.w or v>=p.h then return end
            sheet:setPixel(p.ox+u,p.oy+v,r,c,b,a)
            if a>.35 then p.count=p.count+1 end
        end
        for y=-top,115 do for x=0,93 do
            local r,c,b,a=data:getPixel(min(w-1,floor(x*w/94)),min(h-1,max(0,floor(y*unit)+top)))
            if a>.02 then
                if y<26 and x>=19 and x<68 then put("head",x,y,r,c,b,a)
                elseif y>=69 then
                    local line=y<93 and 47 or y<100 and 43 or y<105 and 42 or 44
                    put(x<line and "legL" or "legR",x,y,r,c,b,a)
                elseif y<50 and x<30 then
                    if x>=16 then put("left",x,y,r,c,b,a) end
                    if x<20 then put("handL",x,y,r,c,b,a) end
                elseif y<47 and x>=62 then
                    if x<77 then put("right",x,y,r,c,b,a) end
                    if x>=72 then put("handR",x,y,r,c,b,a) end
                else put("body",x,y,r,c,b,a) end
            end
        end end
        data:release()
        local tex=g.newImage(sheet);sheet:release()
        for _,p in pairs(parts) do
            if p.count>=7 then p.q=g.newQuad(p.ox,p.oy,p.w,p.h,192,144) end
        end
        return {tex=tex,parts=parts,source=img,hits=d.hits,fragment=d.fragment,melee=d.melee,smear=options().blood_smears,
           hat=k==0 and not d.burn and parts.head.count>125 and cap(d) or nil}
    end
    local function assemble(d,img,k,live)
        local a=atlas[d]
        if not a or a.source~=img or a.hits~=d.hits or a.fragment~=d.fragment or a.melee~=d.melee or a.smear~=options().blood_smears then
            a=saved(prepare,d,img,k,live);atlas[d]=a
        end
        return a
    end

    -- Reuse the damaged, clothed parts of the cover rig. Each frame is a
    -- discrete set of joint positions. Only the elbow/hand and harness
    -- layers need additional art, shared by casualties in the same kit.
    local layers=weak()
    local function extra(img,which,pose,cut)
        local tab=layers[img]
        if not tab then tab={};layers[img]=tab end
        local id=which..pose..(cut and "x" or "")
        if tab[id] then return tab[id] end
        local dy=img:getHeight()==124 and 5 or img:getHeight()-116
        local data=saved(readSprite,img)
        local art=elbowLayer(data,dy,which,pose,cut)
        data:release()
        tab[id]=art
        return art
    end
    local function webbing(d,img)
        local data=readSprite(img)
        local dy=img:getHeight()==124 and 5 or img:getHeight()-116
        local function sample(x,y)
            local r,c,b=data:getPixel(x,y+dy)
            return {r,c,b}
        end
        local colors={coat=sample(32,35),web=sample(38,39)}
        data:release()
        local c=g.newCanvas(126,148+dy)
        g.setCanvas(c);g.origin();g.setScissor();g.setShader();g.setStencilTest()
        g.setBlendMode("alpha");g.clear();g.translate(16,16+dy)
        fallen.back(colors)
        if d.shot and not d.style or d.style==9 or d.style==14 then
            local xy=points[d.zone or 1]
            if xy and xy[2]>27 and xy[2]<66 then stain(xy[1],xy[2],7,d.seed,.78) end
        end
        g.setCanvas()
        local pixels=c:newImageData();c:release()
        dressing.rear(pixels,d,dy)
        local tex=g.newImage(pixels);pixels:release()
        return {tex,dy}
    end
    function fx.action(d,age,live,mode)
        if not live and (not d.extended or d.stopped or d.hits or d.sever or not d.hold
            or age>=d.hold-.9 or options().poses==0) then return end
        if live and mode>=2 and age>=1.2 and not d.safeRest then
            local frame=fx.gait(d,age,mode)
            return "prone",frame>0 and frame or 3,frame==0 and (floor(age*1.4)%2==0 and -1 or 1) or 0
        end
        if live and (mode<2 or not d.clutch) then return end
        local which=d.clutch or d.grip or d.motion or "belly"
        if which=="chest" then which=d.seed%2==0 and "rollChest" or "belly" end
        if live then
            local frame=fx.gait(d,age,mode)
            if frame>0 and not d.safeRest then return "prone",frame,0 end
        elseif d.pronePull and age>=1.2 and age<d.hold*.78 then
            local j=floor((age-1.2)/.38)%24
            return "prone",j<18 and j%6+1 or 3,j>=18 and (j<21 and -1 or 1) or 0
        end
        if age<.72 or not live and not d.turnSide then return end
        local t=(age-.72)%10.8
        if live then
            -- The longer recovery pauses between sets of pulls.
            if age<3 then return end
            t=(age-1.2)%((mode==3 and .29 or .36)*16)
            t=t/(mode==3 and .29 or .36)
            if t>=12 then return end
            t=t*.72
        end
        if t>=8.55 then return end
        local side=t<2.25 and -1 or t<3.9 and 0 or t<6.75 and 1 or 0
        if d.seed%2==1 then side=-side end
        return which,side<0 and 1 or 2,side
    end
    function fx.releasePose(d)
        if not d.cKind then atlas[d]=nil end
    end
    function fx.cel(d,main,img,kind,phase,side,shadow,live,k)
        local a=assemble(d,main,k,live)
        local prone=kind=="prone"
        local right=phase>3
        local sign=prone and (right and 1 or -1) or side
        local flex=prone and (phase-1)%3 or 0
        local missing=injuries[d.style]
        local arm=extra(img,kind,missing and 3 or phase,missing~=nil)
        if prone and not a.back then a.back=saved(webbing,d,img) end
        local function tint()
            if shadow then g.setColor(.043,.035,.025,.39) else g.setColor(1,1,1,1) end
        end
        local function part(id)
            local p=a.parts[id]
            if p.q then tint();g.draw(a.tex,p.q,p.x,p.y) end
        end
        g.push("all")
        g.translate(-47+sign*(prone and 1 or 4),-58+(prone and (flex==1 and -2 or 0) or 0))
        local function leg(l)
            local x=l and 38 or 54
            local near=sign==(l and -1 or 1)
            local angle=prone and (near and (.46-flex*.16) or -.03)*(l and 1 or -1)
                or (near and -.54 or -.13)*sign
            g.push()
            g.translate(x+(prone and 0 or sign*3),69)
            g.rotate(angle)
            g.scale(1,near and (prone and .88+flex*.06 or .74) or 1)
            g.translate(-x,-69);part(l and "legL" or "legR")
            g.pop()
        end
        leg(sign>0);leg(sign<=0)
        g.push()
        g.translate(46,68);g.rotate(sign*(prone and .074 or .18))
        if not prone and side~=0 then g.scale(.72,.95) end
        g.translate(-46,-68)
        local function arms()
            tint();g.draw(arm)
        end
        if prone then arms() end
        part("body")
        if prone then
            tint();g.draw(a.back[1],-16,-16-a.back[2])
            -- Local point on the Y harness, before the head turns. Follow
            -- the same lean, facing, pull and shadow as the jacket.
            if not shadow then fx.kit(d,true,46,44) end
        end
        g.push()
        g.translate(44,26)
        local turn=(options().pose_turns==0 or d.look==false) and 1 or sign
        if prone and side~=0 and options().pose_turns~=0 then turn=side end
        if prone and a.hat then
            g.setColor(.05,.04,.03,shadow and .38 or 1);g.ellipse("fill",1,-6,12,12)
            tint();g.draw(a.hat,1,-6,turn*.24,1,1,13,13)
        else
            g.rotate(turn*(prone and .24 or .32))
            g.scale(turn<0 and -1 or 1,prone and .84 or 1)
            g.translate(-44,-25);part("head")
        end
        g.pop()
        if not shadow and not prone then fx.kit(d,false,46,44) end
        if not prone then arms() end
        g.pop();g.pop()
    end

    -- Arm angles are absolute within the jacket, not interpolated.
    -- The last three layouts hang across the wire by opposite shoulders
    -- or double over it with both arms extended.
    local pose={
      {-.94,-1.52, 1.18,2.09, .48,-.12, -.20, 1},
      {-.53,-.20, 1.44,1.13, .09,-.51, .24,-1},
      {-.18,-.61, 1.18,2.48, .21,-.32, -.10,1},
      {1.15,1.62, .76,1.27, .59,.10, -.33,1},
      {-.71,-1.25, -1.15,-1.74, -.11,-.50, .38,-1},
      {.51,1.16, -.46,-1.33, .19,-.51, -.23,-1}
    }
    local function state(d,age,live,mode,q)
        if q then return q.age<.44 and 3 or 4 end
        if d.interrupted then return 0 end
        if d.burn and (live or age<fx.burnEnd(d)) then return 2+floor(age*(5+d.seed%4))%3 end
        if d.cSettled and age<.37 and not d.hits and d.style~=4 and options().poses~=0 then return 5 end
        if d.hits or d.style==4 or d.style==2 or d.style==3 or d.style==20 or d.cSettled or tonumber(options().poses)==0 and not live then return 0 end
        if age<.17 then return 1 end
        if age<.41 then return 2 end
        if age<.69 then return 5 end
        if not live and (not d.hold or age>d.hold+.12) then return 0 end
        local beat=age%(live and d.period or 4.3)/(live and d.period or 4.3)
        if not live and age>d.hold-.78 then return 5 end
        if beat<.22 then return 3 elseif beat<.43 then return 4
        elseif beat<.65 and mode~=1 then return 2 elseif beat<.88 then return 3 end
        return 5
    end
    local function joint(x,y,angle)
        g.translate(x,y);g.rotate(angle);g.translate(-x,-y)
    end
    local function figure(d,a,beat,shadow,spit)
        local p=pose[d.cPose]
        local seated=d.cPose<3
        local wire=d.cPose>=4
        local side=p[8]

        local sway=(beat==1 and .05 or beat==2 and -.08 or beat==3 and .08 or beat==4 and .18 or beat==5 and -.03 or .02)*side
        local hscale=seated and (beat==1 and .45 or beat==2 and .51 or beat==4 and .48 or .56)
                    or wire and (d.cPose==6 and .55 or .74) or 1
        local function paint()
            if shadow then g.setColor(.033,.027,.018,.39) else g.setColor(1,1,1,1) end
        end
        local parts=a.parts
        local function show(id)
            local q=parts[id]
            if q.q then paint();g.draw(a.tex,q.q,q.x,q.y) end
        end
        local function limb(l,upper,lower,grip)
            local x,y=l and 30 or 62,l and 35 or 36
            local ex,ey=l and 18 or 74,l and 42 or 38
            local seg=l and "left" or "right"
            if parts[seg].count<35 then return end
            g.push()
            g.translate(x,y);g.scale(1,1/hscale);g.rotate(upper);g.translate(-x,-y)
            show(seg)
            joint(ex,ey,lower-upper)
            local hand=l and "handL" or "handR"
            show(hand)
            if grip and not shadow and parts[hand].count>45 and options().blood_smears~=0 and not d.burn then
                g.setColor(.39,.013,.009,.73);g.ellipse("fill",l and 9 or 83,l and 48 or 38,3.7,2.2)
            end
            g.pop()
        end
        local l1,l2,r1,r2=p[1],p[2],p[3],p[4]
        local clutch=beat==3 or beat==4
        local face=beat==4 or d.grip=="throat"
        local useLeft=parts.handR.count<46 or d.motion=="armR" or d.motion=="handR" or d.cPose==5
        local grabL=clutch and useLeft and parts.handL.count>44
        local grabR=clutch and not useLeft and parts.handR.count>44
        local leg=d.motion=="legL" or d.motion=="legR" or d.style==10 or d.style==11
        if grabL then
            l1,l2=-1.37,face and -2.79 or -2.46
            if leg then l1,l2=-.93,-1.68 end
        elseif grabR then
            r1,r2=2.05,face and -2.05 or -2.9
            if leg then r1,r2=1.41,2.14 end
        end
        local tension=beat==1 and .36 or beat==2 and -.18 or beat==4 and .13 or 0
        if not grabL then l1=l1+tension;l2=l2+tension end
        if not grabR then r1=r1-tension;r2=r2-tension end

        g.push();g.translate(-47,-58)
        local function legPiece(left)
            local x=left and 38 or 54
            local ang=left and p[5] or p[6]
            g.push();g.translate(x,68)
            g.rotate(ang+(left and 1 or -1)*tension*.6)
            g.scale(1,seated and (beat==1 and .46 or beat==2 and .61 or .72) or .94)
            g.translate(-x,-69);show(left and "legL" or "legR");g.pop()
        end
        legPiece(true);legPiece(false)
        g.push();g.translate(46,68);g.rotate(p[7]*(seated and .42 or .7)+sway)
        g.scale(1,hscale);g.translate(-46,-68)
        if not grabL then limb(true,l1,l2) end
        if not grabR then limb(false,r1,r2) end
        show("body")
        if d.style~=4 and d.style~=2 and d.style~=3 and parts.head.count>65 then
            g.push();g.translate(44,27);g.scale(1,1/hscale)
            local turn=(beat==4 or beat==2) and -1 or 1
            if options().pose_turns==0 then turn=1 end
            if a.hat and (beat==1 or (beat==0 and (d.cPose==6 or d.cPose==2)) or beat==5) then
                g.rotate(p[7]+sway)
                if shadow then g.setColor(.03,.03,.02,.42) else g.setColor(.055,.05,.04,1) end
                g.ellipse("fill",0,-1,11.9,11.7)
                paint();g.draw(a.hat,0,-1,side*.58,1,1,13,13)
            else
                g.rotate(p[7]+turn*.20*side+sway)
                g.scale(turn*side,seated and .84 or .98)
                g.translate(-44,-24);show("head")
                if spit and not shadow then
                    g.setColor(.39,.012,.008,.9);g.setLineWidth(1.7)
                    g.line(50,18,55,22,59,28,61,36)
                    g.circle("fill",62,40,1.55);g.circle("fill",65,43,.9)
                end
            end
            g.pop()
        end
        if grabL then limb(true,l1,l2,true) end
        if grabR then limb(false,r1,r2,true) end
        g.pop();g.pop()
    end

    -- Sweep X boundaries once to find the complement of every touching
    -- trench rectangle. Clear this part of the private tile, never a pixel
    -- of the game's canvas. This also handles elbows and T junctions.
    local function cutouts(d)
        local rows,cuts,blocks={},{0,2*half},{}
        local function coord(x,base)
            return max(0,min(2*half,floor(half+2*(tonumber(x)-base)+.5)))
        end
        for x,y,r,b in d.cFloor:gmatch("([%d%.%-]+),([%d%.%-]+),([%d%.%-]+),([%d%.%-]+)") do
            local t={coord(x,d.cX),coord(y,d.cY),coord(r,d.cX),coord(b,d.cY)}
            rows[#rows+1]=t;cuts[#cuts+1]=t[1];cuts[#cuts+1]=t[3]
        end
        table.sort(cuts)
        table.sort(rows,function(l,r) return l[2]<r[2] end)
        for i=2,#cuts do
            local x,r=cuts[i-1],cuts[i]
            if r>x then
                local y=0
                for _,t in ipairs(rows) do
                    if t[1]<=x and t[3]>=r then
                        if y<t[2] then blocks[#blocks+1]={x,y,r-x,t[2]-y} end
                        y=max(y,t[4])
                    end
                end
                if y<2*half then blocks[#blocks+1]={x,y,r-x,2*half-y} end
            end
        end
        return blocks
    end
    local function clip(d,t)
        g.origin();g.setBlendMode("replace","premultiplied");g.setColor(0,0,0,0)
        if d.cKind=="wall" and not d.cFloor then
            g.translate(half,half);g.rotate(d.cFace)
            g.rectangle("fill",-200,-240,400,208)
        elseif d.cFloor then
            t.blocks=t.blocks or cutouts(d)
            for _,b in ipairs(t.blocks) do g.rectangle("fill",unpack(b)) end
        end
    end

    local function wire(d)
        -- Short strands pass in front of the fabric, below the face.
        -- The rest of the obstacle is still the map's own picture.
        g.setLineWidth(1.22)
        for i=1,2 do
            local y=i==1 and -15 or -6
            local side=d.cPose==4 and -1 or 1
            local a=side*(i==1 and 5 or -3)
            g.setColor(.05,.055,.047,.88)
            g.line(-37,y-a,-15,y-1,10,y+1,36,y+a)
            g.setColor(.41,.38,.30,.89);g.setLineWidth(.72)
            g.line(-36,y-a-.8,-15,y-1.8,10,y+.2,35,y+a-.8)
            for x=-25,28,18 do
                local n=y+x*a/36
                g.setColor(.10,.087,.074,1);g.setLineWidth(1.26)
                g.line(x-2,n-3,x+2,n+2);g.line(x-2,n+2,x+2,n-3)
            end
        end
    end
    local function pool(d,growth,live)
        local amount=min(1.3,max(0,(tonumber(options().back_pool) or 100)/100))
        local width=(poolWidth[d.shot] or 28)*amount*growth*(live and .72 or 1)
        local flat=d.cPose==3
        if width>0 then
            g.push()
            if flat then g.rotate(pi*.5) end
            if d.cKind=="wire" then
                stain(0,-8,width,d.seed,.86)
            else
                g.scale(1.46,.80)
                stain(-5,-13,width,d.seed+2,.91)
                stain(8,1,width*.81,d.seed+4,.84)
                -- Narrow runoff follows the foot of the revetment.
                local sign=d.seed%2==0 and 1 or -1
                for i=1,6 do
                    stain(sign*i*width*.204,-18+2*sin(d.seed+i),width*(.38-i*.042),d.seed+i,.78)
                end
            end
            g.pop()
        end
        if not live then
            g.push();g.translate(0,-11);g.rotate((d.angle or 0)-d.cFace)
            if not d.style then g.scale(.66,.66) end
            spray(d.seed,not d.shot and d.style)
            g.pop()
        end
    end
    local function scatter(d,list,k,fly)
        for j,z in ipairs(list) do
            local p,n,i=z.p,z.n,z.i
            local side=(j+d.seed)%2==1 and 1 or -1
            local dist=(25+(j*13+d.seed)%27)*(d.spread or 1)*fly
            if d.kick then dist=min(72,dist*1.52*d.kick) end
            local px=side*(16+dist)
            local py=sin(j*8+d.seed)*15+5+(d.kick and (j-2)*28*fly or 0)
            if n==20 then px,py=cos(j*2.4)*dist,sin(j*2.4)*dist end
            if d.cPose==3 then px,py=py,px end
            if d.cKind=="wire" then py=py+side*dist*.63 end
            if n==4 and i==2 then py=py-6 end
            local spin=sin(d.seed*1.7+3*j)*2.47*fly
            stain(px,py,min(11,math.sqrt(p.n)*.36),d.seed+j,.78)
            g.setColor(.05,.04,.03,.38)
            shard(p,n,i,px+2,py+2,spin,d.seed)
            g.setColor(1,1,1,1);shard(p,n,i,px,py,spin,d.seed,k)
            if k<1 and options().trauma~=false and j==1 and d.seed%9==0 and (n<=3 or n==10 or n==11) then
                local tx,ty=project(p,px,py,spin,p.x,69)
                tissue(0,5,tx,ty,d.seed,n==2)
            end
        end
    end
    local function tile(d,t,img,debris,k,live,beat,growth,fly,spit,q,fire)
        local a=assemble(d,img,k,live)
        g.setCanvas(t.img);g.origin();g.setScissor();g.setStencilTest();g.setShader();g.clear(0,0,0,0)
        g.setBlendMode("alpha");g.translate(half,half);g.rotate(d.cFace)
        local scale=live and 1 or min(1.14,(d.size or 5.1)*.2)
        g.scale(scale,scale)
        if d.cKind=="trench" then
            local shrink=min(1,(d.cWidth-1)/(d.cPose==3 and 88 or 78))
            if d.cPose==3 then g.scale(max(.46,min(1,shrink*2)),.95)
            else g.scale(1,max(.46,min(1,shrink*2))) end
        end
        if not d.burn then pool(d,growth,live) end
        if not live and not d.burn then fx.stump(d,elapsed()-(d.born or 0)) end
        scatter(d,debris,k,fly)
        local tilt=d.cPose==3 and .035 or 0
        if beat==1 then tilt=.20*pose[d.cPose][8] end
        local drop=(beat==1 and -4 or beat==2 and -2 or beat==3 and -1 or 0)
        if d.cPose>=4 then tilt=(d.cPose==5 and .28 or -.22)*(beat==1 and .32 or beat==2 and .57 or 1) end
        local slide=(beat==1 and 6 or beat==2 and 3 or 0)*pose[d.cPose][8]
        g.push();g.translate(slide,drop);g.rotate(tilt)
        if beat==1 then g.scale(.98,.77) elseif beat==2 then g.scale(1,.92) end
        g.push();g.translate(2,3);figure(d,a,beat,true,spit);g.pop()
        figure(d,a,beat,false,spit)
        fx.kit(d,false,0,-6)
        if q then
            g.push();g.translate(0,d.cPose<3 and 19 or 6)
            nausea.draw(q,94,116,{x=d.x+d.cX,y=d.y+d.cY,rotation=d.cFace})
            g.pop()
        end
        g.pop()
        if d.cKind=="wire" then wire(d) end
        clip(d,t);g.setCanvas()
    end

    function cover.draw(d,age,k,live,mode,q)
        if not cover.on(d) or not picture(d) then return false end
        local fire=d.burn and not live and age>=fx.burnEnd(d) or false
        local beat=state(d,age,live,mode,q)
        local growth=d.cSettled and 1 or age<.4 and .55 or age<1.2 and .7 or age<2.5 and .87 or 1
        local fly=d.style and (age<.13 and .2 or age<.25 and .57 or age<.38 and .81 or 1) or 1
        local spit=d.spit and beat==4 and options().chest_blood~=false or false
        local step=k>0 and phase(k) or 0
        local t=tiles[d]
        if not t then
            slot=slot%96+1
            local prior=ring[slot]
            if prior then tiles[prior.owner],atlas[prior.owner]=nil,nil end
            t={owner=d,img=prior and prior.img or g.newCanvas(half*2,half*2)}
            t.img:setFilter("linear","linear")
            tiles[d]=t;ring[slot]=t
        end
        local o=options()
        local marks=dressing.visible(d) and d.mudWounds or nil
        local flow=not live and (d.style==4 or d.style==5 or d.style==6 or d.style and d.style>=10 or d.sever)
        local pulse=flow and min(25,floor((elapsed()-(d.mudTear or d.born or 0))*4)) or 0
        if q or t.sick or t.pulse~=pulse or t.flow~=o.flow_strength or t.fade~=fx.ground or t.marks~=marks or t.beat~=beat or t.growth~=growth or t.hits~=d.hits or t.step~=step
          or t.style~=d.style or t.fly~=fly or t.fire~=fire or t.frag~=d.fragment or t.melee~=d.melee
          or t.spit~=spit or t.smear~=o.blood_smears or t.pool~=o.back_pool or t.trauma~=o.trauma
          or t.turns~=o.pose_turns or t.size~=d.size or t.weather~=o.seasonal_decay then
            local img,list=source(d,k,fire)
            if not img then return false end
            saved(tile,d,t,img,list,k,live,beat,growth,fly,spit,q,fire)
            t.marks=marks
            t.pulse,t.flow,t.fade=pulse,o.flow_strength,fx.ground
            t.sick,t.beat,t.growth,t.hits,t.step=not not q,beat,growth,d.hits,step
            t.style,t.fly,t.fire,t.frag,t.melee=d.style,fly,fire,d.fragment,d.melee
            t.spit,t.smear,t.pool,t.trauma,t.turns,t.size,t.weather=spit,o.blood_smears,o.back_pool,o.trauma,o.pose_turns,d.size,o.seasonal_decay
        end
        local x,y=cover.center(d)
        g.setBlendMode("alpha","premultiplied");g.setColor(1,1,1,1)
        g.draw(t.img,x,y,0,.5,.5,half,half)
        g.setBlendMode("alpha")
        if d.burn and (live or age<fx.burnEnd(d)+1.6) then
            g.translate(x,y);g.scale(.5,.5)
            local t=floor(age*6)/6
            for i=1,6 do
                flicker(sin(i*13)*15,cos(i*5)*15,(18+11*sin(t*11+i))*(live and 1 or min(1,fx.burnEnd(d)+1.6-age)),t,i)
            end
        end
        return true
    end
    function cover.invalidate(d)
        if tiles[d] then tiles[d].blocks=nil;tiles[d].beat=nil end
    end
    function cover.reset()
        tiles,atlas,ring,slot=weak(),weak(),{},0
        hats=weak()
    end
end

-- Water in MnB and QM maps is ground geometry, in world coordinates.
-- Partition just the small patch underneath an effect at the shoreline.
-- Do not tint the soldier, bridge art or the whole screen.
do
    local list,n,tail,due,boxes,patches,cloud,obstacles
    local fade={.72,.45,.22,0}
    function fx.fade(d,k)
        if k<=0 or options().dry_pools==false then return 1 end
        return fade[phase(k)] or 0
    end
    function fx.resetWater()
        list,n,tail,due,boxes,patches,obstacles=nil,0,nil,0,{},weak(),{}
    end
    fx.resetWater()
    local function scan()
        local all=player and player.groundType
        if not all then return end
        if list==all and n==#all and tail==all[n] and clock<due then return end
        list,n,tail,due=all,#all,all[#all],clock+3
        local prev=boxes
        boxes,obstacles={},{}
        for _,a in ipairs(all) do
            local name=norm(a.name)
            local x,y,w,h,r=a.x,a.y,tonumber(a.width) or 0,tonumber(a.length or a.height) or 0,tonumber(a.radius) or 0
            if x and y then
                if name=="water" or name=="river" or name=="shallowwater" or name=="deepwater" or
                    a.water=="yes" or a.water==1 or a.water==true then
                    if w>0 and h>0 then boxes[#boxes+1]={x,y,x+w,y+h}
                    elseif r>0 then
                        for i=-6,5 do
                            local half=r*math.sqrt(max(0,1-((i+.5)/6)^2))
                            boxes[#boxes+1]={x-half,y+i*r/6,x+half,y+(i+1)*r/6}
                        end
                    end
                elseif w>0 and h>0 then
                    local mid=tonumber(a.midpoint) or 0
                    if mid>1 then obstacles[#obstacles+1]={mid-1,y,mid+1,y+h}
                    elseif name:find("sandbag") or name:find("barricade") or name=="wall" then
                        obstacles[#obstacles+1]={x,y,x+w,y+h}
                    end
                end
            end
        end
        local changed=#prev~=#boxes
        for i,v in ipairs(boxes) do
            local p=prev[i]
            if not p or v[1]~=p[1] or v[2]~=p[2] or v[3]~=p[3] or v[4]~=p[4] then changed=true;break end
        end
        if changed then patches=weak();fx.flush() end
    end
    function fx.blocked(x,y,bx,by)
        for _,a in ipairs(obstacles) do
            if max(x,bx)>=a[1] and min(x,bx)<=a[3] and max(y,by)>=a[2] and min(y,by)<=a[4] then
                local dx,dy=bx-x,by-y
                local lo,hi=0,1
                if dx~=0 then local l,r=(a[1]-x)/dx,(a[3]-x)/dx;lo=max(lo,min(l,r));hi=min(hi,max(l,r)) end
                if dy~=0 then local t,b=(a[2]-y)/dy,(a[4]-y)/dy;lo=max(lo,min(t,b));hi=min(hi,max(t,b)) end
                if hi>=lo and lo>0 then return true end
            end
        end
    end
    local function inside(x,y)
        for _,a in ipairs(boxes) do
            if x>=a[1] and y>=a[2] and x<a[3] and y<a[4] then return true end
        end
        return false
    end
    function fx.water(x,y)
        return options().water_blood~=false and inside(x,y)
    end
    local function build(x,y,r)
        local l,t,bottom,right=x-r,y-r,y+r,x+r
        local dry,wet={{l,t,right,bottom}},{}
        for _,a in ipairs(boxes) do
            if a[1]<right and a[3]>l and a[2]<bottom and a[4]>t then
                for i=#dry,1,-1 do
                    local p=dry[i]
                    local x1,y1,x2,y2=max(p[1],a[1]),max(p[2],a[2]),min(p[3],a[3]),min(p[4],a[4])
                    if x2>x1 and y2>y1 then
                        table.remove(dry,i)
                        wet[#wet+1]={x1,y1,x2,y2}
                        if x1>p[1] then dry[#dry+1]={p[1],p[2],x1,p[4]} end
                        if x2<p[3] then dry[#dry+1]={x2,p[2],p[3],p[4]} end
                        if y1>p[2] then dry[#dry+1]={x1,p[2],x2,y1} end
                        if y2<p[4] then dry[#dry+1]={x1,y2,x2,p[4]} end
                    end
                end
            end
        end
        return {x=x,y=y,wet=wet,dry=dry}
    end
    local function mist()
        for i=1,38 do
            local a=i*2.4
            local r=8+i%8
            local x,y=cos(a)*(8+i%25),sin(a)*(8+i%15)
            for j=5,1,-1 do
                g.setColor(.32+.03*sin(i),.013,.025,.032)
                g.ellipse("fill",x,y,r*j*.29,r*j*.20,13)
            end
        end
        for i=1,21 do
            g.setColor(.23,.007,.018,.047)
            g.ellipse("fill",0,0,29-i,21-i*.76)
        end
    end
    function fx.cloud(x,y,r,a)
        if a<=0 then return end
        if not cloud then cloud=saved(bake,128,mist) end
        stamp(cloud,x,y,r/36,a)
    end
    local function crop(b)
        local l,t=g.transformPoint(b[1],b[2])
        local r,bt=g.transformPoint(b[3],b[4])
        g.push("all")
        g.intersectScissor(floor(l+.5),floor(t+.5),max(0,floor(r+.5)-floor(l+.5)),max(0,floor(bt+.5)-floor(t+.5)))
    end
    function fx.shore(d,age,fade)
        if options().water_blood==false or not player or d.burn or d.trackOnly or graves.covered(d) or cover.on(d) then return false end
        scan()
        if #boxes==0 then return false end
        local p=patches[d]
        if not p or p.x~=d.x or p.y~=d.y then
            p=build(d.x,d.y,40);patches[d]=p
        end
        if #p.wet==0 then return false end
        local duration=tonumber(options().water_seconds) or 28
        local t=min(1,max(0,age/duration))
        local scale=min(1.3,(tonumber(options().back_pool) or 100)/100)
        if t<1 and fade>0 and scale>0 then
            local size=(d.style==4 and 1.25 or 1)*scale
            for _,b in ipairs(p.wet) do
                crop(b)
                local drift=floor(t*20)*.62
                fx.cloud(d.x+drift,d.y+sin(d.seed+drift*.47)*1.5,(11+20*math.sqrt(t))*size,.86*(1-t)^1.3*fade)
                fx.cloud(d.x+drift*1.53,d.y+3,(6+15*t)*size,.41*(1-t)^2*fade)
                g.pop()
            end
        end
        return true
    end
    -- Dry portions are cached with the body. The drifting part above
    -- expires without invalidating that settled image every frame.
    function fx.bank(d)
        local p=patches[d]
        if not p or not fx.wet then return end
        for _,b in ipairs(p.dry) do
            crop(b)
            local w=min(1.3,(tonumber(options().back_pool) or 100)/100)
            stain(d.x,d.y,15*w,d.seed,.87)
            stain(d.x-5,d.y+3,9*w,d.seed+2,.69)
            g.pop()
        end
    end
    function fx.wash(e,x,y,r,a)
        if not fx.water(x,y) then return false end
        if not e.bank then e.bank=build(x,y,18) end
        for _,p in ipairs(e.bank.wet) do
            crop(p);fx.cloud(x,y,r,a);g.pop()
        end
        return true
    end
    fx.scan=scan
end

-- Short-lived impact streams use a fixed-size queue, independent of
-- player.qmDeco. Each batch settles into world-space flecks. Pauses freeze
-- the stream and the expiry clock. Only a new impact can start another.
do
    local bursts,spots={},{}
    local caps={10,24,44}
    local function power()
        local o=options()
        if o.wounds==false or o.bleeding==false then return 0 end
        return min(1.5,(tonumber(o.flow_strength) or 100)*.01)
    end
    local function limit()
        return caps[tonumber(options().render_budget) or 2] or 24
    end
    local function append(a,v,n)
        while #a>=n do table.remove(a,1) end
        a[#a+1]=v
    end
    function fx.resetDrops() bursts,spots={},{} end
    function fx.shift(by)
        fx.indexReset();fx.resetWater()
        for _,v in ipairs(spots) do v.x=v.x-by;v.bank=nil end
        for _,v in ipairs(bursts) do
            if v.x then v.x=v.x-by end
            if v.mask and not v.d then v.mask.x=v.mask.x-by end
        end
    end
    local function rot(x,y,a,u,v)
        return x+u*cos(a)-v*sin(a),y+u*sin(a)+v*cos(a)
    end
    local function anchor(e)
        local s,d=e.s,e.d
        if s then
            local down=(tonumber(s.health) or 0)<=10 and tonumber(options().bleed_poses)~=0
            local u,v=dressing.offset(s,down,e.zone)
            return rot(s.x,s.y,s.rotation or 0,u,v)
        end
        local p=sites[e.style] or points[d.zone or 1] or points[1]
        local x,y=visibleCenter(d)
        local angle=d.rotation or 0
        local u,v=p[1]-47,p[2]-58
        if cover.on(d) then
            angle=d.cFace;u,v=u*.78,v*.62
        end
        return rot(x,y,angle,u*.51,v*.51)
    end
    local function admit(e,x,y,pad)
        local d=e.mask
        if not d then return true end
        local u,v=x-d.x,y-d.y
        if d.cKind=="wall" then
            return -(u-d.cX)*sin(d.cFace)+(v-d.cY)*cos(d.cFace)>=-16+pad
        end
        if e.rects then
            for _,r in ipairs(e.rects) do
                if u>=r[1]+pad and u<=r[3]-pad and v>=r[2]+pad and v<=r[4]-pad then return true end
            end
            return false
        end
        return true
    end
    local function new(e)
        if e.mask and e.mask.cFloor then
            e.rects={}
            for l,t,r,b in e.mask.cFloor:gmatch("([%d%.%-]+),([%d%.%-]+),([%d%.%-]+),([%d%.%-]+)") do
                e.rects[#e.rects+1]={tonumber(l),tonumber(t),tonumber(r),tonumber(b)}
            end
        end
        e.start,e.next=clock,0
        e.x,e.y=anchor(e)
        if not admit(e,e.x,e.y,2) then
            if e.d then e.x,e.y=visibleCenter(e.d) else e.x,e.y=e.s.x,e.s.y end
        end
        append(bursts,e,limit())
    end
    function fx.hit(s,r,v,seed)
        if power()<=0 or not valid(s.x,s.y) then return end
        local e={s=s,id=s.id,zone=v.site,mark=v,seed=seed,dir=r.angle or seed*.19,
            size=v.size,jet=v.size==3 or v.size>=2 and seed%4==1,duration=1.2+v.size*.65}
        local m={x=s.x,y=s.y,seed=seed}
        if options().cover_poses~=false then safe(cover.bind,m,s.x,s.y) end
        if cover.on(m) then e.mask=m end
        new(e)
    end
    local function bloody(style)
        return style==4 or style==5 or style==6 or style and style>=10 and style~=14 and style~=20
    end
    function fx.fatal(d,style,repeatShot)
        if not d or d.burn or d.press or d.trackOnly or power()<=0 or graves.covered(d) then return end
        if d.mudBleed and not repeatShot then return end
        local sever=bloody(style)
        local head=style==4
        local seed=d.seed+31*(d.hits or 0)
        local light=d.shot=="9mm" or d.shot=="pistol"
        local dir=repeatShot and (d.rotation or 0)+(d.lastAngle or 0) or d.angle or seed*.57
        if sever then
            local a=cover.on(d) and d.cFace or d.rotation or 0
            if head then dir=a-pi*.5+sin(seed)*.47
            else
                local p=sites[style]
                dir=a+math.atan2(p[2]-51,p[1]-47)+sin(seed)*.35
            end
        end
        new({d=d,mask=cover.on(d) and d or nil,style=style,seed=seed,dir=dir,
            jet=sever or d.zone==4 or not light and seed%3==0,neck=head,
            size=head and 5 or sever and 3.25 or light and 1 or 2.1,
            duration=head and 6.4 or sever and 3.8 or light and 1 or 2.2})
    end
    local function validBurst(e)
        local s=e.s
        if s then
            return s.id==e.id and s.dead~=1 and s.dead~=true and valid(s.x,s.y) and (s.health or 0)>0
                and e.mark.state==0 and s.mudWounds and dressing.enabled()
        end
        return not graves.covered(e.d)
    end
    local function path(e,angle,len)
        local x,y=e.x,e.y
        local u,v=x+len*cos(angle),y+len*sin(angle)
        if fx.blocked(x,y,u,v) or not admit(e,u,v,2) then
            for i=1,12 do
                local a,b=x+(u-x)*i/12,y+(v-y)*i/12
                if not admit(e,a,b,2) or fx.blocked(x,y,a,b) then
                    return x+(u-x)*(i-1)/12,y+(v-y)*(i-1)/12
                end
            end
        end
        return u,v
    end
    local function emit(e,t)
        local life=max(0,1-t/e.duration)
        local first=t==0
        local strength=power()
        local pressure=first and 1 or life*(e.jet and 1 or .38)
        local reach=(first and 17+e.size*7 or e.jet and 7+e.size*6.8 or 3+e.size*2)*pressure
        local n=max(1,floor((first and 4+e.size or e.jet and 3 or 1)*strength+.5))
        if limit()==10 then n=math.ceil(n*.55) end
        for i=1,n do
            local seed=e.seed+floor(t*53)+i*17
            local angle=e.dir+sin(seed*.73)*(first and .53 or e.jet and .25 or 1.5)
            local px,py=path(e,angle,reach*(.37+.63*math.abs(sin(seed*.38))))
            local r=(.52+sin(seed)^2*.57+e.size*.16)*strength
            if not e.jet and not first then r=r*1.34 end
            if admit(e,px,py,r*1.4) then
                append(spots,{x=px,y=py,r=r,a=angle,seed=seed,d=e.d,red=e.jet,
                    at=clock+.1+i*.016,wet=fx.water(px,py)},limit()*10)
            end
        end
    end
    function fx.trail(x,y,r,seed)
        if power()<=0 then return end
        fx.scan()
        append(spots,{x=x,y=y,r=2.6+seed%3*.25,a=r+pi*.5,seed=seed,trail=true,at=clock,wet=fx.water(x,y)},limit()*10)
    end
    function fx.update()
        if #bursts==0 and #spots==0 then return end
        if power()<=0 then fx.resetDrops();return end
        fx.scan()
        for i=#bursts,1,-1 do
            local e=bursts[i]
            local age=clock-e.start
            if age>=e.duration or not validBurst(e) then table.remove(bursts,i)
            elseif age>=e.next then
                if e.next>0 then
                    local x,y=anchor(e)
                    if e.s and (x-e.x)^2+(y-e.y)^2>40^2 then e.mask,e.rects=nil,nil end
                    if admit(e,x,y,2) then e.x,e.y=x,y end
                end
                emit(e,e.next)
                e.last=clock
                e.next=age+(e.jet and (.38+age*.056) or .55)
            end
        end
        local o=options()
        local life=tonumber(o.drop_seconds) or 45
        local steps=tonumber(o.step_seconds) or 60
        local decay=tonumber(o.decay) or 720
        local check=o.dry_pools~=false and decay>0 and elapsed()-decay
        for i=#spots,1,-1 do
            local p=spots[i]
            if clock-p.at>=(p.wet and min(life,12) or p.trail and steps or life) or graves.covered(p.d)
                or check and p.d and p.d.born and p.d.born<=check and fx.fade(p.d,progress(p.d))==0 then
                spots[i]=spots[#spots];spots[#spots]=nil
            end
        end
    end
    function fx.drops()
        if (#spots==0 and #bursts==0) or power()<=0 then return end
        local duration=tonumber(options().drop_seconds) or 45
        local cv=g.getCanvas()
        local w,h=g.getDimensions()
        if cv then w,h=cv:getDimensions() end
        -- Use the exact camera transform once for the ordinary translated
        -- world. Keep the full transform for rotated or scaled viewports.
        local ox,oy=g.transformPoint(0,0)
        local bx,by=g.transformPoint(1024,0)
        local cx,cy=g.transformPoint(0,1024)
        local translate=bx-ox==1024 and by==oy and cx==ox and cy-oy==1024
        local steps=tonumber(options().step_seconds) or 60
        local function near(x,y)
            local ax,ay=x+ox,y+oy
            if not translate then ax,ay=g.transformPoint(x,y) end
            return ax> -130 and ax<w+130 and ay> -130 and ay<h+130
        end
        for _,p in ipairs(spots) do
            local age=clock-p.at
            if age>=0 and near(p.x,p.y) and not graves.covered(p.d) then
                local t=age/(p.wet and min(12,duration) or p.trail and steps or duration)
                local a=min(1,(1-t)*3)*(p.d and fx.fade(p.d,progress(p.d)) or 1)
                if a>0 then
                    if p.wet then fx.wash(p,p.x,p.y,(2+t*8)*p.r,.44*(1-t)*a)
                    else
                        g.setColor((p.red and .39 or .24)-.13*t,.012+.019*t,.018,.86*a)
                        g.push();g.translate(p.x,p.y);g.rotate(p.a)
                        g.ellipse("fill",0,0,p.r*1.36,p.r*.81,7);g.pop()
                    end
                end
            end
        end
        for _,e in ipairs(bursts) do
            if validBurst(e) and near(e.x,e.y) then
                local age=clock-e.start
                local pulse=floor((clock-(e.last or e.start))*12)/12
                if pulse<.34 and (age<.35 or e.jet) then
                    local pressure=(1-age/e.duration)*power()
                    local n=e.neck and 3 or 2
                    for i=1,n do
                        local a=e.dir+sin(i*23+e.seed+floor(age*5))*.15
                        local length=(age<.35 and 13+e.size*7 or 6+e.size*6.7)*pressure
                        local reach=length*(.45+pulse*1.45)*(1-i*.10)
                        local x,y=path(e,a,reach)
                        local f=min(.9,pulse*2.5)
                        local x0,y0=e.x+(x-e.x)*f,e.y+(y-e.y)*f
                        g.setColor(.23,.004,.016,.87)
                        g.setLineWidth(1.15+e.size*.32*pressure)
                        g.line(x0,y0,x,y)
                        g.setColor(.5,.025,.038,.85)
                        g.setLineWidth(.72);g.line(x0,y0,x,y)
                        g.circle("fill",x,y,.55+e.size*.17,6)
                    end
                end
            end
        end
    end
    -- A neck stump feeds its own lobe. Smaller stumps add less blood.
    -- These pixels share the body's cache, terrain clipping and decay.
    function fx.stump(d,age)
        if power()<=0 or fx.ground==0 then return end
        local function lobe(style,start)
            if not bloody(style) then return end
            local p=sites[style]
            local neck=style==4
            local a,b=p[1]-47,p[2]-58
            if cover.on(d) then a,b=a*.77,b*.64 end
            local extent=min(1,.22+floor(max(0,start)*4)/(neck and 24 or 14))
            local r=(neck and 29 or 13)*math.sqrt(extent)*power()*min(1.3,(tonumber(options().back_pool) or 100)/100)
            stain(a,b,r,d.seed+style,.91)
            if neck then stain(a+sin(d.seed)*11,b-r*.48,r*.68,d.seed+7,.86) end
        end
        lobe(d.style,age)
        for _,k in ipairs(stages) do
            if d[k] then lobe(d[k],elapsed()-(d[k.."At"] or d.born or 0)) end
        end
    end
end

-- Use the public chain ahead of PerfKit's whole-layer baker. Filtering a
-- temporary view also handles existing blood on a loaded map or a broom.
do
    local labels={}
    local function bloodName(value)
        if type(value)~="string" then return false end
        if labels[value]~=nil then return labels[value] end
        local x=norm(value):gsub("%d+$","")
        local found=x=="blood" or x=="bloodfx" or x=="bloodstain" or x=="bloodspray"
            or x=="bloodsplat" or x=="bloodsplatter" or x=="bloodsplash" or x=="bloodpool"
            or x=="blooddrop" or x=="bloodspurt" or x=="bloodparticle" or x=="bloodmist"
            or x=="bloodtrail" or x=="bloodpuddle" or x=="bloodspatter" or x=="blooddecal"
            or x=="bloodsmear" or x=="bloodhit" or x=="bloodstains"
        labels[value]=found
        return found
    end
    function fx.native(v)
        return options().stock_blood~=true and type(v)=="table" and
            (bloodName(v.name) or bloodName(v.typez) or bloodName(v.sprite))
    end
    local steps,freshSteps=weak(),weak()
    local footprintOwner
    local function footprint(d)
        local name=d.name or d.typez or d.sprite
        if name~="stepBlood0" and name~="stepBlood1" then return false end
        if not (d.x and d.y and _G[name]) then return false end
        local p=steps[d]
        if not p or p.x~=d.x or p.y~=d.y or clock<p.at then
            p={x=d.x,y=d.y,at=clock};steps[d]=p;freshSteps[d]=p
        end
        return true
    end
    local function tracks()
        local life=tonumber(options().step_seconds) or 60
        for d,p in pairs(freshSteps) do
            local age=clock-p.at
            if age>=life then freshSteps[d]=nil end
            if age>=0 and age<life and player and p.x>=(player.screenx or 0)-40 and p.x<=(player.screenx or 0)+1320 then
                local img=_G[d.name or d.typez or d.sprite]
                if img and img.getDimensions then
                    local w,h=img:getDimensions()
                    g.setColor(.48,.27,.24,min(.79,(1-age/life)*1.8))
                    local z=(tonumber(d.size) or 5)/10
                    g.draw(img,p.x,p.y,d.rotation or 0,z,z,w/2,h/2)
                end
            end
        end
    end
    local scratch={}
    local function take(list,draw,layer,pass)
        if footprintOwner~=player then footprintOwner=player;steps,freshSteps=weak(),weak() end
        local out=list
        local hide=options().stock_blood~=true
        local bodies=layer=="decals"
        if hide or bodies then
            -- A single casualty can also leave a native _dead decal. Avoid
            -- submitting thousands of invisible placeholders. Only touch
            -- positively paired entries, and keep unmodified stock corpses.
            local l,t,r,b
            if bodies and not PerfKit and g.inverseTransformPoint then
                local cv=g.getCanvas()
                local w,h=g.getDimensions()
                if cv then w,h=cv:getDimensions() end
                l,t=g.inverseTransformPoint(0,0)
                r,b=g.inverseTransformPoint(w,h)
                if r<=l or b<=t then l=nil end
            end
            local tmp=scratch[layer] or {}; scratch[layer]=tmp
            local n=0
            for i=1,#list do
                local d=list[i]
                local skip=bodies and footprint(d) or hide and (bloodName(d.name) or bloodName(d.typez) or bloodName(d.sprite))
                if not skip and bodies and d.mudBodyNo and d.x and d.y then
                    skip=l and (d.x<l-160 or d.x>r+160 or d.y<t-160 or d.y>b+160)
                        or M.burnedDeco(d)
                end
                if not skip then
                    n=n+1;tmp[n]=d
                end
            end
            for j=#tmp,n+1,-1 do tmp[j]=nil end
            out=tmp
        end
        local go=pass or draw
        go(out)
        if layer=="decals" then safe(saved,tracks);safe(saved,fx.drops) end
    end
    local lastPK,oldStock,oldBody,wrapped
    function fx.install()
        local D=QM and QM.Draw
        if not D or not D.take then return end
        local pk=rawget(_G,"PerfKit")
        if not wrapped or pk~=lastPK then
            for _,layer in ipairs({"decals","particles","top_particles"}) do
                D.take(layer,take,"mud_and_gore",{whole=true})
            end
            D.take("mod_decals",fx.batch,"mud_and_gore")
            lastPK,wrapped=pk,true
        end
        local stock,body=options().stock_blood==true,options().living_wounds~=false
        if oldStock~=nil and (stock~=oldStock or body~=oldBody) and QM.Decals.changed then QM.Decals.changed() end
        oldStock,oldBody=stock,body
    end
    function fx.layerReset()
        scratch={}
        fx.indexReset();fx.flush();fx.resetWater();fx.resetDrops()
    end
end

local function contactFrame(s,frame,hit)
    local w,h=frame:getDimensions()
    g.translate(s.x,s.y);g.rotate(tonumber(s.rotation) or 0);g.scale(.5)
    g.draw(frame,0,0,0,1,1,w/2,h/2)
    local x=hit.seed%2==0 and -10 or 10
    if not dressing.visible(s) then
        blood.mark(frame,x,-3,9,hit.seed,1.26,0)
        incision(hit.mark,hit.seed,x,-3)
    end
    if clock-hit.time<.31 then
        g.scale(.44);g.rotate(hit.seed);spray(hit.seed,false)
    end
    return true
end

local function patientFrame(s,shadow,mode,q)
    local d=fx.patient(s)
    d.mudWounds=s.mudWounds
    local img=picture(d)
    if not img then return false end
    if options().cover_poses~=false then
        if not d.x or math.abs(d.x-s.x)>2 or math.abs(d.y-s.y)>2 or d.cRetry and clock>=d.cRetry then
            d.x,d.y=s.x,s.y
            d.cKind,d.cFloor,d.cRetry=nil,nil,nil
            safe(cover.bind,d,s.x,s.y)
            if not d.cKind then d.cRetry=clock+.85 end
            cover.invalidate(d)
        end
        if cover.on(d) then
            if shadow then return true end
            d.fragment=not dressing.visible(d) and frag.current(s) or nil
            local hit=slashes[s]
            if hit and s.health<hit.hp then d.melee=hit.mark end
            if safe(saved,cover.draw,d,clock-d.start,0,true,mode,q) then
                d.shown=true;cover.last[s]=d
                return true
            end
        end
    end
    cover.last[s]=nil
    local offset=shadow and 2 or 0
    g.translate(s.x+offset,s.y+offset)
    g.rotate(mode>=2 and options().seek_safety~=false and not q and d.facing or tonumber(s.rotation) or 0);g.scale(.5)
    d.fragment=not dressing.visible(d) and frag.current(s) or nil
    local drawn=patientPose(d,img,clock-d.start,mode,shadow,tonumber(options().pose_turns) or 1,q,s)
    if drawn and not shadow then
        d.shown=true
        local hit=slashes[s]
        if hit and not dressing.visible(d) and s.health<hit.hp then incision(hit.mark,hit.seed,0,-15) end
    end
    return drawn
end

-- A uniform-specific, four-cel reaching cycle. With vanilla art sample
-- the sleeve and fingertips from the soldier's actual idle frame once.
do
    local frames=weak()
    local function build(img,beat)
        local raw=readSprite(img)
        local w,h=raw:getDimensions()
        local x,y=floor(w/2),floor(h/2)
        if w<60 or h<60 then raw:release();return img end
        local function cloth(a,b,c)
            local best,rgb=0,c
            for j=-3,3 do for i=-3,3 do
                local r,v,b1,alpha=raw:getPixel(x+a+i,y+b+j)
                local score=r+v+b1
                if alpha>.84 and score>best and score<2.89 then best,rgb=score,{r,v,b1} end
            end end
            return rgb
        end
        local sleeve=cloth(-21,-6,cloth(21,1,{.28,.29,.2}))
        local hand=cloth(11,20,cloth(-12,10,sleeve))
        -- Clear only the dangling forearms below the sleeves.
        for j=y+7,h-1 do for i=0,w-1 do
            if (i-x)^2+(j-y)^2>12^2 then raw:setPixel(i,j,0,0,0,0) end
        end end
        local body=g.newImage(raw);raw:release()
        local cv=g.newCanvas(math.max(100,w),math.max(100,h))
        g.setCanvas(cv);g.setScissor();g.setShader();g.setStencilTest();g.origin()
        g.clear(0,0,0,0);g.translate(cv:getWidth()/2,cv:getHeight()/2)
        g.setBlendMode("alpha");g.setColor(1,1,1,1);g.draw(body,-x,-y)
        for _,side in ipairs({-1,1}) do
            local n=(beat+(side<0 and 2 or 0)-1)%4+1
            local ex,ey=side*(21+n%2*3),({14,18,11,15})[n]
            local ax,ay=side*({13,18,28,23})[n],({40,42,31,36})[n]
            g.setColor(.07,.06,.05,1);g.setLineWidth(12);g.line(21*side,3,ex,ey,ax,ay-3)
            g.setColor(sleeve);g.setLineWidth(8);g.line(21*side,2,ex,ey,ax,ay-3)
            g.setColor(.13,.12,.09,.75);g.setLineWidth(1.2)
            g.line(ex-side*2,ey,ax-side*2,ay-4);g.line(ax-4,ay-5,ax+4,ay-5)
            g.setColor(.07,.06,.05,1);g.circle("fill",ax,ay,5.4)
            g.setColor(hand);g.circle("fill",ax,ay,3.7)
            g.setColor(.12,.09,.065,.8);g.setLineWidth(1);g.line(ax-1,ay,ax-1,ay+4)
        end
        g.setCanvas();local pixels=cv:newImageData();local out=g.newImage(pixels)
        cv:release();pixels:release();body:release()
        return out
    end
    function fx.running(d,beat)
        local f=RealUniform
        if d.kit and f and f.actionFrame then
            local img=f.actionFrame(d.kit,"idle","burn",beat)
            if img then return img end
        end
        local name=(d.tag or "allied").."_idle"
        local img=germanSide and germanSide.originalPicture and germanSide.originalPicture(name) or _G[name] or allied_idle
        if img and GSJager and (d.gsMountain or d.gasLook) then
            img=GSJager.frame({gsMountain=d.gsMountain,gasLook=d.gasLook,state="idle"},img,img:getWidth(),img:getHeight(),false)
        end
        if not img then return end
        local a=frames[img] or {};frames[img]=a
        if not a[beat] then a[beat]=saved(build,img,beat) end
        return a[beat]
    end
end
function fx.reach(d,age)
    local t=floor(max(0,age)*6)
    local img=fx.running(d,t%4+1)
    if not img then return false end
    local w,h=img:getDimensions()
    local beat=t%4
    local lean=(beat==1 and .08 or beat==3 and -.08 or 0)
    g.translate(d.x,d.y);g.rotate((d.rotation or 0)+lean)
    g.setColor(.92,.83,.75,1);g.draw(img,0,beat%2,0,.5,.5,w/2,h/2)
    g.rotate(-(d.rotation or 0)-lean)
    for i=-2,2 do flicker(i*4,3,14+(t+i)%4*3,t/7,i+d.seed) end
    return true
end
local function drawFrame(s,shadow,frame,q)
    if not s then return false end
    if s.dead==1 or s.dead==true then
        local d=remains[s] or broken[s] or marks[s]
        return d and (dressing.visible(d) or cover.on(d) or d.shot or d.burn or d.style or (d.zone and progress(d)>0)) and picture(d)~=nil or false
    end
    local hit=slashes[s]
    if hit and (hit.id~=s.id or clock-hit.time>2 or options().melee_marks==false) then
        slashes[s],hit=nil,nil
    end
    if hit and not shadow and frame and (tonumber(s.health) or 0)>10 and s.health<hit.hp
        and (tonumber(s.onFire) or 0)<=0 and not active[s] then
        return safe(saved,contactFrame,s,frame,hit) or false
    end
    if not shadow and frame and (tonumber(s.health) or 0)>10
        and (tonumber(s.onFire) or 0)<=0 and not active[s] then
        local f=not dressing.visible(s) and frag.current(s)
        if f then return safe(saved,frag.standing,s,frame,f) or false end
    end
    if isBleeding(s) then
        local mode=tonumber(options().bleed_poses) or 2
        if mode>0 then return safe(saved,patientFrame,s,shadow,mode,q) or false end
    end
    patients[s]=nil
    local d=active[s]
    if not d or options().burns==false or (tonumber(s.onFire) or 0)<=0 then return false end
    if shadow then return true end
    if d.runner and not d.interrupted and not cover.on(d) and clock-d.begin<fx.runTime then
        if safe(saved,fx.reach,d,clock-d.begin) then return true end
    end
    if cover.on(d) and safe(saved,cover.draw,d,clock-d.begin,0,true,2) then return true end
    return safe(function()
        saved(burn,d,clock-d.begin);return true
    end) or false
end
function M.burnFrame(s,shadow,frame)
    if stockMode() then return false end
    local original=frame
    if s and s.dead~=1 and s.dead~=true then
        if not shadow then safe(dressing.sync,s) end
        if s.mudWounds and frame and not shadow and not active[s] then
            if not isBleeding(s) or tonumber(options().bleed_poses)==0 then
                frame=safe(dressing.frame,frame,s,s.state) or frame
            end
        end
    end
    local q=s and nausea.current(s)
    if s and not active[s] and s.mudWounds and not q and fx.reaction(s) and safe(saved,fx.reacting,s,frame,shadow) then return true end
    local drawn=drawFrame(s,shadow,frame,q)
    if not drawn and frame~=original then drawn=safe(dressing.show,s,frame) or false end
    if not q or shadow or not frame or (q.down and drawn) then return drawn end
    return safe(saved,nausea.frame,s,frame,q,drawn) or drawn
end
-- Keep the vanilla entry for save compatibility. Hide only a matching
-- body in this render pass, and let it appear again with the mod disabled.
local blank,hidden=nil,weak()
-- A replaced figure already carries its equipment. The vanilla draw may
-- still run its accessory pass using the upright position and rotation.
-- Only return local sprite references for this one soldier.
function M.packLayers(s,r1,r2,f1,f2,e1,e2,frag)
    local d
    if s and (s.dead==1 or s.dead==true) then d=remains[s] or broken[s] or marks[s]
    elseif s and isBleeding(s) then d=patients[s] end
    local n=d and d.mudCarry
    if n then
        if not blank then
            local px=love.image.newImageData(1,1)
            blank=g.newImage(px);px:release()
        end
        if n%4==1 then r1,r2=blank,blank
        elseif n%4==2 then f1,f2=blank,blank
        elseif n%4==3 then e1,e2=blank,blank end
        if n>=4 then frag=blank end
    end
    return r1,r2,f1,f2,e1,e2,frag
end
function M.burnedDeco(b)
    if stockMode() then return end
    if b and fx.native(b) then
        blank=blank or g.newImage(love.image.newImageData(1,1))
        return blank
    end
    if not b or not valid(b.x,b.y) then return end
    if not hidden[b] and not b.mudBodyNo and not b.mudGoreSeed and not tostring(b.qmBase or b.name):match("_dead") then return end
    if hidden[b]==nil and player and player.qmDeco then
        hidden[b]=b.mudBodyNo and fx.lookup(b.mudBodyNo) or false
        if not b.mudBodyNo then for i=#player.qmDeco,1,-1 do
            local q=player.qmDeco[i]
            if not b.mudBodyNo and q.name==key and (q.burn or q.shot or (q.zone and b.mudGoreSeed)) and (not b.mudGoreSeed or b.mudGoreSeed==q.seed) and math.abs(b.x-q.x)<2 and math.abs(b.y-q.y)<2 then
                hidden[b]=q; break
            end
        end end
    end
    local d=hidden[b]
    if not d then return end
    if graves.covered(d) then
        blank=blank or g.newImage(love.image.newImageData(1,1))
        return blank
    end
    if d.trackOnly then return end
    local img=picture(d)
    if not img then return end
    -- Ordinary wounds share this hook with the game's own body. Leave
    -- it visible unless we actually have a frame to replace it with.
    if not d.press and not dressing.visible(d) and not cover.on(d) and not d.burn and not d.shot and not (d.zone and progress(d)>0)
        and fx.snowStep(d)==0 and fallen.image(d,img)==img then return end
    blank=blank or g.newImage(love.image.newImageData(1,1))
    return blank
end

-- A vehicle only leaves a mark after measured travel. Test two narrow lanes
-- along the swept hull, never a blast circle. All distances are world units.
do
    local sizes={panzer=15,panzer4=15,pz4=15,pziv=15,stug=15,stug3=15,panther=17,tiger=18,tiger2=19,
        kingtiger=19,jagdpanther=17,flakpanzer=15,brummbar=16,sherman=15,churchill=17,m4=15,m4a3=15,m10=15,
        marder=13,stuart=12,halftrack=11,sdkfz251=11,m3halftrack=11,hellcat=14,tank=16}
    local history,images,owner=weak(),weak()
    local function vehicle(v)
        if not v or not valid(v.x,v.y) or v.dead==1 or v.dead==true or (tonumber(v.health) or 1)<=0 then return end
        local tag=norm(v.tag or v.name):gsub("^gsv",""):gsub("clear$","")
        return sizes[tag] or (v.tank==1 or v.tank==true or v.tracked==true) and 15
    end
    local function movement(v,p)
        if not p or p.id~=v.id then return end
        local dx,dy=v.x-p.x,v.y-p.y
        local z=dx*dx+dy*dy
        if z<.001 or z>10000 then return end
        local len=math.sqrt(z)
        return dx/len,dy/len,len
    end
    local function press(d,x,y,v,gauge,u,w,len)
        local dx,dy=x-v.x,y-v.y
        local side=dy*u-dx*w
        local forward=dx*u+dy*w
        local radius=gauge*1.84
        local angle=d.rotation or 0
        local transverse=math.abs(cos(angle)*u+sin(angle)*w)
        local reach=12*transverse+24*math.sqrt(max(0,1-transverse*transverse))
        if math.abs(math.abs(side)-gauge)>reach+4 or forward>radius+24 or forward< -radius-len-24 then return end
        local extent=min(70,math.ceil((radius-forward)*2/12)*12)
        if d.press and (extent<=d.press or cos(d.trackAngle)*u+sin(d.trackAngle)*w<.65) then return end
        if not d.press then
            fx.halt(d)
            d.trackAngle=math.atan2(w,u);d.cross=side;d.gauge=gauge
        end
        d.press,d.mudTear=extent,elapsed()
        return true
    end
    local function contact(d,v,gauge,u,w,len)
        if d.burn or d.trackOnly or d.buried or cover.on(d) or graves.covered(d)
           or d.press==70 or (d.style and d.style<=3) then return end
        local x,y=visibleCenter(d)
        if press(d,x,y,v,gauge,u,w,len) then
            d.treadX,d.treadY=x-d.x,y-d.y
        end
    end
    function fx.treads()
        if not player or player.gameState~=0 or options().tread_damage==false or player.paused==true or pause==true or (tonumber(pause) or 0)~=0 then return end
        if owner~=player.deployedVehicles then owner=player.deployedVehicles;history=weak() end
        for _,v in ipairs(owner or {}) do
            local gauge=vehicle(v)
            if gauge then
                local p=history[v]
                local u,w,len=movement(v,p)
                if u and len>=2 then fx.eachTread((p.x+v.x)*.5,(p.y+v.y)*.5,contact,v,gauge,u,w,len) end
                if not u or len>=2 then
                    p=p or {};p.x,p.y,p.id=v.x,v.y,v.id;history[v]=p
                end
            end
        end
    end
    -- Called inside gib(), before the post-update sweep and the normal
    -- explosion dismemberment. Do not reinterpret an identified explosive.
    function fx.runover(s,d,old)
        if options().tread_damage==false then return end
        for _,v in ipairs(player.deployedVehicles or {}) do
            local gap=vehicle(v)
            if gap then
                local u,w,len=movement(v,history[v])
                if u and math.abs((s.y-v.y)*u-(s.x-v.x)*w)<=gap+10 then
                    d.rotation=tonumber(s.rotation) or 0
                    if press(d,s.x,s.y,v,gap,u,w,len) then
                        local a=patients[s]
                        local down=a and fx.action(a,clock-a.start,true,tonumber(options().bleed_poses) or 2)=="prone"
                        d.rest=old and old.rest or (down or norm(s.state):find("prone")) and 4+d.seed%2 or 1+d.seed%3
                        d.rotation=down and a.facing or old and old.rotation or d.rotation
                        d.style=nil
                        return true
                    end
                    d.rotation=nil
                end
            end
        end
    end
    -- Bake in vehicle space. Only strips already passed over by a tread
    -- are dragged and flattened. The other side retains the actual uniform.
    local function bake(d,img,k)
        local delta=(d.rotation or 0)-d.trackAngle
        local pad=80
        local src=g.newCanvas(160,160)
        g.setCanvas(src);g.origin();g.setScissor();g.setShader();g.setStencilTest()
        g.clear(0,0,0,0);g.setBlendMode("alpha");g.setColor(1,1,1,1)
        g.translate(pad,pad);g.rotate(delta)
        if d.style and d.style>3 then
            local parts=split(img,d.style)
            if parts and parts[1] then img=parts[1].img end
        end
        img=removePieces(d,img)
        local w,h=img:getDimensions()
        g.setColor(1,1,1,1);g.draw(img,0,0,0,1,1,w/2,h/2)
        fx.kit(d,(d.rest or 0)>=4,0,-14)
        local out=g.newCanvas(160,160)
        g.setCanvas(out);g.origin();g.clear(0,0,0,0)
        local edge=pad+d.press
        local quad=g.newQuad(0,0,1,1,160,160)
        local function lane(y)
            local b=2*d.cross+y-pad
            return b-(b>0 and 2 or -2)*d.gauge
        end
        g.setBlendMode("alpha","premultiplied")
        quad:setViewport(edge,0,160-edge,160)
        g.draw(src,quad,edge,0)
        local width=d.gauge*.72
        local stain=fx.fade(d,k)
        local function point(y)
            local x2,y2=pad-y*sin(delta),pad+y*cos(delta)
            return x2,y2,edge>=x2 and math.abs(lane(y2))<=width
        end
        local hx,hy,head=point(-33)
        local bx,by,belly=point(-5)
        for y=0,159 do
            quad:setViewport(0,y,edge,1)
            local dist=lane(y)
            if math.abs(dist)<width then
                local force=1-math.abs(dist)/width
                local jitter=(d.seed+37*y+floor(y/3))%7
                local slide=math.floor(force*(5+jitter))
                local shift=math.floor(dist*force*.8)
                g.setColor(.28*stain,.016*stain,.008*stain,.68*stain)
                g.draw(src,quad,-8-jitter,y,0,1.16,1)
                g.setColor(.61,.33,.28,.98)
                g.draw(src,quad,slide,y+shift,0,1,2)
            else
                g.setColor(1,1,1,1);g.draw(src,quad,0,y)
            end
        end
        g.setBlendMode("alpha")
        if head then
            g.setColor(.19,.022,.014,.96);g.ellipse("fill",hx+3,hy,12,6)
            g.setColor(.085,.075,.05,1);g.polygon("fill",hx-6,hy-3,hx+2,hy-7,hx+14,hy-4,hx+17,hy+1,hx-4,hy+2)
            g.setColor(.26,.25,.18,1);g.polygon("fill",hx-4,hy-3,hx+3,hy-6,hx+11,hy-4,hx+14,hy,hx+2,hy)
            g.setColor(.075,.056,.031,1);g.setLineWidth(1);g.line(hx+4,hy-5,hx+1,hy-3,hx+7,hy)
        end
        if belly then
            g.setColor(.16,.026,.02,.98);g.ellipse("fill",bx+2,by,11,7)
            for i=1,5 do
                local x,y=bx+3*i,by+sin(d.seed+i*2)*5
                g.setColor(.27,.048,.038,1);g.setLineWidth(3);g.ellipse("line",x,y,3+i%2,2.8)
                g.setColor(.62,.21,.14,.78);g.setLineWidth(1);g.line(x-2,y-2,x+1,y-3,x+3,y-1)
            end
        end
        g.setCanvas();quad:release();src:release()
        return out
    end
    function fx.flatten(d,k)
        local o=images[d]
        local stage=k>0 and phase(k) or 0
        if not o or o.stage~=stage or o.extent~=d.press or o.hits~=d.hits or o.rest~=d.rest then
            local img=fallen.image(d,agedBody(d,k))
            if not img then return end
            o={img=saved(bake,d,img,k),stage=stage,extent=d.press,hits=d.hits,rest=d.rest}
            images[d]=o
        end
        local s=(d.size or 5.1)/10
        g.translate(d.x+(d.treadX or 0),d.y+(d.treadY or 0));g.rotate(d.trackAngle);g.scale(s)
        g.setColor(1,1,1,1);g.setBlendMode("alpha","premultiplied");g.draw(o.img,-80,-80)
        return true
    end
end
local function render(d,previewTime,previewDecay)
    if graves.covered(d) then return graves.draw(d) end
    if d.trackOnly then return end
    local k=previewDecay or progress(d)
    if d.press and safe(saved,fx.flatten,d,k) then return end
    if fx.wet then
        fx.ground=fx.fade(d,k)
        fx.bank(d)
        fx.ground=0
    end
    if cover.on(d) then
        local age=previewTime or (d.born and max(0,elapsed()-d.born) or 30)
        if d.burn then age=(d.interrupted or d.sever) and 90 or max(0,age+(d.fireAge or 0)) end
        if safe(saved,cover.draw,d,age,k,false,2) then return end
    end
    if d.burn then
        local t=previewTime or (d.fireAge and d.born and d.fireAge+max(0,elapsed()-d.born)) or 90
        if t<0 and d.runner and not d.interrupted and not d.sever and not cover.on(d)
            and safe(saved,fx.reach,d,fx.runTime+t) then return end
        saved(burn,d,(d.interrupted or d.sever) and 90 or max(0,t),k)
    end
    g.translate(d.x,d.y);g.rotate(d.rotation)
    local s=(tonumber(d.size) or 5.1)/10
    g.scale(s,s)
    g.push()
    if d.shot then ballistic(d,k,previewTime)
    elseif d.style then blast(d,k,previewTime)
    elseif not d.burn then
        -- An ordinary wound normally sits on top of the stock corpse.
        -- Only replace the body if its corresponding image was resolved.
        local carried=d.mudBleed and dressing.visible(d)
        if carried then backPool(d,0,-10) end
        local posed,img=false,nil
        if k>0 or d.rest or dressing.visible(d) or fx.snowStep(d)>0 then
            local original=agedBody(d,k)
            img=fallen.image(d,original)
            posed=img~=original
            if img and (k>0 or posed or dressing.visible(d) or fx.snowStep(d)>0) then
                local w,h=img:getDimensions()
                if posed then
                    g.setColor(.04,.03,.02,.42);g.draw(img,2,3,0,1,1,w/2,h/2)
                end
                g.setColor(1,1,1,1);g.draw(img,0,0,0,1,1,w/2,h/2)
            end
        end
        img=img or picture(d)
        fx.kit(d,(d.rest or 0)>=4,0,-14)
        blood.follow(d,img,k,posed)
        if d.melee then
            blood.mark(img,0,-15,d.melee=="stab" and 10 or 12,d.seed,d.seed%3==0 and 2.47 or .67,k)
            if k<1 then
                stain(1,-11,11,d.seed,.65)
                incision(d.melee,d.seed,0,-15)
            end
        elseif not carried then wound(d,posed,img,k) end
    end
    g.pop()
    if k<1 then
        if d.motion then g.translate(0,-struggle(d,previewTime)) end
        again(d)
    end
end
-- Composite once per settled stage. Sample the rendered silhouette,
-- including cover occlusion and missing pieces, never a rectangular patch.
do
    local layer,shader
    function fx.snowRender(d,t,k)
        local n=fx.snowStep(d)
        if n<=0 or fx.wet or fx.moving(d) or graves.covered(d) then return render(d,t,k) end
        layer=layer or g.newCanvas(256,256)
        shader=shader or g.newShader([[
            extern number depth;
            extern number salt;
            float flake(vec2 p) {
                return fract(sin(dot(p+salt,vec2(12.9898,78.233)))*43758.5453);
            }
            float drift(vec2 p) {
                vec2 a=floor(p), f=fract(p);
                f=f*f*(3.0-2.0*f);
                return mix(mix(flake(a),flake(a+vec2(1.,0.)),f.x),
                           mix(flake(a+vec2(0.,1.)),flake(a+vec2(1.,1.)),f.x),f.y);
            }
            vec4 effect(vec4 tint,Image img,vec2 uv,vec2 xy) {
                vec4 c=Texel(img,uv);
                if(c.a<.04) return c;
                vec2 p=floor(uv*256.);
                float grain=flake(p);
                float mass=drift(p*.055)*.49+drift(p*.21)*.29+drift(p*.46)*.12+grain*.1;
                float rim=Texel(img,uv+vec2(0.,-.0078)).a-Texel(img,uv+vec2(0.,.0078)).a;
                float light=.77+mass*.14+grain*.048-rim*.065;
                float weight=smoothstep(.48,.975,c.a)*smoothstep(.06,.86,depth*1.32+mass-.57);
                float detail=clamp(dot(c.rgb,vec3(.25,.6,.15)),0.,1.);
                vec3 snow=vec3(.93,.978,1.)*c.a*(light+detail*.08);
                return vec4(mix(c.rgb,snow,weight*.94),c.a);
            }
        ]])
        g.push("all");g.setCanvas(layer);g.origin();g.setScissor();g.setShader();g.setStencilTest()
        g.clear();g.translate(128-d.x,128-d.y);render(d,t,k);g.pop()
        g.setShader(shader);shader:send("depth",n/12);shader:send("salt",(d.seed or 0)%113)
        g.setColor(1,1,1);g.setBlendMode("alpha","premultiplied");g.draw(layer,d.x-128,d.y-128)
    end
end

local function paintCasualty(d)
    local k=progress(d)
    local age=d.born and max(0,elapsed()-d.born) or 30
    fx.ground=fx.fade(d,k)
    fx.wet=fx.shore(d,age,fx.ground)
    if d.burn and age+(d.fireAge or 0)<fx.flameTime(d) and not (mnbCoop and mnbCoop.battle and mnbCoop.battle.viewing) then d.mudSnowStart=player.mudSnowClock or 0 end
    if not fx.cached(d,k,age,fx.snowRender) then
        saved(fx.snowRender,d,nil,k)
        if d.burn and not graves.covered(d) then fx.smoulder(d,age+(d.fireAge or 0)) end
    end
end
local function draw(d)
    if stockMode() then return end
    if g.transformPoint then
        local x,y=g.transformPoint(d.x,d.y)
        local c=g.getCanvas()
        local w,h
        if c then w,h=c:getDimensions() else w,h=g.getDimensions() end
        local ex,ey=g.transformPoint(d.x+150,d.y)
        local pad=math.abs(ex-x)+math.abs(ey-y)+20
        if x < -pad or y < -pad or x>w+pad or y>h+pad then return end
    end
    safe(saved,paintCasualty,d)
    fx.ground,fx.wet=1,false
end
-- Includes selected user-provided voice clips. Look up
-- the current voice bank each time so German Side's swaps are respected.
local voices={}
do
    local activeVoice,nextSound,nextCheck=nil,0,0
    local queue,down,last={},weak(),{}
    local shots,cycles=weak(),{}
    local custom={}
    local function playback(src)
        if not src or not src.clone then return end
        if not src.isPlaying then return false end
        local ok,state=pcall(src.isPlaying,src)
        if ok then return state end
    end
    function M.speaking()
        if not activeVoice then return false end
        local state=playback(activeVoice.src)
        if state==nil then activeVoice=nil end
        return state or false
    end
    local function level()
        if not player or player.option_volume==0 or player.option_volume==false then return 0 end
        return min(1,max(0,(tonumber(options().casualty_volume) or 100)*.01))
    end
    local function stop()
        local v=activeVoice
        activeVoice=nil
        if v then pcall(v.src.stop,v.src) end
    end
    function voices.clear()
        stop()
        queue,down,last={},weak(),{}
        shots,cycles=weak(),{}
        nextSound,nextCheck=0,0
    end
    -- Optional user recordings in the game's LÖVE save directory. Read
    -- only the named shared, US and German banks in this directory.
    local function localBank(kind,side)
        local prefix=side and side.."/" or ""
        local key=prefix..kind
        if custom[key] then return custom[key] end
        local pool={}
        custom[key]=pool
        local fs=love.filesystem
        if not (fs and fs.getInfo and love.audio and love.audio.newSource) then return pool end
        for i=1,8 do
            for _,ext in ipairs({".ogg",".wav",".mp3"}) do
                local path="MudAndGoreVoices/"..prefix..kind..i..ext
                local info=fs.getInfo(path,"file")
                if info and info.size and info.size<=2097152 then
                    local ok,src=pcall(love.audio.newSource,path,"static")
                    if ok and src then pool[#pool+1]=src;break end
                end
            end
        end
        return pool
    end
    local function pick(name,count,seed,bank)
        local start,only=seed%count
        for i=0,count-1 do
            local n=1+(start+i)%count
            local v=bank and bank[n] or rawget(_G,name..n)
            if playback(v)~=nil then
                if v~=last[name] then last[name]=v;return v end
                only=v
            end
        end
        return only
    end
    -- QM automatically registers the short OGG files under assets/sounds.
    -- Resolve just the requested bank once. Keep the native pools untouched.
    local built,entries={},{
        de_moan={"mag_demoan","mag_degrunt","mag_groan"},
        us_moan={"mag_usmoan","mag_usgrunt","mag_groan"},
        de_cry={"mag_decry","mag_wail","mag_degrunt"},
        us_cry={"mag_uscry","mag_usgasp","mag_wail"},
        choke={"mag_choke","mag_cough"},
        wheeze={"mag_breath","mag_pant","mag_wheeze"},
        rattle={"mag_rattle","mag_last"}
    }
    local additions={
        de_flinch={"magmb_shared_flinch_a","magmb_shared_flinch_b","magmb_shared_flinch_c","magmb_shared_flinch_d","magmb_shared_flinch_e",
            "magmb_shared_flinch_f","magmb_shared_flinch_g","magmb_shared_flinch_h","magmb_shared_flinch_i","magmb_shared_flinch_j",
            "magmb_shared_flinch_k","magmb_de_flinch_a"},
        us_flinch={"magmb_shared_flinch_a","magmb_shared_flinch_b","magmb_shared_flinch_c","magmb_shared_flinch_d","magmb_shared_flinch_e",
            "magmb_shared_flinch_f","magmb_shared_flinch_g","magmb_shared_flinch_h","magmb_shared_flinch_i","magmb_shared_flinch_j",
            "magmb_shared_flinch_k"},
        de_impact={"magmb_shared_impact_a","magmb_shared_impact_b","magmb_shared_impact_c","magmb_shared_impact_d","magmb_shared_impact_e",
            "magmb_shared_impact_f","magmb_shared_impact_g","magmb_shared_impact_h","magmb_shared_impact_i","magmb_shared_impact_j"},
        us_impact={"magmb_shared_impact_a","magmb_shared_impact_b","magmb_shared_impact_c","magmb_shared_impact_d","magmb_shared_impact_e",
            "magmb_shared_impact_f","magmb_shared_impact_g","magmb_shared_impact_h","magmb_shared_impact_i","magmb_shared_impact_j",
            "magmb_us_impact_a","magmb_us_impact_b"},
        us_abdomen={"magmb_us_abdomen_a","magmb_us_abdomen_b"},
        us_face={"magmb_us_face_a"},
        us_legwound={"magmb_us_leg_a","magx_us_leg_aa","magx_us_leg_ab","magx_us_leg_ad","magmb_shared_impact_a",
            "magmb_shared_impact_e","magmb_shared_impact_i"},
        de_legwound={"magmb_shared_impact_a","magmb_shared_impact_b","magmb_shared_impact_e","magmb_shared_impact_i","magmb_shared_impact_j"},
        de_cry={"magv_de_cry_aa","magv_de_cry_ab","magv_de_cry_ac","magv_de_cry_ad","magv_de_cry_ae",
            "magv_de_cry_af","magmb_shared_cry_a","magx_shared_cry_aa","magx_shared_cry_ab","magx_shared_cry_ac",
            "magx_shared_cry_ad","magx_shared_cry_ae","magx_shared_cry_af","magx_shared_cry_ag","magx_shared_cry_ah",
            "magx_shared_cry_ai"},
        de_moan={"magv_de_moan_aa","magv_de_moan_ab","magv_de_moan_ac","magv_de_moan_ad","magv_de_moan_ae",
            "magv_de_moan_af","magv_de_moan_ag","magmb_shared_moan_a","magx_shared_cry_aa","magx_shared_cry_ab",
            "magx_shared_cry_ac","magx_shared_cry_ad","magx_shared_cry_ae","magx_shared_cry_af","magx_shared_cry_ag",
            "magx_shared_cry_ah","magx_shared_cry_ai"},
        de_choke={"magv_de_choke_aa","magv_de_choke_ab","magv_de_choke_ac","magv_de_choke_ad","magv_de_choke_ae",
            "magv_de_choke_af","magv_de_choke_ag","magv_de_choke_ah","magv_de_choke_ai","magv_de_choke_aj",
            "magv_de_choke_ak","magv_de_choke_al","magv_de_choke_am","magv_de_choke_an","magv_de_choke_ao",
            "magmb_shared_choke_a","magx_shared_choke_aa","magx_shared_choke_ab","magx_shared_choke_ac","magx_shared_choke_ad",
            "magx_shared_choke_ae","magx_shared_choke_af"},
        de_wheeze={"magv_de_wheeze_aa","magv_de_wheeze_ab","magv_de_wheeze_ac","magv_de_wheeze_ad","magv_de_wheeze_ae",
            "magv_de_wheeze_af","magv_de_wheeze_ag","magv_de_wheeze_ah","magv_de_wheeze_ai","magv_de_wheeze_aj",
            "magmb_shared_wheeze_a","magx_shared_wheeze_aa","magx_shared_wheeze_ab","magx_shared_wheeze_ac","magx_shared_wheeze_ad",
            "magx_shared_wheeze_ae","magx_shared_wheeze_af","magx_shared_wheeze_ag"},
        de_rattle={"magv_de_rattle_aa","magv_de_rattle_ab","magv_de_rattle_ac","magv_de_rattle_ad","magv_de_rattle_ae",
            "magv_de_rattle_af","magv_de_rattle_ag","magv_de_rattle_ah","magv_de_rattle_ai","magx_shared_rattle_aa",
            "magx_shared_rattle_ab","magx_shared_rattle_ac","magx_shared_rattle_ad","magx_shared_rattle_ae","magx_shared_rattle_af",
            "magx_shared_rattle_ag","magx_shared_rattle_ah","magx_shared_rattle_ai"},
        de_help={"magx_de_down_aa","magx_de_down_ab","magx_de_down_ac","magv_de_down_aa"},
        de_down={"magv_de_down_aa","magv_de_down_ab","magx_de_down_aa","magx_de_down_ab","magx_de_down_ac"},
        de_last={"mag_moh_a","mag_moh_b","mag_moh_c","mag_moh_d","magx_de_last_aa",
            "magx_de_last_ab","magx_de_last_ac","magv_de_down_ab"},
        de_burn={"magmb_shared_burn_a","magx_shared_burn_aa","magx_shared_burn_ab","magx_shared_burn_ac","magx_shared_burn_ad",
            "magx_shared_burn_ae","magv_de_limb_aa","magv_de_limb_ac","magv_de_limb_ae"},
        de_limb={"magv_de_limb_aa","magv_de_limb_ab","magv_de_limb_ac","magv_de_limb_ad","magv_de_limb_ae",
            "magv_de_limb_af","magv_de_limb_ag","magv_de_limb_ah","magmb_shared_limb_a","magmb_shared_limb_b",
            "magx_shared_limb_aa","magx_shared_limb_ab","magx_shared_limb_ac","magx_shared_limb_ad","magx_shared_limb_ae",
            "magx_shared_limb_af","magx_shared_limb_ag"},
        de_leg={"magx_shared_limb_aa","magx_shared_limb_ab","magx_shared_limb_ac","magx_shared_limb_ad","magx_shared_limb_ae",
            "magx_shared_limb_af","magx_shared_limb_ag","magv_de_limb_aa","magv_de_limb_ab","magv_de_limb_ac",
            "magv_de_limb_ad","magv_de_limb_ae","magv_de_limb_af","magv_de_limb_ag","magv_de_limb_ah"},
        us_cry={"magv_us_cry_aa","magv_us_cry_ab","magv_us_cry_ac","magv_us_cry_ad","magmb_shared_cry_a",
            "magx_shared_cry_aa","magx_shared_cry_ab","magx_shared_cry_ac","magx_shared_cry_ad","magx_shared_cry_ae",
            "magx_shared_cry_af","magx_shared_cry_ag","magx_shared_cry_ah","magx_shared_cry_ai"},
        us_moan={"magv_us_moan_aa","magv_us_moan_ab","magv_us_moan_ac","magv_us_moan_ad","magv_us_moan_ae",
            "magv_us_moan_af","magv_us_moan_ag","magv_us_moan_ah","magv_us_moan_ai","magv_us_moan_aj",
            "magv_us_moan_ak","magmb_shared_moan_a","magx_shared_cry_aa","magx_shared_cry_ab","magx_shared_cry_ac",
            "magx_shared_cry_ad","magx_shared_cry_ae","magx_shared_cry_af","magx_shared_cry_ag","magx_shared_cry_ah",
            "magx_shared_cry_ai"},
        us_choke={"magv_us_choke_aa","magv_us_choke_ab","magv_us_choke_ac","magv_us_choke_ad","magv_us_choke_ae",
            "magv_us_choke_af","magv_us_choke_ag","magv_us_choke_ah","magv_us_choke_ai","magmb_shared_choke_a",
            "magx_shared_choke_aa","magx_shared_choke_ab","magx_shared_choke_ac","magx_shared_choke_ad","magx_shared_choke_ae",
            "magx_shared_choke_af"},
        us_wheeze={"magv_us_wheeze_aa","magv_us_wheeze_ab","magv_us_wheeze_ac","magv_us_wheeze_ad","magv_us_wheeze_ae",
            "magv_us_wheeze_af","magv_us_wheeze_ag","magv_us_wheeze_ah","magv_us_wheeze_ai","magv_us_wheeze_aj",
            "magv_us_wheeze_ak","magv_us_wheeze_al","magv_us_wheeze_am","magv_us_wheeze_an","magmb_shared_wheeze_a",
            "magx_shared_wheeze_aa","magx_shared_wheeze_ab","magx_shared_wheeze_ac","magx_shared_wheeze_ad","magx_shared_wheeze_ae",
            "magx_shared_wheeze_af","magx_shared_wheeze_ag"},
        us_rattle={"magv_us_rattle_aa","magv_us_rattle_ab","magv_us_rattle_ac","magv_us_rattle_ad","magx_shared_rattle_aa",
            "magx_shared_rattle_ab","magx_shared_rattle_ac","magx_shared_rattle_ad","magx_shared_rattle_ae","magx_shared_rattle_af",
            "magx_shared_rattle_ag","magx_shared_rattle_ah","magx_shared_rattle_ai"},
        us_help={"magv_us_help_aa","magv_us_help_ab","magv_us_help_ac","magv_us_help_ad","magv_us_help_ae",
            "magv_us_help_af","magv_us_help_ag","magv_us_help_ah","magv_us_help_ai","magmb_us_help_a",
            "magmb_us_help_b","magmb_us_help_c","magmb_us_help_d","magmb_us_help_e","magmb_us_help_f",
            "magmb_us_help_g","magx_us_help_aa","magx_us_help_ab","magx_us_help_ac","magx_us_help_ad",
            "magx_us_help_ae","magx_us_help_af","magx_us_help_ag","magx_us_help_ah"},
        us_down={"magv_us_down_aa","magv_us_down_ab","magv_us_down_ac","magv_us_down_ad","magv_us_down_ae",
            "magv_us_down_af","magmb_us_down_a","magmb_us_down_b","magmb_us_down_c","magx_us_down_aa",
            "magx_us_down_ab","magx_us_down_ac","magx_us_down_ad","magx_us_down_ae","magx_us_down_af",
            "magx_us_down_ag"},
        us_last={"magv_us_last_aa","magv_us_last_ab","magv_us_last_ac","magv_us_last_ad","magv_us_last_ae",
            "magv_us_last_af","magv_us_last_ag","magv_us_last_ah","magv_us_last_ai","magx_us_last_aa",
            "magx_us_last_ab","magx_us_last_ac","magx_us_last_ad","magx_us_last_ae","magx_us_last_af"},
        us_burn={"magv_us_burn_aa","magv_us_burn_ab","magv_us_burn_ac","magv_us_burn_ad","magv_us_burn_ae",
            "magmb_shared_burn_a","magx_us_burn_aa","magx_us_burn_ab","magx_shared_burn_aa","magx_shared_burn_ab",
            "magx_shared_burn_ac","magx_shared_burn_ad","magx_shared_burn_ae"},
        us_limb={"magv_us_limb_aa","magv_us_limb_ab","magv_us_limb_ac","magv_us_limb_ad","magv_us_limb_ae",
            "magv_us_limb_af","magv_us_limb_ag","magv_us_limb_ah","magv_us_limb_ai","magv_us_limb_aj",
            "magv_us_limb_ak","magv_us_limb_al","magv_us_limb_am","magmb_shared_limb_a","magmb_shared_limb_b",
            "magmb_us_limb_a","magx_us_limb_aa","magx_shared_limb_aa","magx_shared_limb_ab","magx_shared_limb_ac",
            "magx_shared_limb_ad","magx_shared_limb_ae","magx_shared_limb_af","magx_shared_limb_ag"},
        us_leg={"magmb_us_leg_a","magx_us_leg_aa","magx_us_leg_ab","magx_us_leg_ac","magx_us_leg_ad",
            "magx_us_limb_aa","magx_shared_limb_aa","magx_shared_limb_ab","magx_shared_limb_ac","magx_shared_limb_ad",
            "magx_shared_limb_ae","magx_shared_limb_af","magx_shared_limb_ag","magv_us_limb_aa","magv_us_limb_ab",
            "magv_us_limb_ac","magv_us_limb_ad","magv_us_limb_ae","magv_us_limb_af","magv_us_limb_ag",
            "magv_us_limb_ah","magv_us_limb_ai","magv_us_limb_aj","magv_us_limb_ak","magv_us_limb_al",
            "magv_us_limb_am"},
    }
    for key,lines in pairs(additions) do
        local old=entries[key] or entries[key:sub(4)]
        if old then for _,name in ipairs(old) do lines[#lines+1]=name end end
        entries[key]=lines
    end
    local firstBurn=true
    local function bundled(q,kind)
        if kind=="burn" and firstBurn and not q.french and playback(magx_shared_burn_ac)~=nil then
            firstBurn=false
            last[(q.axis and "de_" or "us_")..kind]=magx_shared_burn_ac
            return magx_shared_burn_ac
        end
        local key=(q.axis and "de_" or "us_")..kind
        if not entries[key] then key=kind end
        if not entries[key] or q.french then return end
        local pool=built[key]
        if not pool then
            pool={}
            for _,name in ipairs(entries[key]) do
                local v=rawget(_G,name) or rawget(_G,name.."Sound")
                if playback(v)~=nil then pool[#pool+1]=v end
            end
            if #pool>0 then built[key]=pool end
        end
        if #pool>0 then
            -- Rotate through the whole bank even when repeated wounds
            -- share the same coordinates and casualty seed.
            local bag=cycles[key]
            if not bag or #bag==0 then
                bag={}
                for i=1,#pool do bag[i]=i end
                local seed=q.seed
                for i=#bag,2,-1 do
                    seed=(seed*48271+1)%2147483647
                    local j=seed%i+1
                    bag[i],bag[j]=bag[j],bag[i]
                end
                if #bag>1 and last[key]==pool[bag[#bag]] then bag[1],bag[#bag]=bag[#bag],bag[1] end
                cycles[key]=bag
            end
            local v=pool[table.remove(bag)]
            if playback(v)==nil then
                -- This bank was released during a transition. Resolve it
                -- from the freshly loaded globals on the next request.
                built[key],cycles[key]=nil,nil
                return
            end
            last[key]=v
            return v
        end
    end
    local function source(q)
        local side=not q.french and (q.axis and "de" or "us")
        local kind=q.kind
        if side then
            local bank=localBank(kind,side)
            if #bank>0 then return pick(side..kind,#bank,q.seed,bank) end
        end
        local clips=localBank(kind)
        if #clips>0 then return pick(kind,#clips,q.seed,clips) end
        local mode=tonumber(options().casualty_set) or 1
        if mode>0 and q.bank then
            local bank=q.axis and (q.bank=="abdomen" or q.bank=="face") and "impact" or q.bank
            local src=bundled(q,bank)
            if src then return src end
        end
        if mode>0 and (mode==2 or kind=="rattle" or kind=="burn" or kind=="leg" or kind=="limb" or q.seed%4~=0) then
            local src=bundled(q,kind)
            if src then return src end
        end
        -- No stock bank is specifically a death rattle. Leave that last
        -- beat silent unless the player installed a matching recording.
        if q.kind=="rattle" then return end
        if q.kind=="choke" or q.kind=="wheeze" then
            local v=pick("cough",7,q.seed)
            if v then return v end
        end
        if q.downed then
            if q.french then return pick("frenchBleeding",21,q.seed) end
            if q.axis then return pick("germBleed",26,q.seed) end
            return pick("bleeding",24,q.seed)
        end
        if q.french then return pick("frenchHurt",11,q.seed) end
        if q.axis then return pick("axisHurt",30,q.seed) end
        return pick("alliedHurt",35,q.seed)
    end
    local function gain(q)
        local p=q.pos
        if not valid(p.x,p.y) then return 0 end
        local dx=p.x-(tonumber(player.screenx) or 0)-640
        local dy=p.y-(tonumber(player.screeny) or 0)-360
        if math.abs(dx)>700 or math.abs(dy)>420 then return 0 end
        local distance=max(0,1-(dx*dx+dy*dy)/660000)
        local mix=1
        if type(stepScale)=="function" then
            local ok,value=pcall(stepScale,p)
            if ok then mix=min(1,max(0,tonumber(value) or 1)) end
        end
        return level()*distance*mix
    end
    local function live(q)
        if q.standing then
            local s=q.actor
            return s.id==q.id and s.dead~=1 and s.dead~=true and (s.health or 0)>10
                and (tonumber(s.onFire) or 0)<=0 and s.inVehicle~=1 and s.inVehicle~=true
                and s.gsCaptured~=1 and s.gsCaptured~=true and clock<q.untilTime
        end
        if q.kind=="burn" then return clock<q.untilTime and (active[q.actor]==q.pos or remains[q.actor] and remains[q.actor].seed==q.seed) end
        if q.kind=="limb" or q.kind=="leg" then
            return clock<q.untilTime and (marks[q.actor]==q.pos or broken[q.actor]==q.pos) and (q.pos.hits or 0)==q.hits
        end
        if q.downed then return q.pos.id==q.id and isBleeding(q.pos) end
        local d=q.pos
        return not d.interrupted and not d.sever and not d.hits and not d.burn and clock<q.untilTime
            and (marks[q.actor]==d or broken[q.actor]==d)
    end
    local function start(q)
        local volume=gain(q)
        if volume<.003 then return end
        local busy=GSOperations and GSOperations.speaking and GSOperations.speaking()
        if busy and (not q.fresh or not GSOperations.yieldToCasualty) then return end
        local original=source(q)
        if not original then return end
        local ok,src=pcall(original.clone,original)
        if not ok or not src then return end
        local base=min(1,max(0,tonumber(src:getVolume()) or 1))
        if base==0 then return end
        if busy then
            GSOperations.yieldToCasualty(q.actor)
            if GSOperations.speaking() then return end
        end
        src:setLooping(false)
        if q.actor and q.actor.gsCommand and q.actor.voicePitch then src:setPitch(q.actor.voicePitch) end
        src:setVolume(volume*base)
        if src:play()==false then return end
        activeVoice={src=src,base=base,entry=q,began=clock}
        nextSound=clock+max(2,tonumber(options().casualty_interval) or 4)
    end
    local function offer(s,pos,kind,seed,wait,life,downed,bank,standing)
        if s.gasLook=="ost" or s.gasLook=="w30" or s.gasLook=="rona" or s.noVoice==1 or s.silent==1 or s.voiceVolume==0 or #queue>=32 or s.gsCaptured==true or s.gsCaptured==1 then return end
        local swapped=germanSide and germanSide.active and germanSide.active()
        local de=(s.faction=="axis")~=(not not swapped)
        if s.gsYank or s.gsEngineer then de=false elseif s.gsRogue then de=true end
        queue[#queue+1]={pos=pos,actor=s,id=s.id,kind=kind,seed=seed,bank=bank,standing=standing,
            fresh=bank~=nil or kind=="burn" or kind=="leg" or kind=="limb",
            hits=pos.hits or 0,axis=de,french=s.gasLook=="free" or not swapped and (s.tag=="french" or s.tag=="frenchy"),
            due=clock+wait,untilTime=clock+life,downed=downed}
    end
    -- The hook sees proposed damage. Wait for the game to finish applying
    -- it before deciding whether this is a hit, a bleed-out or a death.
    function voices.note(s,amount,info)
        if not info or (info.kind~="shot" and info.kind~="vehicle_gun") or amount<=0
          or type(s)~="table" or (s.health or 0)<=0 or s.dead==1 or s.dead==true
          or not player or player.gameState~=0 or not valid(s.x,s.y) or level()==0
          or (tonumber(options().casualty_set) or 1)==0 then return end
        if not shots[s] or shots[s].id~=s.id then
            shots[s]={id=s.id,hp=s.health,cap=s.maxHealth,old=s.mudWounds,
                part=norm(info.bodyPart or info.hitZone or info.body_part or info.location)}
        end
    end
    local function resolveShots()
        for s,h in pairs(shots) do
            shots[s]=nil
            local hp=tonumber(s.health) or 0
            local standing=hp>10
            if h.id==s.id and h.cap==s.maxHealth and hp<h.hp and hp>0 and s.dead~=1 and s.dead~=true
              and not (standing and GSOperations and GSOperations.fieldHitVoices)
              and (standing or isBleeding(s)) and valid(s.x,s.y) and not marks[s] and not broken[s]
              and s.inVehicle~=1 and s.inVehicle~=true and (tonumber(s.onFire) or 0)<=0
              and s.hidden~=1 and s.hidden~=true and s.visible~=false and s.visible~=0
              and (s.faction~="axis" or s.flagged~=0) and s.silent~=1 and s.noVoice~=1 and s.voiceVolume~=0
              and (tonumber(options().casualty_set) or 1)>0 then
                local seed=roll(s.x,s.y,s.id)+floor(hp*11)
                local bank=standing and h.hp-hp<18 and "flinch" or "impact"
                local part=h.part
                if not standing then
                    if part=="" and h.old~=s.mudWounds and type(s.mudWounds)=="string" then
                        local wound=s.mudWounds:sub(-5,-5)
                        if wound=="4" then part="abdomen"
                        elseif wound=="5" or wound=="6" then part="leg"
                        elseif wound=="3" then part="chest" end
                    end
                    if part=="face" or part=="eye" or part=="eyes" then bank="face"
                    elseif part=="stomach" or part=="belly" or part=="abdomen" then bank="abdomen"
                    elseif part=="throat" or part=="neck" then bank="choke"
                    elseif part=="leg" or part=="leftleg" or part=="rightleg" then bank="legwound" end
                    -- Front-load a single impact instead of calling for help
                    -- on the same beat. A medic can silence later calls.
                    if not down[s] or down[s].id~=s.id then
                        down[s]={seed=seed,id=s.id,due=clock+5.5+seed%6*.32,n=0}
                    end
                end
                offer(s,s,"cry",seed,0,4,not standing,bank,standing)
            end
        end
    end
    local actors=setmetatable({},{__mode="kv"})
    function fx.fireCall(s,d)
        if level()>0 then offer(s,d,"burn",d.seed,0,9.15) end
    end
    function fx.tearCry(d,n)
        local s=actors[d]
        local leg=n==10 or n==11 or n==18 or n==19
        if s and level()>0 then offer(s,d,leg and "leg" or "limb",d.seed,0,6.8) end
    end
    function voices.fall(s,d)
        shots[s]=nil
        actors[d]=s
        if level()==0 or d.burn or d.press or d.style==4 or d.style==20 or d.style and d.style<4 then return end
        local leg=d.style==10 or d.style==11 or d.sever==10 or d.sever==11 or d.sever==18 or d.sever==19 or d.motion=="legL" or d.motion=="legR"
        if leg or d.sever or d.style and d.style~=9 and d.style~=14 then
            local intact=leg and not d.sever and d.style~=10 and d.style~=11
            offer(s,d,leg and "leg" or "limb",d.seed,.03,6.8,false,intact and "legwound" or nil)
            return
        end
        if d.zone==5 and not d.style
            or (d.style and not d.shot) then return end
        local mode=tonumber(options().casualty_set) or 1
        local gunshot=d.shot and not d.fragKind and not d.melee and not d.mudBleed
        if not d.hold and not d.melee and not d.fragKind then
            -- A short terminal cry may accompany a fresh death. Never
            -- schedule speech on an old body or one disturbed by a shell.
            if mode>0 and (gunshot or d.seed%3~=0) then
                offer(s,d,"cry",d.seed,.03,2.7,false,gunshot and "impact" or nil)
            end
            return
        end
        local site=d.grip or d.motion
        local kind=site=="throat" and "choke" or site=="chest" and "wheeze" or "moan"
        if kind=="moan" and mode>0 then
            if d.seed%3==1 then kind="cry" elseif d.seed%3==2 and (d.hold or 0)>=7 then kind="last" end
        end
        local life=d.hold or 4
        if gunshot and mode>0 and site~="throat" and (d.zone==3 or d.zone==9 or d.seed%3~=0) then
            local abdomen=(d.zone==3 or d.zone==9) and not d.style
            local bank=abdomen and "abdomen" or "impact"
            offer(s,d,"cry",d.seed,.035,life,false,bank)
            if life>=12 then
                -- Leave time for a complete phrase before the final breath.
                local follow=life>=17 and d.seed%5==1 and "last" or kind
                offer(s,d,follow,d.seed+23,5.5+d.seed%3,life)
            end
        else
            offer(s,d,kind,d.seed,.22+(d.seed%7)*.09,life)
        end
        if life>=10 then offer(s,d,"rattle",d.seed+41,life-3.1,life+.15) end
    end
    function voices.update()
        if level()==0 or not player or (player.gameState~=nil and player.gameState~=0) then
            if activeVoice or #queue>0 or next(down) or next(shots) then voices.clear() end
            return
        end
        if pause==true or (tonumber(pause) or 0)~=0 or player.paused==true or player.pause==1 then
            if activeVoice and not activeVoice.paused and M.speaking() then
                activeVoice.paused=true
                activeVoice.src:pause()
            end
            return
        end
        local audible=M.speaking()
        if activeVoice then
            local v=activeVoice
            local loud=live(v.entry) and gain(v.entry)*v.base or 0
            -- Never leave a stuck or unusually long line running.
            local fade=min(1,(9.2-(clock-v.began))/.45)
            if loud<=.001 or fade<=0 or (not v.paused and not audible) then stop()
            else
                v.src:setVolume(loud*fade)
                if v.paused then v.paused=nil;v.src:play() end
            end
        end
        if next(shots) then resolveShots() end
        if clock>=nextCheck then
            nextCheck=clock+.34
            for s in pairs(down) do if not isBleeding(s) then down[s]=nil end end
            for _,s in ipairs(player.deployedTroops or {}) do
                if isBleeding(s) then
                    local row=down[s]
                    if not row or row.id~=s.id then
                        local seed=roll(s.x,s.y,s.id)
                        down[s]={seed=seed,id=s.id,due=clock+1.8+seed%12*.17,n=0}
                    elseif clock>=row.due then
                        local n=row.n
                        local kind=n%3==0 and "moan" or n%3==1 and "wheeze" or "choke"
                        if options().casualty_set~=0 and n%3==0 then
                            kind=(row.seed+floor(n/3))%2==0 and "help" or "down"
                        end
                        offer(s,s,kind,row.seed+n*17,0,4,true)
                        row.n=n+1;row.due=clock+10+(row.seed+n)%6
                    end
                end
            end
        end
        -- Drop stale cues during barrages instead of replaying a backlog.
        local best,score=nil,0
        for i=#queue,1,-1 do
            local q=queue[i]
            if not live(q) or clock>=q.due then
                table.remove(queue,i)
                if clock>=nextSound and not activeVoice and clock<=q.due+.75 and live(q) then
                    local v=gain(q)*(q.kind=="burn" and 3 or q.fresh and 2.1 or q.downed and 1.35 or 1.6)
                    if v>score then
                        best,score=q,v
                    end
                end
            end
        end
        if best then start(best) end
    end
end

local function add(x,y,rotation,size,fields,settled)
    settled=settled or fields.cSettled
    if fields.shot and not fields.sever and not settled then choosePose(fields) end
    if not fields.press then fallen.choose(fields,settled) end
    local d=QM.Decals.add(key,x,y,rotation,size,fields)
    if d then
        d.mudSnowStart=player.mudSnowClock or 0
        d.born=elapsed();sources[d]=sources[fields]
        if not d.press and not d.cKind then safe(cover.bind,d,x,y,settled) end
        safe(fx.fatal,d,d.sever or d.style)
    end
    return d
end

-- Both corpse insertion sites and the delayed combat event can fire for a kill.
-- Match by soldier object even if a second kill happened in the same tick.

local pending={}
local function align(d,b)
    graves.link(d,b)
    if valid(b.x,b.y) then
        if math.abs(b.x-d.x)>1 or math.abs(b.y-d.y)>1 then
            d.cKind,d.cFloor=nil,nil
            safe(cover.bind,d,b.x,b.y,d.cSettled)
            cover.invalidate(d)
        end
        d.x,d.y=b.x,b.y
    end
    d.rotation=tonumber(b.rotation) or d.rotation
    d.size=tonumber(b.size) or d.size
end
local function anchor(s,d)
    if valid(s.x,s.y) then s.x,s.y=d.x,d.y end
end
local function endFire(s)
    if remains[s] or broken[s] then return end
    local d=active[s] or light(s)
    if not d then return end
    -- The combat callback may run inside soldierAI, before its wrapper returns.
    anchor(s,d)
    -- A decal provider may reuse fields as its return table.
    local age=fireAge(d)
    local q=add(d.x,d.y,d.rotation,d.size,d)
    if not q then return end
    q.begin=nil
    q.fireAge=age
    if marks[s] then QM.Decals.remove(marks[s]);marks[s]=nil end
    remains[s]=q
    active[s],flamer[s]=nil,nil
    local b=bodies[s]
    if b then align(q,b);hidden[b]=q;b.mudGoreSeed=q.seed end
end
local function fireStep()
    for s,d in pairs(active) do
        if s.dead==1 or s.dead==true then
            endFire(s)
        elseif (tonumber(s.onFire) or 0)<=0 or not valid(s.x,s.y) then
            active[s]=nil; flamer[s]=nil
        else anchor(s,d) end
    end
end
local aiHook=false
local function watchFire()
    if not aiHook and type(soldierAI)=="function" then
        local ai=soldierAI
        function soldierAI(s,...)
            if type(s)~="table" or (tonumber(s.onFire) or 0)<=0 or s.dead==1 or s.dead==true then return ai(s,...) end
            local d=safe(light,s)
            if not d then return ai(s,...) end
            anchor(s,d)
            local result=pack(ai(s,...))
            if active[s]==d and d.runner and not d.interrupted and not cover.on(d) and clock-d.begin<fx.runTime and valid(s.x,s.y) then
                local x,y=s.x-d.x,s.y-d.y
                if x*x+y*y>0 and x*x+y*y<32^2 then
                    d.x,d.y,d.rotation=s.x,s.y,math.atan2(y,x)-pi*.5
                end
            end
            if active[s] then
                if s.dead==1 or s.dead==true then safe(endFire,s)
                elseif (tonumber(s.onFire) or 0)>0 then anchor(s,d)
                else active[s],flamer[s]=nil,nil end
            end
            return unpack(result,1,result.n)
        end
        aiHook=true
    end
    -- Use the public game hook when available. Other builds still
    -- show the regular fire sequence via soldierAI and onFire.
    local cm=CampaignMemorial
    if type(cm)=="table" and type(cm.ignite)=="function" and not M.memorial then
        local ignite=cm.ignite
        function cm.ignite(s,cause,...)
            if type(s)=="table" and not active[s] and not remains[s] and not broken[s]
              and s.dead~=1 and s.dead~=true and not stockMode() and options().burns~=false
              and tostring(cause):lower():find("flam",1,true) then
                if (tonumber(s.health) or 0)>10 then flamer[s]=clock+.5 end
                if (tonumber(s.onFire) or 0)>0 then safe(light,s) end
            end
            return ignite(s,cause,...)
        end
        M.memorial=cm
    end
end

local function killed(s,killer,weapon)
    if stockMode() then return end
    if type(s)~="table" or broken[s] or remains[s] or graves.covered(marks[s]) then return end
    if weapon=="fire" or active[s] or s.state=="deadBBQ" or (tonumber(s.onFire) or 0)>0 then
        safe(endFire,s)
        if marks[s] then QM.Decals.remove(marks[s]); marks[s]=nil end
        return
    end
    if not valid(s.x,s.y) then return end
    if options().wounds==false then
        local b=bodies[s]
        if b and not marks[s] and options().burial~=false then
            local track=add(s.x,s.y,s.rotation or 0,5.1,{trackOnly=true,seed=roll(s.x,s.y,s.id),mudFaction=s.faction},true)
            if track then align(track,b);marks[s]=track;hidden[b]=track end
        end
        return
    end
    local seed=roll(s.x,s.y,s.id)
    local q=marks[s]
    if q and q.shot then
        if bodies[s] then align(q,bodies[s]);hidden[bodies[s]]=q end
        return
    end
    if not killer and not weapon then
        local c=QM.Events.combat
        local last=c and c.last and c.last[s]
        if last then killer,weapon=last.killer,last.weapon end
    end
    local bleed=dressing.bleed(s,weapon)
    local hit=frag.fatal(s) or (not bleed and shotInfo(s,killer,weapon,seed))
    if hit then
        local data=cover.identity(s)
        local img=picture(data)
        if img and (not hit.style or split(img,hit.style)) then
            for k,v in pairs(hit) do data[k]=v end
            local replacement=add(s.x,s.y,tonumber(s.rotation) or 0,5.1,data,patients[s] and patients[s].shown)
            if replacement then
                if q then QM.Decals.remove(q) end
                marks[s]=replacement
                safe(voices.fall,s,replacement)
                local b=bodies[s]
                if b then align(replacement,b);hidden[b]=replacement;b.mudGoreSeed=seed end
                return
            end
        end
    end
    local angle=seed*.47
    if type(killer)=="table" and valid(killer.x,killer.y) then
        angle=math.atan2(s.y-killer.y,s.x-killer.x)
    end
    local d=marks[s]
    if not d then
        local data=cover.identity(s)
        data.mudBleed=bleed or nil
        data.zone,data.seed,data.angle=1+seed%#points,seed,angle
        data.spread=(tonumber(options().spread) or 100)/100
        d=add(s.x,s.y,tonumber(s.rotation) or 0,5.1,data,patients[s] and patients[s].shown)
        marks[s]=d
    elseif killer then d.angle=angle end
    local b=bodies[s]
    if d and options().melee_marks~=false and (weapon=="melee" or weapon=="hth" or weapon=="bayonet") then
        local cut=slashes[s]
        local gun=type(killer)=="table" and killer.weapon
        d.melee=cut and cut.mark or injury(seed,type(gun)=="table" and gun.tag or weapon)
    end
    if d and b then align(d,b);hidden[b]=d;b.mudGoreSeed=d.seed end
    if d and d.melee then safe(voices.fall,s,d) end
end
function M.body(s,b)
    if stockMode() then return end
    if type(s)=="table" and type(b)=="table" and not broken[s] then
        dressing.release(s)
        bodies[s]=b
        if marks[s] then hidden[b]=marks[s];b.mudGoreSeed=marks[s].seed end
        if remains[s] then hidden[b]=remains[s];b.mudGoreSeed=remains[s].seed end
        pending[#pending+1]=s -- read the completed location, angle and scale next tick
    end
end

local function trim(list,n,tag)
    if not n then return end
    for i=#list,n+1,-1 do
        local p=list[i]
        if type(p)=="table" then
            local name=(tostring(p.typez or "").." "..tostring(p.sprite or "").." "..tostring(p.name or "")):lower()
            local replace=name:find("gib",1,true) or name:find("gore",1,true) or name:find("flesh",1,true)
                or name:find("bodypart",1,true) or name:find("body_part",1,true) or name:find("meat",1,true)
                or name:find("blood",1,true) or (p.name and p.name==tag.."_dead")
            if options().trace then log((replace and "replaced " or "kept ")..name) end
            if replace then table.remove(list,i) end
        end
    end
end
local function before(s)
    if graves.covered(marks[s]) or graves.covered(remains[s]) or
       (fx.alreadyHit(marks[s] or remains[s]) and (s.dead==1 or s.dead==true)) then
        -- A later scripted explosion can target an already buried soldier.
        -- Suppress only debris appended by this one native gib call.
        local suppressed={covered=true,owner=player,tag=s.tag or "",lists={player.particles,player.topParticles,player.deco},counts={}}
        for i=1,3 do local t=suppressed.lists[i];if t then suppressed.counts[i]=#t end end
        return suppressed
    end
    if not valid(s.x,s.y) or type(player)~="table" or options().blasts==false then return end
    local fields=cover.identity(s.source or s)
    -- A second explosion uses the same clothing even after the player
    -- changes the wardrobe or the original actor has lost its draw tag.
    local old=marks[s] or remains[s]
    if old and (old.shot or old.burn) then
        fields.tag,fields.kit,fields.variant,fields.art=old.tag,old.kit,old.variant,old.art
        fields.mudWounds=old.mudWounds or fields.mudWounds
        sources[fields]=sources[old]
    end
    local img=picture(fields)
    if not img then return end
    fields.seed=roll(s.x,s.y,s.id)
    fields.style=1+fields.seed%3
    fields.spread=(tonumber(options().spread) or 100)/100
    -- Nested gib runs before soldier_killed. Use the active hit, never an
    -- older bullet that happened to wound the victim before an explosion.
    local c=QM.Events.combat
    local cause=c and c.cause
    if s.dead~=1 and options().wounds~=false then
        local direct=impacts[s]
        local info=frag.fatal(s) or (cause and shotInfo(s,cause.killer,cause.weapon,fields.seed))
        if not info and direct and direct.active and direct.caliber=="cannon" then
            info=shotInfo(s,direct.killer,direct.weapon,fields.seed)
        end
        if info then
            fields.style=nil
            for k,v in pairs(info) do fields[k]=v end
        end
    end
    if fields.style and (not cause or not cause.explosion and cause.kind~="explosion" and cause.kind~="shrapnel") then
        fx.runover(s,fields,old)
    end
    if fields.style and (not cause or cause.weapon=="explosion" or cause.kind=="blast" or cause.explosion) then
        fx.edgeKill(s,fields)
    end
    if fields.style and not split(img,fields.style) then return end
    if not fields.press and not fields.shot then fx.launch(fields,s.x,s.y,s) end
    if options().trace then log("source "..fields.tag.." kit="..tostring(fields.kit).." variant="..tostring(fields.variant).." class="..tostring(fields.shot or "blast")) end
    local px,py=s.x,s.y
    if old and old.motion then px,py=visibleCenter(old) end
    local ctx={x=px,y=py,angle=fields.rotation or tonumber(s.rotation) or fields.seed*.11,fields=fields,
        tag=s.tag or fields.tag,owner=player,lists={player.particles,player.topParticles,player.deco},counts={}}
    for i=1,3 do
        if type(ctx.lists[i])=="table" then ctx.counts[i]=#ctx.lists[i] end
    end
    return ctx
end
local function after(s,ctx)
    if ctx.owner~=player then return end
    if ctx.covered then
        for i=1,3 do trim(ctx.lists[i],ctx.counts[i],ctx.tag) end
        return
    end
    local d=add(ctx.x,ctx.y,ctx.angle,5.1,ctx.fields,patients[s] and patients[s].shown)
    if not d then return end
    dressing.release(s)
    broken[s]=d
    safe(voices.fall,s,d)
    active[s],flamer[s]=nil,nil
    if remains[s] then QM.Decals.remove(remains[s]); remains[s]=nil end
    if marks[s] then QM.Decals.remove(marks[s]); marks[s]=nil end
    for i=1,3 do trim(ctx.lists[i],ctx.counts[i],ctx.tag) end
    -- An already dead soldier can be gibbed again. Only remove the exact old body.
    local b=bodies[s]
    if b and player.deco then
        for j=#player.deco,1,-1 do
            if player.deco[j]==b then table.remove(player.deco,j); break end
        end
        bodies[s]=nil
    end
end
-- Direct Commander Action asks for art only. Do not call death, gib or
-- any reward logic, even for a direct hit. Never alter the roster here.
function M.evacuation(s,blast)
    if not s or not s.gsCommand or not valid(s.x,s.y) then return false end
    if broken[s] or marks[s] then return true end
    if blast and options().blasts~=false then
        local ctx=before(s)
        if ctx then after(s,ctx) end
        if broken[s] then return true end
    end
    if options().wounds==false then return false end
    local data=cover.identity(s)
    if not picture(data) then return false end
    data.zone,data.seed,data.angle=1,roll(s.x,s.y,s.id),s.rotation or 0
    data.spread,data.shot=1,"rifle"
    marks[s]=add(s.x,s.y,data.angle,5.1,data)
    return marks[s]~=nil
end
-- Capture the distance at impact. A rifleman can move or change weapons
-- between the hit and the game's later call to death().
-- QM reports the original aim point, not a simulated trajectory for a miss.
-- Accept only the nearest existing body along that line. A hit on a living
-- target stays entirely with the game.
local function fired(shooter,target,hit,x,y,vehicle)
    if shooter then graves.cancel(shooter) end
    if not player or not player.qmDeco or not shooter then return end
    if hit==nil or not valid(x,y) or not valid(shooter.x,shooter.y) then return end
    local gun=classify(shooter,vehicle and "vehicle_gun" or type(shooter.weapon)=="table" and shooter.weapon.tag or shooter.weapon)
    local onlyStop=hit or not gun or options().repeat_hits==false
    local dx,dy=x-shooter.x,y-shooter.y
    local len=dx*dx+dy*dy
    if len<1 then return end
    local best=fx.ray(shooter.x,shooter.y,dx,dy,len,onlyStop,target and (marks[target] or remains[target] or broken[target]))
    if best and not onlyStop then strike(best,gun,math.atan2(dy,dx)) end
end

local watched={}
local function watchMiss()
    if not watched.explosion and type(createExplosion)=="function" then
        local original=createExplosion
        function createExplosion(tag,x,y,...)
            safe(fx.shock,tag,x,y)
            return original(tag,x,y,...)
        end
        watched.explosion=true
    end
    if watched.soldierMissed2 or type(soldierMissed2)~="function" then return end
    local miss=soldierMissed2
    function soldierMissed2(i,j,...)
        local v=player and player.deployedVehicles and player.deployedVehicles[i]
        local s=player and player.deployedTroops and player.deployedTroops[j]
        if v and s then safe(fired,v,s,false,s.x,s.y,true) end
        return miss(i,j,...)
    end
    watched.soldierMissed2=true
end
local function watchHit(name,vehicle)
    if watched[name] then return end
    local orig=rawget(_G,name)
    if type(orig)~="function" then return end
    local function capture(a,b)
        local list=player and player.deployedTroops
        if not list then return end
        local s,who
        if vehicle then
            s=list[b];who=player.deployedVehicles and player.deployedVehicles[a]
        elseif type(convertedId)=="function" then
            s=list[convertedId(b)];who=list[convertedId(a)]
        end
        if not s or not who then return end
        local weapon=vehicle and "vehicle_gun" or type(who.weapon)=="table" and who.weapon.tag or nil
        local range,angle=geometry(s,who)
        local context={active=true,killer=who,weapon=weapon,range=range,angle=angle,caliber=classify(who,weapon)}
        if vehicle then safe(fired,who,s,true,s.x,s.y,true) end
        if s.dead==1 or s.dead==true then
            strike(marks[s] or remains[s] or broken[s],context.caliber,angle)
            return
        end
        safe(dressing.sync,s)
        local prev=impacts[s]
        impacts[s]=context
        return s,prev,s.health,s.dead,context
    end
    _G[name]=function(a,b,...)
        local ok,s,prev,h,dead,context=pcall(capture,a,b)
        if not ok or not s then return orig(a,b,...) end
        local result=pack(pcall(orig,a,b,...))
        context.active=nil
        safe(dressing.sync,s)
        if impacts[s]==context and s.health==h and s.dead==dead then impacts[s]=prev end
        if not result[1] then error(result[2],0) end
        return unpack(result,2,result.n)
    end
    watched[name]=true
end
local function watchRecruit()
    if watched.recruit or type(createAlliedSoldier)~="function" then return end
    -- Campaign reuses the table of a dead man for his replacement.
    local orig=createAlliedSoldier
    function createAlliedSoldier(s,...)
        if type(s)=="table" then
            dressing.clear(s)
            patients[s],slashes[s],cover.last[s]=nil,nil,nil
            marks[s],broken[s],bodies[s],remains[s],impacts[s]=nil,nil,nil,nil,nil
            active[s],flamer[s]=nil,nil
        end
        return orig(s,...)
    end
    watched.recruit=true
end

local inside=false
local function hook(name,fake)
    local orig=rawget(_G,name)
    if type(orig)~="function" then return false end
    local function make(game)
        return function(first,...)
            if inside or stockMode() then return game(first,...) end
            local s=first
            if fake then
                local y,faction,source=...
                -- Some effects carry a soldier, others only a position.
                -- Never claim or remove a live unit for a cosmetic fakeGib.
                if type(source)~="table" then
                    source=nil
                    for _,u in ipairs(player and player.deployedTroops or {}) do
                        if u.faction==faction and u.x==first and u.y==y then
                            if source then source=nil;break end
                            source=u
                        end
                    end
                end
                s={x=first,y=y,faction=faction,source=source,id=source and source.id,
                   tag=source and source.tag,rotation=source and source.rotation}
                -- A killed gunner can be emitted as coordinates only. Sample
                -- the active gun hit before the engine clears the seat.
                local f=rawget(_G,"RealUniform")
                if f and f.gunFragment then
                    local kit=safe(f.gunFragment,first,y,faction)
                    if kit and (not source or source.gunner~=nil or source.qmCrew or source.inVehicle==1 or source.ruGunKit) then
                        s.ruGunKit,s.fieldKit,s.source=kit,kit,nil
                    end
                end
            end
            if type(s)~="table" then return game(first,...) end
            local ctx
            if not broken[s] then ctx=safe(before,s) end
            inside=true
            local r=pack(pcall(game,first,...))
            inside=false
            if not r[1] then error(r[2],0) end
            if ctx then safe(after,s,ctx) end
            return unpack(r,2,r.n)
        end
    end
    _G[name]=make(orig)
    return true
end

-- Display-only samples. The preview bypasses the combat callbacks, never
-- writing to any player list, and uses the same renderer as the battlefield.
local preview
-- Reference terrain exists only in the two preview cards. In a battle the
-- game draws its own obstacles. All figures and pools use the live renderer.
do
    local demos={}
    local function color(n,a)
        g.setColor(floor(n/65536)/255,floor(n/256)%256/255,n%256/255,a or 1)
    end
    local function box(n,x,y,w,h,r)
        color(n);g.rectangle("fill",x,y,w,h,r or 0)
    end
    local function edge(n,w,...)
        color(n);g.setLineWidth(w);g.line(...)
    end
    local function earth(y)
        g.push();g.translate(0,y)
        box(0x302b21,-74,-11,148,14)
        for x=-74,74,3 do
            local h=6+3*sin(x*213)
            color(0x433b2a);g.ellipse("fill",x,-9,6,h)
            color(0x716143);g.ellipse("fill",x,-11,5,h-.8)
            color(0x8f7c50);g.ellipse("fill",x-1,-12,3,h*.43)
            box(0x554632,x,-10,2,2)
        end
        box(0x251e17,-74,-8,148,9)
        for i=-5,4 do
            box(0x715539,i*15+.6,-7.4,14.2,5.7,.6)
            edge(0xa18054,.7,i*15+1,-7,i*15+13,-7)
            edge(0x46311f,.5,i*15+7,-4,i*15+13,-4.5)
            if i%2==0 then
                box(0x261e13,i*15-1.7,-9,3.6,10,.6)
                box(0x94704a,i*15-1.1,-8.5,2,7.7,.5)
            end
        end
        g.pop()
    end
    local function bag(x,y,angle,tone)
        g.push();g.translate(x,y);g.rotate(angle)
        box(0x312e1d,-9,-4,18,9,2.4)
        box(0x635b38,-8.5,-4,17,7.9,2.1)
        box(tone,-8,-3.5,15.8,6,1.8)
        edge(0xc7b47d,.6,-6,-2.8,2,-2.7,6,-2.2)
        edge(0x695c3c,.5,-7,1,-4,-.8);edge(0x695c3c,.5,7,1,4.8,.18)
        edge(0x483f2a,.43,6.7,-1.6,6.9,1)
        g.pop()
    end
    function cover.scene(k)
        if k=="trench" then
            box(0x352d20,-74,-17,148,41)
            box(0x4e4030,-74,-14,148,35)
            for i=-10,10 do
                box(i%2==0 and 0x564635 or 0x5b4936,i*7,-14,6.6,35)
                edge(0x6b563e,.45,i*7+.9,-13,i*7+1.1,19)
            end
            earth(-17);g.push();g.scale(1,-1);earth(-23);g.pop()
        elseif k=="wall" then
            color(0x1b1b0e,.5);g.rectangle("fill",-69,-30,136,15,5)
            for i=-3,3 do
                bag(i*18,-28.5,.08*sin(3*i),i%2==0 and 0x998759 or 0xab9763)
                bag(i*18+6,-20.4,.08*cos(5*i),i%2==0 and 0xa18f5d or 0x938152)
            end
        else
            for _,x in ipairs({-49,42}) do
                bag(x,0,1.54,0x564833)
                box(0x241f17,x-1.6,-9,3.2,16,1)
            end
            for y=-10,1,5 do
                edge(0x22211d,.8,-66,y,-23,y-1,40,y+1,66,y)
                edge(0x88867a,.32,-66,y-.4,-23,y-1.4,40,y+.6,66,y-.4)
                for j=-60,65,10 do
                    edge(0x24221d,.53,j-2,y-2,j+2,y+2)
                    edge(0x28271e,.53,j+2,y-2.6,j-1,y+1)
                end
            end
            for x=-60,60,8 do
                color(0x1e1e19);g.setLineWidth(.57);g.ellipse("line",x,-5,5.1,9.5)
                color(0x979279);g.setLineWidth(.28);g.ellipse("line",x-.35,-5.4,5.1,9.5)
            end
        end
    end
    function cover.preview(d,k,t)
        local live=k=="trench" and not d.style
        local id=k..(d.style or 0)
        local last=demos[id]
        if not last or picture(last)~=picture(d) then
            d.cX,d.cY,d.cFace,d.cKind,d.cDemo=0,0,0,k,true
            d.cPose=k=="trench" and 1 or k=="wall" and 2 or 4
            if k=="trench" then d.cWidth,d.cFloor=40,"-74,-17,74,23" end
            d.zone,d.hold,d.period,d.motion=1,10,4.15,d.style and "legL" or "chest"
            d.shot,d.angle,d.rotation,d.size="heavy",.4,0,5.1
            demos[id]=d
        else d=last end
        g.push("all");g.scale(1.21)
        local x,y=g.transformPoint(-74,-60)
        local r,b=g.transformPoint(74,60)
        g.intersectScissor(x,y,r-x,b-y)
        cover.scene(k)
        local age=live and t or t*2.8
        local ok=saved(cover.draw,d,age,0,live,2)
        g.pop()
        return ok
    end
end

do
    local models={{mudWounds="131504211052130"},{mudWounds="131524211252132"}}
    function dressing.demo(d,which,fallen)
        local subject=models[which]
        local function show(name,x,scale)
            local img=name=="dead" and basePicture(d)
                or d.kit and RealUniform and RealUniform.image and safe(RealUniform.image,d.kit,name)
                or rawget(_G,d.tag.."_"..name)
            if not img and name=="idle" then img=rawget(_G,d.tag.."_aim") end
            if not img then return false end
            local frame=dressing.frame(img,subject,name,true)
            g.setColor(.04,.03,.02,.42)
            g.draw(frame,x+1,2,0,scale,scale,frame:getWidth()/2,frame:getHeight()/2)
            g.setColor(1,1,1,1)
            g.draw(frame,x,0,0,scale,scale,frame:getWidth()/2,frame:getHeight()/2)
            return true
        end
        if fallen then return show("dead",0,1.06) end
        return show("idle",-39,1.24) and show("proneAim",42,1.01)
    end
end

local samples={
    {{"Wounded    /    Prone crawl","motion16",nil,1,"chest"},{"Turning    /    Throat","motion16",nil,18,"throat"}},
    {{"Turning    /    Arm","motion16",12,41,"armL"},{"Turning    /    Leg","motion16",11,13,"legR"}},
    {{"Direct hit    /    Artillery","force16",20,1},{"Direct hit    /    Panzerfaust","force16",1,18}},
    {{"Overhead and prone    /    Three wounds","woundDemo",nil,1,1},{"Fallen    /    Same wounds","woundDemo",nil,1,1}},
    {{"After healing    /    Bandages","woundDemo",nil,1,2},{"Fallen    /    Same bandages","woundDemo",nil,1,2}},
    {{"Trench    /    Wounded","cover",nil,1,"trench"},{"Sandbags    /    Slumping","cover",nil,51,"wall"}},
    {{"Barbed wire    /    Caught","cover",nil,9,"wire"},{"Trench    /    Leg loss","cover",10,50,"trench"}},
    {{"Blast stun   /   Vomiting","sick",nil,1},{"Downed   /   Vomiting","sick",nil,18}},
    {{"Grenade   /   Four perforations","fragments",nil,28,4},{"Artillery   /   Leg loss","fragments",11,18,3}},
    {{"Smears   /   Rifle, winter coat","smear",9,28,2},{"Smears   /   Pistol, face down","smear",nil,18,5}},
    {{"Face down   /   Bent forearm","rest",nil,1,4},{"Face down   /   Knee out","rest",nil,18,5}},
    {{"On back   /   Arm extended","rest",nil,13,1},{"On back   /   Hand at belt","rest",nil,18,2}},
    {{"On back   /   Hand by head","rest",nil,1,3},{"Original   /   Fallen frame","rest",nil,18,0}},
    {{"Throat   /   28 s","9mm",nil,1,"throat"},{"Chest   /   16 s","3006",9,18,"chest"}},
    {{"Fire   /   Field kit","burn",nil,4},{"Fire   /   Winter kit","burn",nil,18}},
    {{"Melee   /   Cut","melee",nil,1},{"Melee   /   Stab","melee",nil,18}},
    {{"Blast   /   Torso","blast",2,41},{"Close rifle   /   Head","792",4,39}},
    {{"Downed    /    Cover face","patient",nil,1,1},{"Downed    /    Short pulls","patient",nil,13,3}},
    {{"Chest    /    Crawl and cough","3006",9,1,"chest",1},{"Leg    /    Hold thigh","9mm",nil,128,"legL",6}},
    {{"Leg loss    /    Pull back","cannon",11,136,"legR",7},{"Arm loss    /    Hold shoulder","cannon",12,18,"armL",1}},
    {{"Hand loss    /    Hold wrist","792",6,9,"handR",1},{"Chest    /    Winter kit","9mm",nil,131,"chest",2}},
    {{"9 mm    /    MP 40", "9mm",nil,47},{"Distant .30-06    /    Garand","3006",9,50}},
    {{"Pale skin","aging",nil,1,.01},{"Darkening","aging",nil,1,.07}},
    {{"Swelling","aging",nil,1,.15},{"Active decay","aging",nil,1,.30}},
    {{"Partial bone exposure","aging",nil,1,.68},{"Final stage    /    Uniform intact","aging",nil,1,1}},
    {{"Close 7.92    /    Head","792",4,39},{"Close .30-06    /    Hand","3006",5,42}},
    {{"Close 7.92    /    Torso","792",8,8},{"Blast    /    Winter smock","blast",1,41}},
    {{".50 BMG    /    Leg","cannon",11,45},{"ZB 60    /    Arm","cannon",12,16}},
}
local function sample(v,i)
    local d={x=0,y=0,size=5.1,rotation=i==1 and .49 or -.34,seed=31+i*7,
        angle=i==1 and .54 or 2.84,zone=1,tag=i==1 and "axis" or "allied",
        spread=(tonumber(options().spread) or 100)/100,style=v[3]}
    if v[2]=="woundDemo" then d.tag="axis" end
    if RealUniform and RealUniform.specs and RealUniform.specs[v[4]] then d.kit=v[4] end
    local img=picture(d)
    if not img then return false end
    if v[2]=="force16" then
        d.size=3.43;d.kick=1.65;d.spread=1
        saved(render,d,(preview%2.5)*.84,0)
        return true
    elseif v[2]=="motion16" then
        d.hold,d.extended,d.turnSide,d.sequence,d.look=32,true,true,true,true
        d.size,d.rotation,d.shot=7.9,.10,"792"
        if v[5]=="throat" then d.grip,d.zone="throat",4
        else d.motion=v[5] end
        if d.motion=="chest" then d.pronePull=true;g.translate(0,34) end
        saved(render,d,.9+(preview%5)*1.94,0)
        return true
    end
    if v[2]=="woundDemo" then return dressing.demo(d,v[5],i==2) end
    if v[2]=="cover" then return cover.preview(d,v[5],preview%5) end
    if v[2]=="sick" then
        local q={down=i==2,age=preview%2.5,side=-1,seed=d.seed}
        g.setColor(1,1,1,1)
        if q.down then
            d.motion,d.seed,d.period="chest",3,5
            g.scale(.92);g.rotate(-.15)
            return patientPose(d,img,preview%5,2,false,2,q)
        end
        local live=d.kit and RealUniform and RealUniform.image and safe(RealUniform.image,d.kit,"idle")
            or rawget(_G,"axis_idle") or rawget(_G,"axis_aim")
        if not live then return false end
        local w,h=live:getDimensions()
        g.scale(1.48);g.rotate(.25);g.translate(0,-8)
        g.draw(live,0,0,0,1,1,w/2,h/2)
        nausea.draw(q,w,h)
        return true
    end
    if v[2]=="fragments" then
        d.shot,d.fragKind,d.fragCount="shrapnel",i==1 and "light" or "artillery",v[5]
        d.rest,d.size,d.rotation=i==1 and 4 or nil,i==1 and 10.5 or 7.3,i==1 and -.58 or .26
        d.spread=.65;d.seed=i==1 and 57 or 41;d.angle=i==1 and .54 or .04
        saved(render,d,32,0)
        return true
    end
    if v[2]=="smear" then
        d.rest,d.shot,d.size,d.rotation=v[5],i==1 and "3006" or "9mm",9.6,i==1 and -.57 or .73
        saved(render,d,32,0)
        return true
    end
    if v[2]=="rest" then
        d.rest,d.shot,d.size,d.rotation=v[5],"9mm",9.6,i==1 and -.57 or .73
        saved(render,d,32,0)
        return true
    end
    if v[2]=="patient" then
        d.motion,d.seed,d.period="chest",i-1,5
        g.scale(.94);g.rotate(i==1 and .10 or -.10);g.setColor(1,1,1,1)
        return patientPose(d,img,preview%5,v[5],false,2)
    end
    if v[2]=="9mm" or v[3]==9 then d.size=8.9 end
    if v[6] then
        d.motion,d.look,d.hold,d.zone,d.sequence=v[5],true,25,v[6],true
        d.spit=d.motion=="chest" and options().chest_blood~=false
        d.shot,d.size,d.rotation=v[2],6.6,.12
        saved(render,d,(preview%5)*5.4)
        return true
    end
    if v[2]=="aging" then
        d.shot,d.rotation,d.seed,d.zone,d.angle,d.size="9mm",.11,61,1,.18,9.4
        saved(render,d,6,v[5])
        return true
    end
    if v[2]=="burn" then
        d.burn=true
        d.size=7.9
        saved(render,d,preview%5+(i==2 and 1.55 or 0))
        return true
    elseif v[2]=="melee" then
        d.size,d.melee=9.4,i==1 and "cut" or "stab"
        g.setColor(1,1,1,1)
        g.draw(img,0,0,d.rotation,.94,.94,img:getWidth()/2,img:getHeight()/2)
        saved(render,d,1)
        return true
    elseif v[2]~="blast" then d.shot=v[2] end
    local t=preview%5
    if v[5] then
        d.sequence,d.grip,d.look,d.hold,d.spit=true,v[5],true,i==1 and 28 or 16,i==2
        d.zone=i==1 and 4 or 1
        d.rotation=i==1 and .15 or -.15
        d.size=9.7
        t=(preview%5)*(d.hold+2)/5
    end
    saved(render,d,t)
    return true
end
local font,small
local function overlay()
    g.origin(); g.setScissor(); g.setShader(); g.setStencilTest()
    g.setBlendMode("alpha")
    local w,h=g.getDimensions()
    local scale=min(1,w/960,h/570)
    g.translate(w/2,h/2); g.scale(scale); g.translate(-450,-254)
    font=font or g.newFont(22); small=small or g.newFont(15)
    g.setColor(.055,.066,.056,.96); g.rectangle("fill",0,0,900,508,9)
    g.setColor(.92,.89,.78,1); g.setFont(font); g.print("MUD AND GORE",26,20)
    g.setFont(small); g.printf("CASUALTY PREVIEW     /     CTRL + F8 TO CLOSE",400,25,472,"right")
    local index=floor(preview/5)%#samples+1
    for i=1,2 do
        local x=26+(i-1)*432
        g.setColor(.295,.323,.225,1); g.rectangle("fill",x,70,416,351,3)
        for j=1,330 do
            g.setColor(.18,.19,.12,.16)
            g.ellipse("fill",x+9+j*173%398,79+j*j*31%332,1+j%7,1+j%3)
        end
        g.push(); g.translate(x+209,245);g.scale(tonumber(options().spread)==150 and 1.78 or 2.26)
        local v=samples[index][i]
        local ok=sample(v,i)
        g.pop()
        g.setColor(.92,.89,.78,1)
        local label=string.format("%02d    %s",(index-1)*2+i,v[1])
        g.print(ok and label or "Waiting for soldier sprites",x,437)
    end
    local note=index<=6 and "Reactions, shrapnel and poses   /   Changes every five seconds   /   Battle continues"
        or "Long poses sped up   /   Changes every five seconds   /   Battle continues"
    g.setColor(.72,.72,.65,1); g.print(note,26,474)
end
function M.toggle()
    if preview then preview=nil else preview=0 end
end
local function reset()
    graves.reset()
    fx.clearShock()
    fx.clearReactions()
    cover.reset()
    blood.reset()
    dressing.reset()
    fx.layerReset()
    frag.reset()
    nausea.reset()
    safe(voices.clear)
    patients,slashes=weak(),weak()
    cover.last=weak()
    pending={}
    marks,broken,bodies,remains=weak(),weak(),weak(),weak()
    sources,impacts,hidden=weak(),weak(),weak()
    active,flamer=weak(),weak()
    preview=nil
end
local registered,normalHook,fakeHook=false,false,false
local function setup()
    if not (QM and QM.Decals and QM.Events) then return end
    if not registered then
        if QM.Damage and QM.Damage.on then
            QM.Damage.on(function(s,amount,source)
                if not s or (tonumber(amount) or 0)<=0 then return end
                local kind=source and source.kind
                local weapon=source and source.weapon
                local flame=kind=="fire" or ((kind=="shot" or kind=="vehicle_gun")
                    and (weapon=="flamer" or weapon=="flamethrower" or weapon=="flammenwerfer"))
                local d=marks[s] or remains[s] or broken[s]
                if flame then
                    -- Observe health loss without cancelling, reducing, or replaying damage.
                    -- An impact can be lethal before onFire and deadBBQ
                    -- are assigned. Remember whether he was standing before the hit.
                    if not d and not active[s] and s.dead~=1 and s.dead~=true and options().burns~=false then
                        if (tonumber(s.health) or 0)>10 then flamer[s]=clock+.5 end
                        if (tonumber(s.onFire) or 0)>0 then safe(light,s) end
                    end
                    if active[s] or (d and d.burn) then return end
                elseif active[s] and (kind=="shot" or kind=="vehicle_gun" or kind=="blast" or kind=="mine" or kind=="melee") then
                    active[s].interrupted=true
                end
                fx.halt(d)
            end,"mud_and_gore")
            QM.Damage.on(voices.note,"mud_and_gore")
            QM.Damage.on(fx.keepKit,"mud_and_gore")
            QM.Damage.on(dressing.observe,"mud_and_gore")
            QM.Damage.on(meleeHit,"mud_and_gore")
            QM.Damage.on(frag.observe,"mud_and_gore")
            QM.Damage.on(nausea.observe,"mud_and_gore")
        end
        QM.Decals.register(key,{draw=draw,live=true})
        QM.Decals.register("mud_and_gore_vomit",{draw=nausea.decal,live=true})
        QM.Events.on("battle_start",dressing.startMission,"mud_and_gore")
        QM.Events.on("battle_won",dressing.complete,"mud_and_gore")
        QM.Events.on("battle_lost",dressing.complete,"mud_and_gore")
        QM.Events.on("explosion",nausea.blast,"mud_and_gore")
        safe(nausea.reset)
        if QM.Draw and QM.Draw.reach then QM.Draw.reach("mod_decals",145) end
        QM.Events.on("soldier_spawned",fx.forgetKit,"mud_and_gore")
        QM.Events.on("soldier_fired",fired,"mud_and_gore")
        QM.Events.on("soldier_killed",killed,"mud_and_gore")
        QM.Events.on("game_loaded",reset,"mud_and_gore")
        QM.Events.on("battle_end",reset,"mud_and_gore")
        QM.Events.on("world_moved",function(amount)
            nausea.shift(tonumber(amount) or 0)
            fx.shift(tonumber(amount) or 0)
            fx.clearShock()
            for _,d in pairs(active) do d.x=d.x-(tonumber(amount) or 0) end
        end,"mud_and_gore")
        registered=true
    end
    if not normalHook then normalHook=hook("gib",false) end
    safe(fx.install)
    if not fakeHook then fakeHook=hook("fakeGib",true) end
end
-- Co-op 1.18 calls this instead of love.update on a teammate's mirror.
-- The host owns HP, positions, decals, reaction starts and the decay clock.
-- On the client keep only presentation timers, atlas work and sprite state.
do
    mnbCoopExtensions=mnbCoopExtensions or {}
    local watch=mnbCoopExtensions.watchFrame or {}
    mnbCoopExtensions.watchFrame=watch
    local mirror,observed=nil,weak()
    watch[#watch+1]=function(dt)
        if not player then return end
        if stockMode() then return end
        if not registered then setup() end
        if mirror~=player then
            reset();mirror=player;observed=weak()
        end
        fx.begin()
        local battle=mnbCoop and mnbCoop.battle
        if battle and battle.hostIsPaused and battle.hostIsPaused() then return end
        clock=clock+max(0,tonumber(dt) or 0)
        for _,s in ipairs(player.deployedTroops or {}) do
            local old=observed[s]
            if old and old.id~=s.id then old,active[s],observed[s]=nil,nil,nil end
            local alive=s.dead~=1 and s.dead~=true and type(s.health)=="number"
            if alive and (tonumber(s.onFire) or 0)>0 and options().burns~=false and valid(s.x,s.y) then
                -- Mirror the animation without moving the soldier or
                -- replaying host damage, decals and ignition sounds.
                local d=active[s] or light(s,true)
                if d then d.x,d.y,d.rotation=s.x,s.y,tonumber(s.rotation) or 0 end
            else active[s]=nil end
            if alive then
                if old and old.hp>s.health and s.health>10 and type(s.mudWounds)=="string" and s.mudWounds~=old.code then
                    fx.react(s,tonumber(s.mudWounds:sub(-5,-5)) or 3,roll(s.x,s.y,s.id),old.hp-s.health)
                end
                old=old or {};old.hp,old.code,old.id=s.health,s.mudWounds,s.id;observed[s]=old
            end
        end
        clearPatients()
        if preview then preview=preview+dt end
    end
end

local function tick(dt)
    fx.begin();safe(fx.install)
    local delta=max(0,tonumber(dt) or 0)
    if pause~=true and (tonumber(pause) or 0)==0 and player and (player.gameState==nil or player.gameState==0) then
        clock=clock+delta
        fx.weather(delta)
        if player.qmDeco and #player.qmDeco>0 then player.mudGoreSeconds=elapsed()+delta end
    end
    if player and player.gameState==0 and pause~=true and (tonumber(pause) or 0)==0 and player.qmDeco then
        safe(graves.update)
    end
    frag.tick(marks,broken)
    for s,hit in pairs(slashes) do
        if s.id~=hit.id or clock-hit.time>2 or (tonumber(s.health) or 0)>=hit.hp then slashes[s]=nil end
    end
    if preview then preview=preview+delta end
    if not registered or not normalHook or not fakeHook then setup() end
    if not aiHook or not M.memorial then watchFire() end
    watchHit("soldierHit",false);watchHit("soldierHit2",true);watchMiss();watchRecruit()
    for i=#pending,1,-1 do
        local s=pending[i]; pending[i]=nil
        if bodies[s] and (marks[s] or remains[s]) then align(marks[s] or remains[s],bodies[s])
        elseif bodies[s] and not broken[s] then safe(killed,s) end
    end
end
function M.install()
    if M.installed then return end
    M.installed=true
    local update,drawGame=love.update,love.draw
    function love.update(dt,...)
        if stockMode() then if update then return update(dt,...) end;return end
        safe(tick,dt)
        if next(active) then safe(fireStep) end
        local out
        if update then out=pack(update(dt,...)) end
        if next(active) then safe(fireStep) end
        if next(patients) then safe(clearPatients) end
        safe(dressing.update)
        safe(fx.treads)
        safe(fx.update)
        safe(nausea.update)
        safe(voices.update)
        if out then return unpack(out,1,out.n) end
    end
    function love.draw(...)
        if drawGame then drawGame(...) end
        if preview then safe(saved,overlay) end
    end
    log("Loaded 0.20.1. Ctrl+F8 toggles the casualty preview.")
end
return M
