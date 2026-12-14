-- My group on the compass: the first letter of each name, in their class colour. The game gives addons no position for
-- people inside dungeons and raids, so there they are left out. In a raid it is the people in my own group of five.
local ADDON, ns = ...
local addon = ns.addon

local Party = {}
addon.Party = Party

local FALLBACK = { 0.4, 0.8, 1 }

local colours = {}
local function Colour(unit)
    local _, class
    if UnitClass then _, class = UnitClass(unit) end
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not c then return FALLBACK end
    local kept = colours[class]
    if not kept then kept = { c.r, c.g, c.b }; colours[class] = kept end
    return kept
end

-- the first letter, whole even when it is not a plain A to Z one
local function Initial(name)
    return name:match("^[\1-\127\194-\244][\128-\191]*") or "?"
end

function Party.Sources()
    local out = {}
    local hbd = ns.api.hbd
    if not (hbd and UnitExists) then return out end
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists(unit) and not (UnitIsUnit and UnitIsUnit(unit, "player")) then
            local x, y, inst = hbd:GetUnitWorldPosition(unit)
            local name = UnitName(unit)
            if x and name then
                out[#out + 1] = { inst, x, y, Colour(unit), Initial(name), nil, { who = "In my group", name = name } }
            end
        end
    end
    return out
end
