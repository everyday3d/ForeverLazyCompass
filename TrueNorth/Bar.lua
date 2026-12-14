-- The bar: what goes on it, the right-click menu, /fc, and the door other addons come in by.
--
-- For other addons (Forever Lazy uses this):
--   ForeverLazyCompass.Register(name, provider)   every field of provider is optional
--       Sources()   -> markers, most important first: { { instance, x, y, {r,g,b}, letter, raidIcon, { who =, name = } }, ... }
--       Target()    -> the next stop, for the words under the bar: { instance =, x =, y =, name =, detail = }
--       Body()      -> while I am a ghost: addon.CompassBody's shape, { source =, stop = }
--       Settings()  -> that addon's old compass settings, taken over the first time
--       covers      = { quests = true }   it chooses the quest markers, so mine stay off
--   ForeverLazyCompass.Toggle()   ForeverLazyCompass.OpenOptions()   ForeverLazyCompass.AddPin(map, x, y, name)  (x, y from 0 to 1)
local ADDON, ns = ...
local addon = ns.addon

local MAX_PINS, MAX_QUESTS = 3, 5
local QUEST_COLOR = { 1, 0.82, 0 }

local bar
local providers, order = {}, {}

local function Ask(provider, what)
    local fn = provider[what]
    if not fn then return nil end
    local ok, v = pcall(fn)
    if ok then return v end
    if not provider.reported then
        provider.reported = true
        addon.Print("another addon's compass markers failed: " .. tostring(v))
    end
    return nil
end

local function Covered(what)
    for _, name in ipairs(order) do
        local c = providers[name].covers
        if c and c[what] then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- What goes on the bar
--------------------------------------------------------------------------------
-- top: my first quest (the focused one, else the nearest). It alone gets the skull; a skull on every quest buried the rest of the
-- bar, so the other unfinished ones are thin ticks. A hand-in keeps its ? wherever it comes
local topMarks = setmetatable({}, { __mode = "k" })
local otherMarks = setmetatable({}, { __mode = "k" })
local function QuestSource(t, top)
    -- the quest list is looked up twice a second and drawn twenty times: each quest's marker is made once for it
    local store = otherMarks
    if top then store = topMarks end
    local kept = store[t]
    if kept then return kept end
    local name = t.title
    if t.line and t.line ~= "" then name = name .. " - " .. t.line end
    kept = { t.instance, t.x, t.y, QUEST_COLOR, nil, nil,
        { who = t.focused and "Focused quest" or "My quest", name = name,
          kind = t.done and "turnin" or (top and "kill" or "more") } }
    store[t] = kept
    return kept
end

-- someone another addon already marks (its partner or friend) is not marked twice
local function Near(list, s)
    for _, o in ipairs(list) do
        if o[1] == s[1] and math.abs(o[2] - s[2]) < 3 and math.abs(o[3] - s[3]) < 3 then return true end
    end
    return false
end

-- the markers, most important first, and the next stop for the words under the bar
function addon.Collect(px, py, pinst, now)
    local db = addon.GetDB()
    local sources, target = {}, nil
    for _, name in ipairs(order) do
        for _, s in ipairs(Ask(providers[name], "Sources") or {}) do sources[#sources + 1] = s end
        target = target or Ask(providers[name], "Target")
    end
    if not px then return sources, target end

    local quests = {}
    if db.showQuests and not Covered("quests") then quests = addon.Quests.TargetsNow(pinst, px, py, now) end
    local pins = db.showPins and addon.Pins.Sources(pinst, px, py) or {}
    local party = db.showParty and addon.Party.Sources() or {}

    local guard = addon.Pins.Guard(pinst, px, py)
    if guard and guard.instance == pinst then
        sources[#sources + 1] = { guard.instance, guard.x, guard.y, { 1, 0.4, 0.4 }, nil, nil, { who = "Next stop", name = guard.name, wp = guard } }
        target = target or guard
    end
    if quests[1] then sources[#sources + 1] = QuestSource(quests[1], true) end
    for i = 1, math.min(MAX_PINS, #pins) do sources[#sources + 1] = pins[i] end
    for _, s in ipairs(party) do
        if not Near(sources, s) then sources[#sources + 1] = s end
    end
    for i = 2, math.min(MAX_QUESTS, #quests) do sources[#sources + 1] = QuestSource(quests[i]) end

    if not target then
        local q, p = quests[1], pins[1] and pins[1].pin
        if q and (q.focused or not p) then
            target = { instance = q.instance, x = q.x, y = q.y, name = q.title, detail = q.line }
        elseif p then
            target = { instance = p.instance, x = p.x, y = p.y, name = p.name }
        end
    end
    return sources, target
end

--------------------------------------------------------------------------------
-- My body
--------------------------------------------------------------------------------
local function OwnBody()
    local hbd = ns.api.hbd
    local map = hbd and hbd:GetPlayerZone()
    if map and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition then
        local ok, pos = pcall(C_DeathInfo.GetCorpseMapPosition, map)
        if ok and pos then
            local cx, cy
            if pos.GetXY then cx, cy = pos:GetXY() else cx, cy = pos.x, pos.y end
            if cx and cy and (cx ~= 0 or cy ~= 0) then
                local x, y, inst = hbd:GetWorldCoordinatesFromZone(cx, cy, map)
                if x then return inst, x, y end
            end
        end
    end
    local d = addon.GetDB().lastDeath
    if d and d.x then return d.instance, d.x, d.y end
end

function addon.Body()
    if not (UnitIsGhost and UnitIsGhost("player")) or addon.GetDB().showBody == false then return nil end
    for _, name in ipairs(order) do
        local body = Ask(providers[name], "Body")
        if body then return body end
    end
    local inst, x, y = OwnBody()
    if inst then return addon.CompassBody(inst, x, y) end
    return nil
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------
local timer = 0
function addon.Update(dt)
    local db = addon.GetDB()
    if not (db and bar) then return end
    timer = timer + dt
    if timer < 0.05 then return end
    timer = 0
    if not db.compassBar or addon.CompassHidden() then bar:Hide(); return end
    bar:SetScale(addon.CompassScale())
    bar:Show()
    local hbd = ns.api.hbd
    local px, py, pinst = hbd:GetPlayerWorldPosition()
    local facing = GetPlayerFacing()
    local body = addon.Body()
    local sources, target
    if body then
        sources, target = { body.source }, body.stop
    else
        sources, target = addon.Collect(px, py, pinst, GetTime())
    end
    addon.CompassTargetText(bar, target, px, py, pinst)
    addon.CompassPlace(bar, sources, pinst, px, py, facing)
    -- reached one of my pins, or where a guard sent me (not while flying past, or as a ghost)
    local reached = addon.Pins.Reached(pinst, px, py)
    if reached and not body and not (UnitOnTaxi and UnitOnTaxi("player")) then addon.CompassArrived(bar) end
end

function addon.ApplyLayout()
    if not bar then return end
    local p = addon.GetDB().pos.compass or { point = "TOP", x = 0, y = -30 }
    bar:ClearAllPoints()
    bar:SetPoint(p.point, UIParent, p.point, p.x, p.y)
end

function addon.RefreshOptions()
    if addon.OptionsRefresh then addon.OptionsRefresh() end
    if addon.Pins then addon.Pins.Draw() end
end

function addon.Toggle(on)
    local db = addon.GetDB()
    if on == nil then on = not db.compassBar end
    db.compassBar = on and true or false
    addon.RefreshOptions()
    addon.Print("compass " .. (db.compassBar and "on" or "off. /fc brings it back."))
end

-- right-click on the bar (this takes the place of the shared file's menu, which is about Forever Lazy's settings)
function addon.CompassMenu()
    local db = addon.GetDB()
    local function Switch(text, key)
        return { text = (db[key] == true and "|cff55ff55on|r   " or "off  ") .. text, fn = function()
            db[key] = db[key] ~= true
            addon.RefreshOptions()
        end }
    end
    local function Switch2(text, key)        -- (on unless it was turned off)
        return { text = (db[key] ~= false and "|cff55ff55on|r   " or "off  ") .. text, fn = function() db[key] = db[key] == false end }
    end
    local items = {
        Switch("Directions (N, E, S, W)", "compassDirections"),
        Switch("Distance under the markers", "compassDistance"),
        Switch("Quest icons", "compassIcons"),
        Switch("Next stop in words", "compassText"),
        Switch("Soft pill look", "compassPill"),
        Switch("Flash and ding on arrival", "compassArrive"),
        Switch("My quests", "showQuests"),
        Switch("My map pins", "showPins"),
        Switch("My group", "showParty"),
        Switch("Lock the compass", "compassLocked"),
    }
    items[#items + 1] = Switch("Glow when closing in", "compassGlow")
    items[#items + 1] = { text = "Skin: " .. addon.CompassSkinName() .. "  (click for the next)", fn = function() addon.CompassNextSkin(); addon.RefreshOptions() end }
    if #db.pins > 0 then items[#items + 1] = { text = "Remove all my pins (" .. #db.pins .. ")", fn = function() addon.Pins.Clear() end } end
    if addon.ThankSettings and not addon.ThankQuiet() then
        items[#items + 1] = Switch("Thank people who buff me", "autoThank")
        if db.autoThank == true then
            items[#items + 1] = { text = "     Thank with: " .. addon.ThankHowName() .. "  (click for the next)", fn = function() addon.ThankNextHow(); addon.ThankPreview() end }
            if addon.ThankSettings().how ~= "emote" then items[#items + 1] = { text = "     Change the words", fn = function() addon.ThankAskWords() end } end
            items[#items + 1] = Switch2("     Not people in my group", "thankSkipGroup")
            items[#items + 1] = Switch2("     Tell me who buffed me", "thankNote")
        end
    end
    items[#items + 1] = { text = "Hide the compass", fn = function() addon.Toggle(false) end }
    items[#items + 1] = { text = "All the settings", fn = function() addon.OpenOptions() end }
    addon.ShowMenu(items, "TrueNorth")
end

--------------------------------------------------------------------------------
-- The door for other addons
--------------------------------------------------------------------------------
-- the first time Forever Lazy comes in, the bar takes over how its compass looked and where it stood
local function Import(provider)
    local db = addon.GetDB()
    if not db or db.imported or not provider.Settings then return end
    local s = Ask(provider, "Settings")
    if not s then return end
    db.imported = true
    for _, key in ipairs({ "compassDirections", "compassDistance", "compassIcons", "compassText", "compassPill" }) do db[key] = s[key] == true end
    for _, key in ipairs({ "compassScale", "compassLocked", "compassHideCombat", "compassHideResting", "compassHideTaxi",
                           "compassHideInstance", "units", "compassArrive", "compassGlow", "compassSkin" }) do
        if s[key] ~= nil then db[key] = s[key] end
    end
    if s.pos then db.pos.compass = { point = s.pos.point, x = s.pos.x, y = s.pos.y } end
    addon.ApplyLayout()
end

local function Register(name, provider)
    if type(name) ~= "string" or type(provider) ~= "table" then return false end
    if not providers[name] then order[#order + 1] = name end
    providers[name] = provider
    Import(provider)
    return true
end

ForeverLazyCompass = {          -- (the name other addons knock at: kept from before the rename)
    Register = Register,
    -- another addon's spot was reached: flash and ding, if that is switched on. True when it did
    Arrived = function() return addon.CompassArrived(bar) end,
    Toggle = function() addon.Toggle() end,
    OpenOptions = function() if addon.OpenOptions then addon.OpenOptions() end end,
    AddPin = function(map, x, y, name) return addon.Pins.Add(map, x, y, name) ~= nil end,
}

--------------------------------------------------------------------------------
-- /fc
--------------------------------------------------------------------------------
local function Debug()
    local db = addon.GetDB()
    local hbd = ns.api.hbd
    local px, py, pinst = hbd:GetPlayerWorldPosition()
    local lines = {
        "quest data: " .. (addon.Quests.QuestieState() == "ready" and "Questie, with ours filling gaps"
            or addon.Quests.QuestieState() == "loading" and "ours while Questie loads" or "ours"),
        "Questie's TomTom buttons: " .. ((_G.TomTom and _G.TomTom.isForeverLazyCompass) and "make compass pins"
            or (_G.TomTom and "go to TomTom") or "not linked"),
        "objectives and hand-ins with a place: " .. #addon.Quests.Wanted(),
        "quests with a place on this continent: " .. (px and #addon.Quests.Targets(pinst, px, py) or 0),
        "pins: " .. #db.pins,
        "other addons on the bar: " .. (#order > 0 and table.concat(order, ", ") or "none"),
    }
    for _, l in ipairs(lines) do addon.Print(l) end
end

local function Command(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" then addon.Toggle()
    elseif cmd == "on" then addon.Toggle(true)
    elseif cmd == "off" then addon.Toggle(false)
    elseif cmd == "pin" then addon.Pins.Command(rest)
    elseif cmd == "pins" then
        if rest:lower() == "clear" then addon.Pins.Clear(); addon.Print("all pins removed.")
        else
            local list = addon.GetDB().pins
            if #list == 0 then addon.Print("no pins. Alt + click the world map, or /fc pin.") end
            for i, p in ipairs(list) do
                addon.Print(string.format("%d. %s (%s %.0f, %.0f)", i, p.name, addon.Pins.MapName(p.map), p.zx * 100, p.zy * 100))
            end
        end
    elseif cmd == "options" or cmd == "settings" then addon.OpenOptions()
    elseif cmd == "lock" then
        local db = addon.GetDB()
        db.compassLocked = not db.compassLocked
        addon.RefreshOptions()
        addon.Print("compass " .. (db.compassLocked and "locked" or "unlocked: drag it where you like"))
    elseif cmd == "thank" and addon.HandleExtraCommand then addon:HandleExtraCommand("thank", rest)
    elseif cmd == "crafts" then addon.ToggleTradeSkills()
    elseif cmd == "debug" then Debug()
    else
        addon.Print("/fc on or off, /fc pin [x y] [name], /fc pins [clear], /fc lock, /fc thank, /fc options, /fc crafts, /fc debug")
    end
end
addon.Command = Command

SLASH_FOREVERLAZYCOMPASS1 = "/fc"
SLASH_FOREVERLAZYCOMPASS2 = "/flc"
SLASH_FOREVERLAZYCOMPASS3 = "/truenorth"
if SlashCmdList then SlashCmdList["FOREVERLAZYCOMPASS"] = Command end

--------------------------------------------------------------------------------
-- Starting and keeping up
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_DEAD", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
                     "QUEST_TURNED_IN", "UNIT_QUEST_LOG_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg)
    if event == "ADDON_LOADED" then
        if arg == ADDON then addon.InitDB()
        elseif arg == "ForeverLazyCompass" then addon.TakeOld() end
        return
    end
    if not addon.GetDB() then addon.InitDB() end
    if event == "PLAYER_LOGIN" then
        bar = addon.CompassMake("ForeverLazyCompass_Bar")
        addon.ApplyLayout()
        addon.Pins.HookMap()
        addon.Pins.Draw()
        -- after every addon has had its turn: a real TomTom is there by now if I have it
        if C_Timer and C_Timer.After then C_Timer.After(1, addon.Questie.Start) else addon.Questie.Start() end
    elseif event == "PLAYER_DEAD" then
        local x, y, inst = ns.api.hbd:GetPlayerWorldPosition()
        if x then addon.GetDB().lastDeath = { x = x, y = y, instance = inst } end
    else
        addon.Quests.Dirty()
    end
end)

local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt) addon.Update(dt) end)
