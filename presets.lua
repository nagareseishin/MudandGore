-- One write for a full preset, using the actual registered defaults including
-- submenu options. Keep save data, hotkeys and other mods' settings intact.
local id,api="mud_and_gore",{}
local vanilla={wounds=false,tread_damage=false,settled_cache=false,stock_blood=true,bleeding=false,water_blood=false,dry_pools=false,living_wounds=false,bandage_delay=0,cover_poses=false,fragment_wounds=false,casualty_volume=0,casualty_set=0,blood_smears=0,fallen_poses=0,stun_vomit=0,downed_vomit=0,bleed_poses=0,seek_safety=false,live_reactions=0,poses=0,crawl_reactions=0,chest_blood=false,pose_turns=0,death_seconds=0,death_frequency=0,trauma=false,melee_marks=false,back_pool=0,blasts=false,partial_blasts=false,trace=false,snow_seconds=0,smoulder_seconds=0,burns=false,repeat_hits=false,burial=false,decay=0,seasonal_decay=false}
local missing={}
local function preset(stock)
    local menu=QM.Menu
    local entry=menu and menu.optionsByMod[id]
    if not entry then return end
    if menu.typing and menu.stopTyping then menu.stopTyping(false) end
    local store=menu.saveCurrentSettings
    menu.saveCurrentSettings=function() end
    local ok,err=pcall(function()
        for _,row in ipairs(entry.options) do
            if row.default~=nil then
                local value=row.default
                if stock and vanilla[row.id]~=nil then value=vanilla[row.id] end
                menu.setOptionValue(id,row,value)
            end
        end
    end)
    menu.saveCurrentSettings=store
    if not ok then error(err,0) end
    if store then store() end
end
function api.defaults() preset(false) end
function api.vanilla() preset(true) end
-- Muted labels retain their normal button, editable value and tooltip.
function api.hints()
    local m=QM.Menu
    local entry=m and m.optionsByMod and m.optionsByMod[id]
    if not entry then return end
    local labels={}
    for _,v in ipairs(entry.options) do
        local dep=missing[v.id]
        if dep then
            v.originalHint=v.originalHint or v.description or ""
            local absent=not rawget(_G,dep[1])
            v.description=absent and (dep[2].." unavailable. This setting is saved and will take effect when enabled. "..v.originalHint) or v.originalHint
            if absent then labels[(v.label or v.id):upper()]=true end
        end
    end
    return labels
end
if next(missing) then
    local draw=love.draw
    function love.draw(...)
        if not draw then return end
        if not (QM.Page and QM.Page.shown and QM.Page.shown("settings")) then return draw(...) end
        local absent=api.hints()
        if not absent or not next(absent) then return draw(...) end
        local g=love.graphics
        local function mute(fn)
            return function(s,...)
                if type(s)~="string" or not absent[s:upper()] then return fn(s,...) end
                local r,b,c,a=g.getColor()
                g.setColor(.52,.54,.51,a);fn(s,...);g.setColor(r,b,c,a)
            end
        end
        local pr,pf=g.print,g.printf
        g.print,g.printf=mute(pr),mute(pf)
        local ok,err=pcall(draw,...)
        g.print,g.printf=pr,pf
        if not ok then error(err,0) end
    end
end
return api
