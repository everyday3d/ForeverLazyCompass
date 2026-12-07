-- The settings page, under the game's own Options, AddOns.
local ADDON, ns = ...
local addon = ns.addon

local panel = CreateFrame("Frame", "ForeverLazyCompass_Options", UIParent)
panel.name = "ForeverLazy Compass"
panel:Hide()

local LEFT = {
    { "On the bar" },
    { "compassBar", "Show the compass" },
    { "showQuests", "My quests: targets and hand-ins" },
    { "showPins", "My map pins (Alt + click the world map)" },
    { "showParty", "My group" },
    { "showBody", "My body when I am a ghost" },
    { "How it looks" },
    { "compassDirections", "Directions N, E, S and W" },
    { "compassDistance", "Distance under each marker" },
    { "compassIcons", "Quest icons instead of blocks" },
    { "compassText", "Next stop in words under the bar" },
    { "compassPill", "Soft pill look (rounded, pointer)" },
    { "compassArrive", "Flash and ding at pins and guard spots" },
    { "compassGlow", "Glow when closing in" },
    { "compassLocked", "Lock it (untick to drag it)" },
}
local RIGHT = {
    { "Hide the compass" },
    { "compassHideCombat", "In combat" },
    { "compassHideResting", "In cities and inns (resting)" },
    { "compassHideTaxi", "On a flight path" },
    { "compassHideInstance", "Inside a dungeon or raid" },
    { "Riding" },
    { "autoCarrot", "Wear my riding set while riding" },
    { "mountTrinketTwo", "... and a second one in my other slot" },
    { "Questie" },
    { "useQuestie", "Use Questie's quest data" },
    { "questieButtons", "Questie's TomTom buttons make a pin" },
}

local boxes, built = {}, false

local function Changed(key)
    if key == "useQuestie" and addon.Quests then addon.Quests.Reset() end
    if key == "questieButtons" and addon.Questie then addon.Questie.Buttons() end
    addon.RefreshOptions()
end

local function Column(rows, x)
    local y = -50
    for _, row in ipairs(rows) do
        if not row[2] then
            local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
            fs:SetPoint("TOPLEFT", x, y - 6)
            fs:SetText(row[1])
            y = y - 28
        else
            local key = row[1]
            local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
            box:SetPoint("TOPLEFT", x, y)
            box:SetSize(24, 24)
            local fs = box:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            fs:SetPoint("LEFT", box, "RIGHT", 2, 0)
            fs:SetText(row[2])
            box:SetScript("OnClick", function(self)
                addon.GetDB()[key] = self:GetChecked() and true or false
                Changed(key)
            end)
            boxes[key] = box
            y = y - 26
        end
    end
    return y
end

local function Button(text, x, y, width, fn)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT", x, y)
    b:SetSize(width, 22)
    b:SetText(text)
    b:SetScript("OnClick", fn)
    return b
end

function addon.OptionsRefresh()
    local db = addon.GetDB()
    if not (built and db) then return end
    for key, box in pairs(boxes) do box:SetChecked(db[key] == true) end
    if panel.size then panel.size:SetText(string.format("Size: %.1f", db.compassScale or 1)) end
    if panel.skin then panel.skin:SetText("Skin: " .. addon.CompassSkinName()) end
    if panel.trinket then panel.trinket:SetText("Mount trinket: " .. addon.MountTrinketName()) end
    if panel.trinket2 then panel.trinket2:SetText("Second: " .. addon.MountTrinketNameTwo()) end
    if panel.units then panel.units:SetText("Distances in " .. (db.units == "m" and "metres" or db.units == "steps" and "steps" or "yards")) end
end

local function Build()
    if built then return end
    built = true
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ForeverLazy Compass")
    local y = Column(LEFT, 16)
    local right = Column(RIGHT, 330)
    panel.trinket = Button("Mount trinket", 330, right - 8, 260, function() addon.MountTrinketMenu(addon.OptionsRefresh) end)
    right = right - 30
    panel.trinket2 = Button("Second mount trinket", 330, right - 8, 260, function() addon.MountTrinketMenuTwo(addon.OptionsRefresh) end)
    right = right - 30
    Button("Riding set: every slot", 330, right - 8, 260, function() addon.RideWindow() end)
    right = right - 30
    panel.size = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.size:SetPoint("TOPLEFT", 20, y - 12)
    local function Size(delta)
        local db = addon.GetDB()
        db.compassScale = math.max(0.6, math.min(2, math.floor(((db.compassScale or 1) + delta) * 10 + 0.5) / 10))
        addon.RefreshOptions()
    end
    Button("Smaller", 110, y - 8, 80, function() Size(-0.1) end)
    Button("Bigger", 196, y - 8, 80, function() Size(0.1) end)

    panel.units = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.units:SetPoint("TOPLEFT", 20, y - 44)
    Button("Change", 196, y - 40, 80, function()
        local db = addon.GetDB()
        db.units = db.units == "yd" and "m" or db.units == "m" and "steps" or "yd"
        addon.RefreshOptions()
    end)

    panel.skin = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.skin:SetPoint("TOPLEFT", 20, y - 76)
    Button("Change", 196, y - 72, 80, function()
        addon.CompassNextSkin()
        addon.RefreshOptions()
    end)

    Button("Put the bar back at the top", 16, y - 108, 200, function()
        addon.GetDB().pos.compass = nil
        addon.ApplyLayout()
    end)
    Button("Remove all my pins", 330, right - 12, 160, function() addon.Pins.Clear(); addon.Print("all pins removed.") end)
    if addon.UpdateRow then addon.UpdateRow(panel, 16, y - 150, 440) end
end

panel:SetScript("OnShow", function() Build(); addon.OptionsRefresh() end)

local category
if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, "ForeverLazy Compass")
    Settings.RegisterAddOnCategory(category)
elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
end

function addon.OpenOptions()
    if category and Settings.OpenToCategory then Settings.OpenToCategory(category:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then InterfaceOptionsFrame_OpenToCategory(panel) end
end
