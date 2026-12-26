-- Mud and Gore | Damage, inventory and kill credit stay with the game.
local M, g = {}, love.graphics
local key = "mud_and_gore_mark"
local sin,cos,pi,min,max,floor = math.sin, math.cos, math.pi, math.min, math.max, math.floor
local unpack = unpack or table.unpack
local function pack(...) return {n=select("#",...), ...} end
local function options() return QM and QM.settings and QM.settings.mud_and_gore or {} end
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
    if not ok then error(val,0) end
    return val
end
local function roll(x,y,id)
    return math.abs(floor(x*37+y*109+(tonumber(id) or 0)*137))%65521
end
local function valid(x,y)
    return type(x)=="number" and type(y)=="number" and not (x==10000 and y==10000)
end

-- The image named by the decal can be swapped by German Side during draw.
-- Keep a source tag, then use originalPicture even while that swap is active.
local function identity(s)
    local tag=s.tag or (s.faction=="axis" and "axis" or "allied")
    local gs=rawget(_G,"germanSide")
    local reversed=gs and gs.active and gs.active()
    if reversed then
        local look=(s.gsRogue and gs.ROGUE_DRAW and gs.ROGUE_DRAW[s.gsRogue])
        if s.gsYank then tag="allied"
        elseif look then tag=look.from
        elseif s.faction=="allied" and tag=="allied" then
            local spec=gs.SPEC_DRAW and gs.SPEC_DRAW[s.spec]
            local group=gs.GROUP_DRAW and gs.GROUP_DRAW[s.gsGroup]
            local v=s.spec=="officer" and spec or group or spec
            tag=v and v.from or "axis"
        else tag=(gs.DRAW_AS and gs.DRAW_AS[tag]) or tag end
    end
    local axis=s.faction=="axis"
    if reversed then axis=not axis end
    return {tag=tag, fallback=axis and "axis" or "allied", variant=s.modularVariant,
        kit=FieldUniforms and FieldUniforms.pick(s) or nil}
end
local function picture(d)
    local ms=rawget(_G,"modularSoldiers")
    if ms and ms.decoFrame and (d.variant or d.kit) then
        local img=safe(ms.decoFrame,{name=d.tag.."_dead",modularVariant=d.variant,fieldKit=d.kit})
        if img then return img end
    end
    local gs=rawget(_G,"germanSide")
    local function get(t)
        if not t then return end
        local n=t.."_dead"
        if gs and gs.originalPicture then return gs.originalPicture(n) end
        return rawget(_G,n)
    end
    return get(d.tag) or get(d.fallback)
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
    for i=1,4 do data[i]=love.image.newImageData(w,h) end
    local function region(x,y)
        local u,v=x*94/w,y*116/h
        local edge=1.8*sin(u*1.73)+1.55*sin(.71*u)+sin(u*3.14)
        local side=1.4*cos(1.3*v)+1.6*sin(v*.66)
        if style==1 then
            if v>65+.16*(u-47)+edge then return u<47+side and 2 or 3 end
            if u>66+side and v>24 then return 4 end
        elseif style==2 then
            if v>53-.13*(u-47)+edge then return 2 end
            if v<24+edge and u>26 and u<60 then return 3 end
            if u<26+side and v>28 then return 4 end
        else
            if v>74+.21*(u-47)+edge then return u<47+side and 2 or 3 end
            if v<25+edge and u>26 and u<60 then return 4 end
        end
        return 1
    end
    local dx,dy=max(1,floor(w*.039)),max(1,floor(h*.035))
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
            if other(x,y+dy) or other(x,y-dy) or other(x+dx,y) or other(x-dx,y) then
                local m=(x*73+y*29+x*y*11)%41/41
                r,green,blue=.27+.39*m,.014+.049*m,.021+.041*m
                if m>.96 then r,green,blue=.77,.47,.32 end
            end
            data[i]:setPixel(x,y,r,green,blue,a)
        end
    end end
    src:release()
    for i=1,4 do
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
local points={{45,37},{54,42},{40,48},{47,25},{45,16},{35,76},{58,74},{37,35},{52,51},{43,40}}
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
    local run=1
    for i=1,(blast and 39 or 23) do
        local f=(i*37+seed)%97/97
        local a=sin(i*39+seed)*(blast and pi or (.08+.38*f))
        local t=(5+f*f*(blast and 94 or 85))*run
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
    if r<.12 then return end
    local n=seed%7
    if not textures[n] then textures[n]=saved(bake,96,paintPool,0,0,36,n,1) end
    stamp(textures[n],x,y,r/36,alpha)
end
local function spray(seed,age,blast)
    if age<=0 then return end
    local n=seed%11+(blast and 30 or 10)
    if not textures[n] then textures[n]=saved(bake,224,paintSpray,n,blast) end
    stamp(textures[n],0,0,min(1,age*6),1)
end
local function wound(d,t)
    local pos=points[d.zone]
    local x,y=pos[1]-47,pos[2]-58
    local grow=1-math.exp(-1.18*t)
    local side=x<0 and -1 or 1
    g.translate(x,y)
    g.push(); g.rotate(d.angle-d.rotation); spray(d.seed,t,false); g.pop()
    local head=d.zone==5 or d.zone==4
    local bleed=(head and 18 or 14)*grow
    stain(side*bleed,5*grow,1+bleed,d.seed,.69)
    -- Irregular runoff from the cloth into the pool.
    if grow>.02 then
        g.setColor(.31,.006,.011,.89); g.setLineWidth(1.1)
        g.line(0,0,side*bleed*.38,4*grow,side*bleed*.71,2*grow,side*bleed,6*grow)
    end
    stain(0,0,(head and 7.2 or 4.9)+grow*2,d.seed,.91)
    g.setColor(.105,.005,.01,1); g.ellipse("fill",0,0,2.9,2.3)
    g.setColor(.67,.07,.045,.96); g.ellipse("fill",1.5,1.4,1.4,.76)
    for j=1,5 do
        local a=d.seed+1.72*j
        g.setColor(.32,.007,.015,.93)
        g.circle("fill",cos(a)*(4+j),sin(a)*(5+j),.7+.2*j)
    end
    if d.zone==8 or d.zone==10 then
        stain(10,6,3.7+grow*2,d.seed+1,.88)
        g.setColor(.11,.003,.009,1); g.circle("fill",10,6,1.9)
    end
end
local function blast(d,t)
    local img=picture(d)
    if not img then return end
    local parts=split(img,d.style)
    if not parts then return end
    local w,h=img:getDimensions()
    local grow=1-math.exp(-2*t)
    stain(0,0,11+24*grow,d.seed,.9)
    spray(d.seed,t,true)
    for i=1,4 do
        local p=parts[i]
        if p then
            local vx,vy=p.x-w*.5,p.y-h*.5
            local f=min(1,t/(.42+i*.058))
            local span=(i==1 and 18 or 40+i*8)*d.spread
            local a=math.atan2(vy,vx)+sin(i+d.seed)*.42
            local dist=span*(1-(1-f)^2)
            local x,y=vx+cos(a)*dist,vy+sin(a)*dist
            local z=f*(1-f)*(i==1 and 33 or 81)
            local spin=sin(i*7.2+d.seed)*f*(i==1 and .7 or 2.4)
            if f>=.85 then
                stain(x-6*cos(a),y-6*sin(a),(i==1 and 22 or 13)*grow,d.seed+i,.79)
            end
            g.setColor(.06,.04,.03,.44-.012*z)
            g.draw(p.img,x+2,y+3,spin,1,1,p.x,p.y)
            g.setColor(1,1,1,1)
            g.draw(p.img,x-z*sin(d.rotation),y-z*cos(d.rotation),spin,1,1,p.x,p.y)
        end
    end
end
local clock,starts=0,weak()
-- Flame progression is cosmetic. Damage, death timing, voice, rewards and
-- survival are still decided by the game. Only movement is optionally held.
local active,flamer,remains=weak(),weak(),weak()
local function light(s)
    if type(s)~="table" or not valid(s.x,s.y) or options().burns==false then return end
    if active[s] then return active[s] end
    local d=identity(s)
    if not picture(d) then return end
    d.x,d.y,d.rotation,d.size=s.x,s.y,tonumber(s.rotation) or 0,5.1
    d.seed,d.burn=roll(s.x,s.y,s.id),true
    d.begin=clock-(flamer[s] and 1.55 or 0)
    active[s]=d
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
local function burn(d,t)
    local img=picture(d)
    if not img then return end
    local char=min(1,max(0,(t-1.8)/1.72))
    local scale=d.size/10
    local ca,sa=cos(d.rotation),sin(d.rotation)
    g.translate(d.x,d.y);g.scale(scale)
    g.push();g.rotate(d.rotation)
    if char>0 then
        g.setColor(.077,.06,.045,.24*char)
        g.ellipse("fill",1,-5,29,45)
        for i=1,23 do
            g.setColor(.054,.042,.04,.45*char)
            g.circle("fill",sin(i*17+d.seed)*30,cos(i*3.17+d.seed)*39,1+i%4)
        end
    end
    local w,h=img:getDimensions()
    g.setColor(.07,.067,.054,.56);g.draw(img,2,3,0,1,1,w/2,h/2)
    if char<1 then g.setColor(1,1,1,1);g.draw(img,0,0,0,1,1,w/2,h/2) end
    if char>0 then g.setColor(1,1,1,char);g.draw(charred(img),0,0,0,1,1,w/2,h/2) end
    -- Fine ash and ember marks follow the clothes, with the outline intact.
    if char>0 then
        for i=1,33 do
            local x,y=sin(i*37)*12,cos(i*23)*18-9
            g.setColor(.26,.23,.19,.58*char);g.ellipse("fill",x,y,1.2,.8)
        end
    end
    g.pop()
    if t>=5.6 then return end
    local power=min(1,.16+t*.52,max(0,(3.65-t)*.8))
    for i,p in ipairs(fireSpots) do
        local x,y=p[1]*ca-p[2]*sa,p[1]*sa+p[2]*ca
        local a=i*9+d.seed
        if i<=power*#fireSpots+1 and power>0 then
            local h=(12+power*26)*(.78+.21*sin(t*17+a)+.1*sin(t*29-a))
            flicker(x,y,h*min(1,power*3),t,a)
        end
        local f=(t*1.2+i*.61)%1
        local fade=min(1,max(0,(5.6-t)*.7))
        g.setColor(.14,.13,.115,fade*(1-f)*.32)
        g.circle("fill",x+16*f+4*sin(t*4+a),y-f*62-10,4+f*10)
        g.setColor(1,.56,.11,fade*(1-f))
        g.circle("fill",x+8*sin(t*4+a),y-f*48,1.25)
    end
end
local function fireAge(d) return min(2.15,clock-d.begin) end
function M.burnFrame(s,shadow)
    if not s then return false end
    if remains[s] then return true end
    local d=active[s]
    if not d then return false end
    if shadow then return true end
    return safe(function()
        saved(burn,d,fireAge(d));return true
    end) or false
end
-- Keep the vanilla entry for save compatibility. Hide only a matching
-- body in this render pass, and let it appear again with the mod disabled.
local blank,hidden=nil,weak()
function M.burnedDeco(b)
    if not b or type(b.name)~="string" or not b.name:match("_dead") or not valid(b.x,b.y) then return end
    if hidden[b]==nil and player and player.qmDeco then
        hidden[b]=false
        for i=#player.qmDeco,1,-1 do
            local q=player.qmDeco[i]
            if q.name==key and q.burn and math.abs(b.x-q.x)<2 and math.abs(b.y-q.y)<2 then
                hidden[b]=q; break
            end
        end
    end
    if hidden[b] then
        blank=blank or g.newImage(love.image.newImageData(1,1))
        return blank
    end
end

local function render(d,age)
    if d.burn then return burn(d,age) end
    g.translate(d.x,d.y); g.rotate(d.rotation)
    local s=(tonumber(d.size) or 5.1)/10
    g.scale(s,s)
    if d.style then blast(d,age) else wound(d,age) end
end
local function draw(d)
    -- Only the first few seconds animate. Restored corpses are already settled.
    if g.transformPoint then
        local x,y=g.transformPoint(d.x,d.y)
        local c=g.getCanvas()
        local w,h
        if c then w,h=c:getDimensions() else w,h=g.getDimensions() end
        local ex,ey=g.transformPoint(d.x+150,d.y)
        local pad=math.abs(ex-x)+math.abs(ey-y)+20
        if x < -pad or y < -pad or x>w+pad or y>h+pad then return end
    end
    local t=starts[d] and clock-starts[d] or 8
    if t>6 then starts[d]=nil end
    safe(saved,render,d,t)
end
local function add(x,y,rotation,size,fields)
    local d=QM.Decals.add(key,x,y,rotation,size,fields)
    if d then starts[d]=clock end
    return d
end

-- Both corpse insertion sites and the delayed combat event can fire for a kill.
-- Match by soldier object even if a second kill happened in the same tick.
local marks,broken,bodies=weak(),weak(),weak()
local pending={}
local function endFire(s)
    if remains[s] or broken[s] then return end
    local d=active[s] or light(s)
    if not d then return end
    local elapsed=fireAge(d)
    local q=add(d.x,d.y,d.rotation,d.size,d)
    if not q then return end
    q.begin=nil; starts[q]=clock-elapsed
    if marks[s] then QM.Decals.remove(marks[s]); marks[s]=nil end
    remains[s]=q; active[s]=nil; flamer[s]=nil
    if bodies[s] then hidden[bodies[s]]=q end
end
local function anchor(s,d)
    if not valid(s.x,s.y) then return end
    if options().stationary~=false then
        s.x,s.y=d.x,d.y
    else
        d.x,d.y=s.x,s.y
    end
end
local function fireStep()
    for s,d in pairs(active) do
        if s.dead==1 then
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
            if type(s)~="table" or (tonumber(s.onFire) or 0)<=0 or s.dead==1 then return ai(s,...) end
            local d=safe(light,s)
            if not d then return ai(s,...) end
            anchor(s,d)
            local result=pack(ai(s,...))
            if s.dead==1 or (tonumber(s.onFire) or 0)>0 then anchor(s,d) end
            if s.dead==1 then safe(endFire,s) end
            return unpack(result,1,result.n)
        end
        aiHook=true
    end
    local cm=rawget(_G,"CampaignMemorial") or package.loaded["includes/campaignMemorial"]
    if type(cm)=="table" and type(cm.ignite)=="function" and not M.memorial then
        local ignite=cm.ignite
        function cm.ignite(s,cause,...)
            if type(s)=="table" and tostring(cause):lower():find("flam",1,true) then flamer[s]=true end
            return ignite(s,cause,...)
        end
        M.memorial=cm
    end
end

local function align(d,b)
    if valid(b.x,b.y) then d.x,d.y=b.x,b.y end
    d.rotation=tonumber(b.rotation) or d.rotation
    d.size=tonumber(b.size) or d.size
end
local function killed(s,killer,weapon)
    if type(s)~="table" or broken[s] or remains[s] then return end
    if weapon=="fire" or active[s] or s.state=="deadBBQ" or (tonumber(s.onFire) or 0)>0 then
        safe(endFire,s)
        if marks[s] then QM.Decals.remove(marks[s]); marks[s]=nil end
        return
    end
    if not valid(s.x,s.y) or options().wounds==false then return end
    local seed=roll(s.x,s.y,s.id)
    local angle=seed*.47
    if type(killer)=="table" and valid(killer.x,killer.y) then
        angle=math.atan2(s.y-killer.y,s.x-killer.x)
    end
    local d=marks[s]
    if not d then
        d=add(s.x,s.y,tonumber(s.rotation) or 0,5.1,{zone=1+seed%#points,seed=seed,angle=angle})
        marks[s]=d
    elseif killer then d.angle=angle end
    if d and bodies[s] then align(d,bodies[s]) end
end
function M.body(s,b)
    if type(s)=="table" and type(b)=="table" and not broken[s] then
        bodies[s]=b
        if remains[s] then hidden[b]=remains[s];return end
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
    if not valid(s.x,s.y) or type(player)~="table" or options().blasts==false then return end
    local fields=identity(s)
    local img=picture(fields)
    if not img then return end
    fields.seed=roll(s.x,s.y,s.id)
    fields.style=1+fields.seed%3
    fields.spread=(tonumber(options().spread) or 100)/100
    if not split(img,fields.style) then return end
    local ctx={x=s.x,y=s.y,angle=tonumber(s.rotation) or fields.seed*.11,fields=fields,
        tag=s.tag or fields.tag,owner=player,lists={player.particles,player.topParticles,player.deco},counts={}}
    for i=1,3 do
        if type(ctx.lists[i])=="table" then ctx.counts[i]=#ctx.lists[i] end
    end
    return ctx
end
local function after(s,ctx)
    if ctx.owner~=player then return end
    local d=add(ctx.x,ctx.y,ctx.angle,5.1,ctx.fields)
    if not d then return end
    broken[s]=true
    active[s]=nil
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
local inside=false
local function hook(name,fake)
    local orig=rawget(_G,name)
    if type(orig)~="function" then return false end
    local function make(game)
        return function(first,...)
            if inside then return game(first,...) end
            local s=first
            if fake then
                local y,faction=...
                s={x=first,y=y,faction=faction}
            end
            if type(s)~="table" then return game(first,...) end
            local ctx=safe(before,s)
            if not ctx then return game(first,...) end
            inside=true
            local r=pack(pcall(game,first,...))
            inside=false
            if not r[1] then error(r[2],0) end
            safe(after,s,ctx)
            return unpack(r,2,r.n)
        end
    end
    _G[name]=make(orig)
    return true
end

-- Display-only samples. The preview bypasses the combat callbacks, never
-- writing to any player list, and uses the same renderer as the battlefield.
local preview=false
local function sample(kind,x,y,rotation,age,tag,index)
    local d={x=x,y=y,size=5.1,rotation=rotation,seed=(kind==1 and 23 or 19)+index*7,
        angle=-.37+index*.26,zone=({8,5,7})[index+1],tag=tag,fallback="axis",spread=(tonumber(options().spread) or 100)/100}
    local img=picture(d)
    if not img then return false end
    if kind==2 then d.style=index+1 end
    if kind==1 or age<0 then
        g.setColor(1,1,1,1)
        g.draw(img,x,y,rotation,.51,.51,img:getWidth()/2,img:getHeight()/2)
    end
    if age>=0 then saved(render,d,age) end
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
    g.setFont(small); g.printf("LIVE PREVIEW     /     CTRL + F8 TO CLOSE",400,25,472,"right")
    local t=(clock-preview)%5-.4
    local index=floor((clock-preview)/5)%3
    for i=1,2 do
        local x=26+(i-1)*432
        g.setColor(.295,.323,.225,1); g.rectangle("fill",x,70,416,351,3)
        for j=1,330 do
            g.setColor(.18,.19,.12,.16)
            g.ellipse("fill",x+9+j*173%398,79+j*j*31%332,1+j%7,1+j%3)
        end
        g.push(); g.translate(x+209,245);g.scale(tonumber(options().spread)==150 and 1.78 or 2.26)
        local ok
        if index==1 then
            local d={x=0,y=0,size=5.1,rotation=i==1 and .57 or -.37,seed=i*133,tag=i==1 and "axis" or "allied",burn=true}
            ok=picture(d)
            if ok then saved(render,d,max(0,t)+(i==2 and 1.55 or 0)) end
        else
            ok=sample(i,0,0,i==1 and .68 or -.41,t,i==1 and "axis" or "allied",index)
        end
        g.pop()
        g.setColor(.92,.89,.78,1)
        local label=index==1 and (i==1 and "03    Ignition" or "04    Flamethrower") or (i==1 and "01    Rifle wound" or "02    Blast fragmentation")
        g.print(ok and label or "Waiting for soldier sprites",x,437)
    end
    g.setColor(.72,.72,.65,1); g.print("Enlarged samples   /   Changes every five seconds   /   Battle continues",26,474)
end
function M.toggle()
    if preview then preview=false else preview=clock end
end
local function reset()
    pending={}; starts,marks,broken,bodies=weak(),weak(),weak(),weak()
    active,flamer,remains,hidden=weak(),weak(),weak(),weak()
    preview=false
end
local registered,normalHook,fakeHook=false,false,false
local function setup()
    if not (QM and QM.Decals and QM.Events) then return end
    if not registered then
        QM.Decals.register(key,{draw=draw,live=true})
        if QM.Draw and QM.Draw.reach then QM.Draw.reach("mod_decals",145) end
        QM.Events.on("soldier_killed",killed,"mud_and_gore")
        QM.Events.on("game_loaded",reset,"mud_and_gore")
        QM.Events.on("battle_end",reset,"mud_and_gore")
        QM.Events.on("world_moved",function(amount)
            for _,d in pairs(active) do d.x=d.x-(tonumber(amount) or 0) end
        end,"mud_and_gore")
        registered=true
    end
    if not normalHook then normalHook=hook("gib",false) end
    if not fakeHook then fakeHook=hook("fakeGib",true) end
end
local function tick(dt)
    clock=clock+min(.1,max(0,tonumber(dt) or 0))
    if not registered or not normalHook or not fakeHook then setup() end
    if not aiHook or not M.memorial then watchFire() end
    for i=#pending,1,-1 do
        local s=pending[i]; pending[i]=nil
        if marks[s] then align(marks[s],bodies[s])
        elseif not broken[s] then safe(killed,s) end
    end
end
function M.install()
    if M.installed then return end
    M.installed=true
    local update,drawGame=love.update,love.draw
    function love.update(dt,...)
        safe(tick,dt)
        if next(active) then safe(fireStep) end
        local out
        if update then out=pack(update(dt,...)) end
        if next(active) then safe(fireStep) end
        if out then return unpack(out,1,out.n) end
    end
    function love.draw(...)
        if drawGame then drawGame(...) end
        if preview then safe(saved,overlay) end
    end
    log("Loaded 0.4.0. Ctrl+F8 toggles the casualty preview.")
end
return M
