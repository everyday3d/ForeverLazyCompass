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
function Pins.Sources(pinst, px, py)
    local near = {}
    for _, p in ipairs(List()) do
        if p.instance == pinst then near[#near + 1] = { pin = p, dist = (p.x - px) ^ 2 + (p.y - py) ^ 2 } end
    end
    table.sort(near, function(a, b) return a.dist < b.dist end)
    local out = {}
    for i, e in ipairs(near) do
        local p = e.pin
        out[i] = { p.instance, p.x, p.y, COLOR, nil, 1, { who = p.from and (p.from .. " target") or "My pin", name = p.name }, pin = p }
    end
    return out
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
