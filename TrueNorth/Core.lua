-- ForeverLazyCompass: what the other files stand on (settings, printing, a right-click menu).
-- CompassExtras.lua, CompassBar.lua and Data.lua are shared with Forever Lazy and expect ns.addon, ns.L and ns.api.
local ADDON, ns = ...

local addon = {}
ns.addon = addon
ns.L = function(s) return s end
ns.api = { hbd = LibStub and LibStub("HereBeDragons-2.0", true), pins = LibStub and LibStub("HereBeDragons-Pins-2.0", true) }

local DEFAULTS = {
    compassBar = true,
    compassDirections = true, compassDistance = true, compassIcons = true, compassText = false, compassPill = true, compassArrive = true, compassGlow = true,
    compassScale = 1, compassLocked = false,
    autoCarrot = true,
    compassHideCombat = false, compassHideResting = false, compassHideTaxi = false, compassHideInstance = true,
    showQuests = true, showPins = true, showParty = true, showBody = true,
    useQuestie = true, questieButtons = true,
    units = "yd",
    compassSplit = true,            -- (shared code: there are no older arrow settings to take over)
}
addon.DEFAULTS = DEFAULTS

-- Settings and pins from when this add-on was ForeverLazy Compass: once. The stand-in in the old folder loads them, after
-- this add-on has loaded, so they are written over the fresh ones in the same table
function addon.TakeOld()
    local db, old = TrueNorthDB, ForeverLazyCompassDB
    if not db or db.moved or type(old) ~= "table" then return end
    if old ~= db then for k, v in pairs(old) do db[k] = v end end
    db.moved = true
end

function addon.InitDB()
    TrueNorthDB = TrueNorthDB or {}
    addon.TakeOld()
    local db = TrueNorthDB
    for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
    db.pos = db.pos or {}
    db.pins = db.pins or {}
    addon.db = db
    return db
end

function addon.GetDB() return addon.db end

function addon.Print(msg)
    local line = "|cff6bd16bTrueNorth:|r " .. tostring(msg)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(line) else print(line) end
end

--------------------------------------------------------------------------------
-- A small menu: { { text =, fn = }, ... }. A click does the thing and closes it; so does Escape.
--------------------------------------------------------------------------------
local menu
function addon.ShowMenu(items, title)
    if not menu then
        menu = CreateFrame("Frame", "ForeverLazyCompass_Menu", UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        local bg = menu:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.05, 0.08, 0.95)
        menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        menu.title:SetPoint("TOPLEFT", 10, -8)
        menu.buttons = {}
        if UISpecialFrames then table.insert(UISpecialFrames, "ForeverLazyCompass_Menu") end
    end
    menu.title:SetText(title or "TrueNorth")
    local list = {}
    for _, it in ipairs(items) do list[#list + 1] = it end
    list[#list + 1] = { text = "Close", fn = function() end }
    for i, it in ipairs(list) do
        local b = menu.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetSize(240, 18)
            b:SetPoint("TOPLEFT", 10, -10 - i * 18)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", 0, 0)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.1)
            menu.buttons[i] = b
        end
        b.text:SetText(it.text)
        b:SetScript("OnClick", function() menu:Hide(); it.fn() end)
        b:Show()
    end
    for i = #list + 1, #menu.buttons do menu.buttons[i]:Hide() end
    menu:SetSize(260, 36 + #list * 18)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - 8, y / scale + 8)
    menu:Show()
end
