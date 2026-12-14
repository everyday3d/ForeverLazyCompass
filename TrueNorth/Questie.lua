-- Working with Questie.
--   * its data and the quest I focus in it are used by Quests.lua
--   * it tells me when it has loaded and when a quest changes (its public API)
--   * its "Set TomTom Target" (tracker and journey) and Ctrl + click on its map icons make a compass pin. Those buttons
--     only talk to TomTom, so when TomTom is NOT installed ForeverLazyCompass answers in its place, for Questie only
local ADDON, ns = ...
local addon = ns.addon

local Link = {}
addon.Questie = Link

local mine                  -- the stand-in, when it is in place

local function Same(a, b) return a and b and math.abs(a - b) < 0.0005 end

-- a waypoint in TomTom's shape: Questie keeps it and compares [1], [2], [3], .title and .from
local function Waypoint(pin)
    return { pin.map, pin.zx, pin.zy, title = pin.name, from = pin.from }
end

local function Find(w)
    if type(w) ~= "table" then return nil end
    for _, p in ipairs(addon.GetDB().pins) do
        if p.from == "Questie" and p.map == w[1] and Same(p.zx, w[2]) and Same(p.zy, w[3]) then return p end
    end
    return nil
end

local function MakeStandIn()
    return {
        isForeverLazyCompass = true,
        AddWaypoint = function(_, map, x, y, opts)
            local db = addon.GetDB()
            if not (opts and opts.from == "Questie") or db.questieButtons == false or db.showPins == false then return nil end
            -- one Questie target at a time, the way its own buttons treat TomTom
            for i = #db.pins, 1, -1 do
                if db.pins[i].from == "Questie" then addon.Pins.Remove(db.pins[i], true) end
            end
            local pin = addon.Pins.Add(map, x, y, opts.title, "Questie")
            return pin and Waypoint(pin) or nil
        end,
        RemoveWaypoint = function(_, w)
            local pin = Find(w)
            if pin then addon.Pins.Remove(pin, true) end
        end,
    }
end

-- put the stand-in in place, or take it away, as the settings and the other addons ask. Never over a real TomTom
function Link.Buttons()
    local want = _G.QuestieLoader ~= nil and addon.GetDB().questieButtons ~= false
    if want and _G.TomTom == nil then
        mine = mine or MakeStandIn()
        _G.TomTom = mine
    elseif not want and mine and _G.TomTom == mine then
        _G.TomTom = nil
    end
    return mine ~= nil and _G.TomTom == mine
end

-- called once everything has loaded
function Link.Start()
    Link.Buttons()
    local api = _G.Questie and _G.Questie.API
    if not api then return end
    if api.RegisterOnReady then pcall(api.RegisterOnReady, function() addon.Quests.Reset() end) end
    if api.RegisterForQuestUpdates then pcall(api.RegisterForQuestUpdates, function() addon.Quests.Dirty() end) end
end
