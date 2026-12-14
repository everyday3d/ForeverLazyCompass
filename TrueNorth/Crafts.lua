-- /fc crafts (and /lazy crafts when Forever Lazy is not installed): a small window with my trade skill levels.
-- Forever Lazy has the same window; this is the Compass's own copy so the command works on its own.
local ADDON, ns = ...
local addon = ns.addon

local TRADE_IDS = { [171] = true, [164] = true, [333] = true, [202] = true, [182] = true, [165] = true, [186] = true,
                    [393] = true, [197] = true, [755] = true, [773] = true, [185] = true, [129] = true, [356] = true }
local TRADE_NAMES = {}
for name in ("alchemy,blacksmithing,enchanting,engineering,herbalism,leatherworking,mining,skinning,tailoring," ..
             "jewelcrafting,inscription,cooking,first aid,fishing"):gmatch("[^,]+") do TRADE_NAMES[name] = true end

-- { { name, rank, max }, ... } in the order of the skill window
function addon.TradeSkills()
    local out, at = {}, {}
    -- the game's list can name a skill more than once (under two headers): once each, with the highest numbers
    local function Add(name, rank, max, id)
        if not (name and (TRADE_IDS[id or 0] or TRADE_NAMES[name:lower()])) then return end
        local s = at[name:lower()]
        if not s then
            s = { name = name, rank = 0, max = 0 }
            at[name:lower()] = s
            out[#out + 1] = s
        end
        s.rank, s.max = math.max(s.rank, rank or 0), math.max(s.max, max or 0)
    end
    local S = C_SkillInfo
    if S and S.GetNumSkillLines and S.GetSkillLineInfo then
        -- lines under a closed header are not listed: open them, from the bottom up
        if S.ExpandSkillHeader then
            for i = S.GetNumSkillLines(), 1, -1 do
                local line = S.GetSkillLineInfo(i)
                if line and line.isHeader and line.isCollapsed then pcall(S.ExpandSkillHeader, i) end
            end
        end
        for i = 1, S.GetNumSkillLines() do
            local line = S.GetSkillLineInfo(i)
            if line and not line.isHeader then Add(line.name, line.rank or line.skillRank, line.maxRank or line.skillMaxRank, line.skillID) end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
            if not header then Add(name, rank, max) end
        end
    end
    return out
end

local win, filling
local function Fill()
    if filling then return end          -- opening a closed header says the skills changed
    filling = true
    local ok, list = pcall(addon.TradeSkills)
    filling = false
    list = ok and list or {}
    for i, s in ipairs(list) do
        local bar = win.bars[i]
        if not bar then
            bar = CreateFrame("StatusBar", nil, win)
            bar:SetSize(260, 18)
            bar:SetPoint("TOP", 0, -38 - (i - 1) * 22)
            bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
            bar:SetStatusBarColor(0.2, 0.55, 0.25)
            local back = bar:CreateTexture(nil, "BACKGROUND")
            back:SetAllPoints()
            back:SetColorTexture(0, 0, 0, 0.55)
            bar.name = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            bar.name:SetPoint("LEFT", 6, 0)
            bar.value = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            bar.value:SetPoint("RIGHT", -6, 0)
            win.bars[i] = bar
        end
        bar:SetMinMaxValues(0, math.max(1, s.max))
        bar:SetValue(s.rank)
        bar.name:SetText(s.name)
        bar.value:SetText(s.rank .. " / " .. s.max)
        bar:Show()
    end
    for i = #list + 1, #win.bars do win.bars[i]:Hide() end
    win.none:SetShown(#list == 0)
    win:SetHeight(48 + math.max(1, #list) * 22)
end

local function Build()
    local name = "ForeverLazyCompass_TradeSkills"
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(284, 100)
    f:SetPoint("CENTER", 0, 80)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.04, 0.04, 0.06, 0.94)
    end
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -12)
    title:SetText("Trade skills")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    f.none = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.none:SetPoint("TOP", 0, -40)
    f.none:SetText("no trade skills learned yet")
    f.bars = {}
    pcall(f.RegisterEvent, f, "SKILL_LINES_CHANGED")
    f:SetScript("OnEvent", function() if f:IsShown() then Fill() end end)
    -- Escape closes it (added without tainting the game's own list)
    if UISpecialFrames then
        local sc = securecallfunction or function(fn, ...) return fn(...) end
        if _G[name] then sc(rawset, _G, name, _G[name]) end
        sc(table.insert, UISpecialFrames, name)
    end
    f:Hide()
    return f
end

function addon.ToggleTradeSkills()
    win = win or Build()
    if win:IsShown() then win:Hide(); return end
    Fill()
    win:Show()
end

-- /lazy crafts: only when Forever Lazy is not installed (it has /lazy itself, and the same window)
local function ForeverLazyIsThere()
    local me = UnitName and UnitName("player")
    local ok, v
    if C_AddOns and C_AddOns.GetAddOnEnableState then
        ok, v = pcall(C_AddOns.GetAddOnEnableState, "ForeverLazy", me)
    elseif GetAddOnEnableState then
        ok, v = pcall(GetAddOnEnableState, me, "ForeverLazy")
    end
    if ok and type(v) == "number" and v > 0 then return true end
    return _G.ForeverLazy ~= nil or _G.SLASH_FOREVERLAZY3 ~= nil
end

if not ForeverLazyIsThere() and SlashCmdList then
    SLASH_FOREVERLAZYCOMPASSLAZY1 = "/lazy"
    SlashCmdList["FOREVERLAZYCOMPASSLAZY"] = function(msg)
        local word = ((msg or ""):lower():match("^%s*(%S+)")) or ""
        if word == "crafts" then
            addon.ToggleTradeSkills()
        else
            addon.Print("/lazy crafts shows your trade skills. The compass is /fc (try /fc help)")
        end
    end
end
