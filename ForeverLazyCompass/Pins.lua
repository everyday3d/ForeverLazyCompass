-- My own pins: spots I mark myself, on the compass, the world map and the minimap.
--   Alt + left-click on the world map      a pin there
--   right-click a pin on a map             take it away
--   /fc pin [x y] [name]                   a pin where I stand, or at x y on the map I am in
--   /fc pins [clear]                       list them, or take them all away
local ADDON, ns = ...
local addon = ns.addon

local Pins = {}
addon.Pins = Pins

local COLOR = { 0.2, 0.9, 1 }
local MAX = 20
local ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"        -- the game's yellow star

local function List() return addon.GetDB().pins end

local function MapName(map)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name or "?"
end
Pins.MapName = MapName

local made = { world = {}, mini = {} }

local function OnEnter(self)
    if not (GameTooltip and self.pin) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.pin.name, 1, 0.82, 0)
    GameTooltip:AddLine(string.format("%s %.0f, %.0f", MapName(self.pin.map), self.pin.zx * 100, self.pin.zy * 100), 1, 1, 1)
    GameTooltip:AddLine("Right-click to remove", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Icon(kind, i, size)
    local f = made[kind][i]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(size, size)
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetAllPoints(); f.tex:SetTexture(ICON)
    f:EnableMouse(true)
    f:SetScript("OnEnter", OnEnter)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnMouseUp", function(self, button) if button == "RightButton" and self.pin then Pins.Remove(self.pin) end end)
    made[kind][i] = f
    return f
end

function Pins.Draw()
    local maps = ns.api.pins
    if not maps then return end
    maps:RemoveAllWorldMapIcons(Pins)
    maps:RemoveAllMinimapIcons(Pins)
    if addon.GetDB().showPins == false then return end
    for i, p in ipairs(List()) do
        local w = Icon("world", i, 16)
        w.pin = p
        maps:AddWorldMapIconMap(Pins, w, p.map, p.zx, p.zy, HBD_PINS_WORLDMAP_SHOW_PARENT or 1)
        local m = Icon("mini", i, 12)
        m.pin = p
        maps:AddMinimapIconMap(Pins, m, p.map, p.zx, p.zy, true, false)
    end
end

-- zx, zy are 0 to 1 on that map. from: who asked ("Questie" for its buttons); quiet: no chat line
function Pins.Add(map, zx, zy, name, from, quiet)
    local hbd = ns.api.hbd
    if not (map and zx and zy and hbd) or zx < 0 or zx > 1 or zy < 0 or zy > 1 then return nil end
    local x, y, inst = hbd:GetWorldCoordinatesFromZone(zx, zy, map)
    if not x then addon.Print("that map has no positions, so no pin there."); return nil end
    local list = List()
    if #list >= MAX then table.remove(list, 1) end
    if not name or name == "" then name = string.format("Pin %.0f, %.0f", zx * 100, zy * 100) end
    local pin = { map = map, zx = zx, zy = zy, x = x, y = y, instance = inst, name = name, from = from }
    list[#list + 1] = pin
    Pins.Draw()
    if not quiet then addon.Print("pin added: " .. name .. " (" .. MapName(map) .. ")") end
    return pin
end

function Pins.Remove(pin, quiet)
    local list = List()
    for i, p in ipairs(list) do
        if p == pin then
            table.remove(list, i)
            if GameTooltip then GameTooltip:Hide() end
            Pins.Draw()
            if not quiet then addon.Print("pin removed: " .. p.name) end
            return true
        end
    end
    return false
end

function Pins.Clear()
    local list = List()
    for i = #list, 1, -1 do list[i] = nil end
    Pins.Draw()
end

-- the pins on my continent as compass sources, nearest first
-- (asked for twenty times a second: the lists and each pin's marker are kept, not made anew)
local near, out, dist = {}, {}, {}
local markers = setmetatable({}, { __mode = "k" })
local function Nearer(a, b) return dist[a] < dist[b] end
function Pins.Sources(pinst, px, py)
    local n = 0
    for _, p in ipairs(List()) do
        if p.instance == pinst then
            n = n + 1
            near[n] = p
            dist[p] = (p.x - px) ^ 2 + (p.y - py) ^ 2
        end
    end
    for i = #near, n + 1, -1 do near[i] = nil end
    table.sort(near, Nearer)
    for i = 1, n do
        local p = near[i]
        local m = markers[p]
        if not m then
            m = { p.instance, p.x, p.y, COLOR, nil, 1, { who = p.from and (p.from .. " target") or "My pin", name = p.name }, pin = p }
            markers[p] = m
        end
        out[i] = m
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    return out
end

-- true once when I walk up to one of my pins (or got to a guard's spot). A pin dropped where I stand says nothing until I have
-- been away from it and come back
local NEAR, AWAY = 15, 30
local armed = setmetatable({}, { __mode = "k" })
local guardReached = false
function Pins.Reached(pinst, px, py)
    local hit = guardReached
    guardReached = false
    if not px then return hit end
    for _, p in ipairs(List()) do
        if p.instance == pinst then
            local d = (p.x - px) ^ 2 + (p.y - py) ^ 2
            if d > AWAY ^ 2 then armed[p] = true
            elseif d <= NEAR ^ 2 and armed[p] then armed[p] = nil; hit = true end
        end
    end
    return hit
end

function Pins.Command(rest)
    local a, b, name = (rest or ""):match("^%s*([%d%.]+)[%s,]+([%d%.]+)%s*(.*)$")
    local zx, zy
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if a then
        zx, zy = (tonumber(a) or -100) / 100, (tonumber(b) or -100) / 100
    else
        name = (rest or ""):match("^%s*(.-)%s*$")
        local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
        if pos then zx, zy = pos:GetXY() end
    end
    if not Pins.Add(map, zx, zy, name) then addon.Print("no pin: use /fc pin, or /fc pin 45 60 (numbers from 0 to 100).") end
end

-- Asking a guard: the flag they put on the map goes on the compass, with the picture of what I asked for, until I get there.
-- It is not a saved pin. (With Forever Lazy installed, it does this itself.)
local guard, lastGossip, lastSig, talking = nil, -100, nil, false
function Pins.GuardCheck()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if loaded and loaded("ForeverLazy") then return end
    local hbd = ns.api.hbd
    if (not talking and GetTime() - lastGossip > 8) or not (hbd and addon.CompassGuardFlag) then return end
    local map, zx, zy, name, sig = addon.CompassGuardFlag()
    if not map then return end
    sig = sig .. ":" .. tostring(addon.CompassAskedStamp and addon.CompassAskedStamp() or 0)
    if sig == lastSig then return end
    lastSig = sig
    local x, y, inst = hbd:GetWorldCoordinatesFromZone(zx, zy, map)
    if not x then return end
    guard = { instance = inst, x = x, y = y, name = "Guard: " .. tostring(name), serviceIcon = addon.CompassServiceIcon(addon.CompassAskedFor(), name) }
end
function Pins.GuardGossip() lastGossip = GetTime() end
function Pins.Guard(pinst, px, py)
    if guard and px and guard.instance == pinst and (guard.x - px) ^ 2 + (guard.y - py) ^ 2 <= 20 ^ 2 then guard, guardReached = nil, true end
    return guard
end
if CreateFrame then
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "GOSSIP_SHOW", "GOSSIP_CLOSED", "DYNAMIC_GOSSIP_POI_UPDATED", "GOSSIP_POI_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event)
        if event == "GOSSIP_SHOW" or event == "GOSSIP_CLOSED" then Pins.GuardGossip(); talking = event == "GOSSIP_SHOW" end
        if event ~= "GOSSIP_SHOW" and C_Timer then C_Timer.After(0.4, function() pcall(Pins.GuardCheck) end) end
    end)
end

-- Alt + left-click on the world map
local hooked
function Pins.HookMap()
    local canvas = WorldMapFrame and WorldMapFrame.ScrollContainer
    if hooked or not (canvas and canvas.HookScript) then return end
    hooked = true
    canvas:HookScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not (IsAltKeyDown and IsAltKeyDown()) then return end
        if addon.GetDB().showPins == false then return end
        local zx, zy = self:GetNormalizedCursorPosition()
        Pins.Add(WorldMapFrame:GetMapID(), zx, zy)
    end)
end
