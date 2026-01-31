local api = require("api")

local treasure_track = {
    name = "Treasure Track",
    author = "Wagasez",
    version = "1.0",
    desc = "Labels treasure maps with known location names"
}

local settings = nil
local settingsWindow = nil
local settingsRows = {}
local slotOverlays = {}
local scanTimer = 0
local SCAN_INTERVAL = 10000

local updateMapLabels
local refreshSettingsWindow
local keyToDisplay

local function coordsToKey(info)
    if not info.latitudeDir or not info.longitudeDir then
        return nil
    end
    return string.format("%s_%d_%d_%d_%s_%d_%d_%d",
        info.latitudeDir,
        info.latitudeDeg or 0,
        info.latitudeMin or 0,
        info.latitudeSec or 0,
        info.longitudeDir,
        info.longitudeDeg or 0,
        info.longitudeMin or 0,
        info.longitudeSec or 0)
end

local function coordsToDisplay(info)
    if not info.latitudeDir or not info.longitudeDir then
        return "Unknown"
    end
    return string.format("%s %d' %d\" %d / %s %d' %d\" %d",
        info.latitudeDir,
        info.latitudeDeg or 0,
        info.latitudeMin or 0,
        info.latitudeSec or 0,
        info.longitudeDir,
        info.longitudeDeg or 0,
        info.longitudeMin or 0,
        info.longitudeSec or 0)
end

local function showLabelInputDialog(coordKey, coordDisplay)
    local popup = api.Interface:CreateEmptyWindow("treasureMapLabelPopup", "UIParent")
    popup:AddAnchor("CENTER", "UIParent", 0, 0)
    popup:SetExtent(320, 190)

    popup.bg = popup:CreateNinePartDrawable("ui/common/tab_list.dds", "background")
    popup.bg:SetTextureInfo("bg_quest")
    popup.bg:SetColor(0, 0, 0, 0.9)
    popup.bg:AddAnchor("TOPLEFT", popup, 0, 0)
    popup.bg:AddAnchor("BOTTOMRIGHT", popup, 0, 0)

    local titleLabel = popup:CreateChildWidget("label", "titleLabel", 0, true)
    titleLabel:SetExtent(280, 24)
    titleLabel:SetText("Label New Treasure Map")
    titleLabel.style:SetFontSize(FONT_SIZE.LARGE)
    titleLabel.style:SetAlign(ALIGN.CENTER)
    ApplyTextColor(titleLabel, FONT_COLOR.WHITE)
    titleLabel:AddAnchor("TOP", popup, 0, 20)

    local coordLabel = popup:CreateChildWidget("label", "coordLabel", 0, true)
    coordLabel:SetExtent(280, 20)
    coordLabel:SetText(coordDisplay)
    coordLabel.style:SetAlign(ALIGN.CENTER)
    ApplyTextColor(coordLabel, FONT_COLOR.SOFT_BROWN)
    coordLabel:AddAnchor("TOP", titleLabel, "BOTTOM", 0, 12)

    local textEdit = W_CTRL.CreateEdit("nameEdit", popup)
    textEdit:SetExtent(220, 30)
    textEdit:AddAnchor("TOP", coordLabel, "BOTTOM", 0, 18)

    local saveBtn = popup:CreateChildWidget("button", "saveBtn", 0, true)
    ApplyButtonSkin(saveBtn, BUTTON_BASIC.DEFAULT)
    saveBtn:SetText("Save")
    saveBtn:SetExtent(80, 30)
    saveBtn:AddAnchor("BOTTOMLEFT", popup, 50, -18)

    local cancelBtn = popup:CreateChildWidget("button", "cancelBtn", 0, true)
    ApplyButtonSkin(cancelBtn, BUTTON_BASIC.DEFAULT)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetExtent(80, 30)
    cancelBtn:AddAnchor("BOTTOMRIGHT", popup, -50, -18)

    function saveBtn:OnClick()
        local name = textEdit:GetText()
        if name and name ~= "" then
            settings.savedMaps[coordKey] = name
            api.SaveSettings()
            api.Log:Info("[Treasure Track] Saved: " .. coordKey .. " = " .. name)
            updateMapLabels()
        end
        popup:Show(false)
        api.Interface:Free(popup)
    end
    saveBtn:SetHandler("OnClick", saveBtn.OnClick)

    function cancelBtn:OnClick()
        popup:Show(false)
        api.Interface:Free(popup)
    end
    cancelBtn:SetHandler("OnClick", cancelBtn.OnClick)

    popup:Show(true)
end

local function showRenameDialog(coordKey, currentName)
    local popup = api.Interface:CreateEmptyWindow("treasureMapRenamePopup", "UIParent")
    popup:AddAnchor("CENTER", "UIParent", 0, 0)
    popup:SetExtent(320, 190)

    popup.bg = popup:CreateNinePartDrawable("ui/common/tab_list.dds", "background")
    popup.bg:SetTextureInfo("bg_quest")
    popup.bg:SetColor(0, 0, 0, 0.9)
    popup.bg:AddAnchor("TOPLEFT", popup, 0, 0)
    popup.bg:AddAnchor("BOTTOMRIGHT", popup, 0, 0)

    local titleLabel = popup:CreateChildWidget("label", "titleLabel", 0, true)
    titleLabel:SetExtent(280, 24)
    titleLabel:SetText("Rename Location")
    titleLabel.style:SetFontSize(FONT_SIZE.LARGE)
    titleLabel.style:SetAlign(ALIGN.CENTER)
    ApplyTextColor(titleLabel, FONT_COLOR.WHITE)
    titleLabel:AddAnchor("TOP", popup, 0, 20)

    local coordLabel = popup:CreateChildWidget("label", "coordLabel", 0, true)
    coordLabel:SetExtent(280, 20)
    coordLabel:SetText(keyToDisplay(coordKey))
    coordLabel.style:SetAlign(ALIGN.CENTER)
    ApplyTextColor(coordLabel, FONT_COLOR.SOFT_BROWN)
    coordLabel:AddAnchor("TOP", titleLabel, "BOTTOM", 0, 12)

    local textEdit = W_CTRL.CreateEdit("renameEdit", popup)
    textEdit:SetExtent(220, 30)
    textEdit:AddAnchor("TOP", coordLabel, "BOTTOM", 0, 18)
    textEdit:SetText(currentName)

    local saveBtn = popup:CreateChildWidget("button", "saveBtn", 0, true)
    ApplyButtonSkin(saveBtn, BUTTON_BASIC.DEFAULT)
    saveBtn:SetText("Save")
    saveBtn:SetExtent(80, 30)
    saveBtn:AddAnchor("BOTTOMLEFT", popup, 50, -18)

    local cancelBtn = popup:CreateChildWidget("button", "cancelBtn", 0, true)
    ApplyButtonSkin(cancelBtn, BUTTON_BASIC.DEFAULT)
    cancelBtn:SetText("Cancel")
    cancelBtn:SetExtent(80, 30)
    cancelBtn:AddAnchor("BOTTOMRIGHT", popup, -50, -18)

    function saveBtn:OnClick()
        local name = textEdit:GetText()
        if name and name ~= "" then
            settings.savedMaps[coordKey] = name
            api.SaveSettings()
            api.Log:Info("[Treasure Track] Renamed: " .. coordKey .. " = " .. name)
            updateMapLabels()
            refreshSettingsWindow()
        end
        popup:Show(false)
        api.Interface:Free(popup)
    end
    saveBtn:SetHandler("OnClick", saveBtn.OnClick)

    function cancelBtn:OnClick()
        popup:Show(false)
        api.Interface:Free(popup)
    end
    cancelBtn:SetHandler("OnClick", cancelBtn.OnClick)

    popup:Show(true)
end

local function scanBagForMaps()
    local bagFrame = ADDON:GetContent(UIC.BAG)
    if not bagFrame or not bagFrame.slots or not bagFrame.slots.btns then
        return {}
    end

    local detectedMaps = {}

    for slotIndex, btn in pairs(bagFrame.slots.btns) do
        local info = btn:GetInfo()
        if info and info.name == "Treasure Map with Coordinates" then
            local coordKey = coordsToKey(info)
            if coordKey then
                local locationName = settings.savedMaps[coordKey]
                table.insert(detectedMaps, {
                    slot = slotIndex,
                    coordKey = coordKey,
                    coordDisplay = coordsToDisplay(info),
                    locationName = locationName
                })
            end
        end
    end

    return detectedMaps
end

local function hideAllOverlays()
    for slotIndex, overlay in pairs(slotOverlays) do
        if overlay then
            overlay:Show(false)
        end
    end
end

local function updateSlotOverlay(slotBtn, slotIndex, locationName, coordKey, coordDisplay)
    if not slotOverlays[slotIndex] then
        local overlay = slotBtn:CreateChildWidget("button", "tmOverlay_" .. slotIndex, 0, true)
        overlay:SetExtent(slotBtn:GetWidth(), 14)
        overlay:AddAnchor("BOTTOM", slotBtn, 0, -2)
        overlay.style:SetFontSize(10)
        overlay.style:SetAlign(ALIGN.CENTER)
        overlay.style:SetShadow(true)

        overlay.bg = overlay:CreateColorDrawable(0, 0, 0, 0.7, "background")
        overlay.bg:AddAnchor("TOPLEFT", overlay, 0, 0)
        overlay.bg:AddAnchor("BOTTOMRIGHT", overlay, 0, 0)

        slotOverlays[slotIndex] = overlay
    end

    local overlay = slotOverlays[slotIndex]

    if locationName then
        local displayName = locationName
        if #displayName > 8 then
            displayName = string.sub(displayName, 1, 7) .. "."
        end
        overlay:SetText(displayName)
        overlay.style:SetColor(0.3, 1, 0.3, 1)
        overlay.bg:SetColor(0, 0.3, 0, 0.7)
        overlay:Clickable(false)
    else
        overlay:SetText("NEW")
        overlay.style:SetColor(1, 1, 0, 1)
        overlay.bg:SetColor(0.4, 0.3, 0, 0.7)
        overlay:Clickable(true)

        overlay.coordKey = coordKey
        overlay.coordDisplay = coordDisplay

        function overlay:OnClick()
            showLabelInputDialog(self.coordKey, self.coordDisplay)
        end
        overlay:SetHandler("OnClick", overlay.OnClick)
    end

    overlay:Show(true)
end

updateMapLabels = function()
    local bagFrame = ADDON:GetContent(UIC.BAG)
    if not bagFrame or not bagFrame:IsVisible() then
        hideAllOverlays()
        return
    end

    local detectedMaps = scanBagForMaps()
    local activeSlots = {}

    if bagFrame.slots and bagFrame.slots.btns then
        for _, mapData in ipairs(detectedMaps) do
            local slotBtn = bagFrame.slots.btns[mapData.slot]
            if slotBtn then
                activeSlots[mapData.slot] = true
                updateSlotOverlay(slotBtn, mapData.slot, mapData.locationName, mapData.coordKey, mapData.coordDisplay)
            end
        end
    end

    for slotIndex, overlay in pairs(slotOverlays) do
        if not activeSlots[slotIndex] then
            overlay:Show(false)
        end
    end
end

keyToDisplay = function(coordKey)
    local parts = {}
    for part in string.gmatch(coordKey, "[^_]+") do
        table.insert(parts, part)
    end
    if #parts == 8 then
        return string.format("%s %s' %s\" %s / %s %s' %s\" %s",
            parts[1], parts[2], parts[3], parts[4],
            parts[5], parts[6], parts[7], parts[8])
    end
    return coordKey
end

local function clearSettingsRows()
    for _, row in ipairs(settingsRows) do
        if row then
            row:Show(false)
            api.Interface:Free(row)
        end
    end
    settingsRows = {}
end

local scrollOffset = 0
local MAX_VISIBLE_ROWS = 5

refreshSettingsWindow = function()
    if not settingsWindow then return end

    clearSettingsRows()

    local yOffset = 60
    local ROW_HEIGHT = 70
    local WINDOW_WIDTH = 600
    local WINDOW_HEIGHT = 450
    local MARGIN_LEFT = 50
    local MARGIN_RIGHT = 50
    local count = 0

    local entries = {}
    for coordKey, locationName in pairs(settings.savedMaps) do
        table.insert(entries, { key = coordKey, name = locationName })
    end

    table.sort(entries, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)

    local visibleCount = 0
    for i, entry in ipairs(entries) do
        if i > scrollOffset and visibleCount < MAX_VISIBLE_ROWS then
            visibleCount = visibleCount + 1
            count = count + 1

            local nameLabel = api.Interface:CreateWidget("label", "tmNameLabel_" .. count, settingsWindow)
            nameLabel:SetExtent(WINDOW_WIDTH - MARGIN_LEFT - MARGIN_RIGHT - 60, 26)
            nameLabel:AddAnchor("TOPLEFT", settingsWindow, MARGIN_LEFT, yOffset)
            nameLabel:SetText(entry.name)
            nameLabel.style:SetFontSize(FONT_SIZE.LARGE)
            nameLabel.style:SetAlign(ALIGN.LEFT)
            nameLabel.style:SetColor(0.1, 0.1, 0.1, 1)

            local coordLabel = api.Interface:CreateWidget("label", "tmCoordLabel_" .. count, settingsWindow)
            coordLabel:SetExtent(WINDOW_WIDTH - MARGIN_LEFT - MARGIN_RIGHT - 60, 22)
            coordLabel:AddAnchor("TOPLEFT", settingsWindow, MARGIN_LEFT, yOffset + 30)
            coordLabel:SetText(keyToDisplay(entry.key))
            coordLabel.style:SetFontSize(FONT_SIZE.MIDDLE)
            coordLabel.style:SetAlign(ALIGN.LEFT)
            coordLabel.style:SetColor(0.4, 0.3, 0.2, 1)

            local deleteBtn = api.Interface:CreateWidget("button", "tmDeleteBtn_" .. count, settingsWindow)
            deleteBtn:SetExtent(35, 28)
            deleteBtn:AddAnchor("TOPRIGHT", settingsWindow, -MARGIN_RIGHT, yOffset + 18)
            deleteBtn:SetText("X")
            ApplyButtonSkin(deleteBtn, BUTTON_BASIC.DEFAULT)

            local editBtn = api.Interface:CreateWidget("button", "tmEditBtn_" .. count, settingsWindow)
            editBtn:SetExtent(55, 28)
            editBtn:AddAnchor("RIGHT", deleteBtn, "LEFT", -8, 0)
            editBtn:SetText("Edit")
            ApplyButtonSkin(editBtn, BUTTON_BASIC.DEFAULT)

            local keyToEdit = entry.key
            local currentName = entry.name
            function editBtn:OnClick()
                showRenameDialog(keyToEdit, currentName)
            end
            editBtn:SetHandler("OnClick", editBtn.OnClick)

            local keyToDelete = entry.key
            function deleteBtn:OnClick()
                settings.savedMaps[keyToDelete] = nil
                api.SaveSettings()
                api.Log:Info("[Treasure Track] Deleted: " .. keyToDelete)
                refreshSettingsWindow()
            end
            deleteBtn:SetHandler("OnClick", deleteBtn.OnClick)

            table.insert(settingsRows, nameLabel)
            table.insert(settingsRows, coordLabel)
            table.insert(settingsRows, editBtn)
            table.insert(settingsRows, deleteBtn)
            yOffset = yOffset + ROW_HEIGHT
        end
    end

    local totalEntries = #entries

    if totalEntries == 0 then
        local emptyLabel = api.Interface:CreateWidget("label", "tmEmptyLabel", settingsWindow)
        emptyLabel:SetExtent(WINDOW_WIDTH - MARGIN_LEFT - MARGIN_RIGHT, 26)
        emptyLabel:AddAnchor("TOPLEFT", settingsWindow, MARGIN_LEFT, yOffset)
        emptyLabel:SetText("No saved locations yet")
        emptyLabel.style:SetFontSize(FONT_SIZE.LARGE)
        emptyLabel.style:SetAlign(ALIGN.LEFT)
        emptyLabel.style:SetColor(0.4, 0.3, 0.2, 1)
        table.insert(settingsRows, emptyLabel)
    end

    if totalEntries > MAX_VISIBLE_ROWS then
        local scrollUpBtn = api.Interface:CreateWidget("button", "tmScrollUp", settingsWindow)
        scrollUpBtn:SetExtent(100, 35)
        scrollUpBtn:AddAnchor("BOTTOMLEFT", settingsWindow, MARGIN_LEFT, -15)
        scrollUpBtn:SetText("Up")
        ApplyButtonSkin(scrollUpBtn, BUTTON_BASIC.DEFAULT)
        if scrollOffset <= 0 then
            scrollUpBtn:Enable(false)
        end
        function scrollUpBtn:OnClick()
            scrollOffset = math.max(0, scrollOffset - MAX_VISIBLE_ROWS)
            refreshSettingsWindow()
        end
        scrollUpBtn:SetHandler("OnClick", scrollUpBtn.OnClick)
        table.insert(settingsRows, scrollUpBtn)

        local scrollDownBtn = api.Interface:CreateWidget("button", "tmScrollDown", settingsWindow)
        scrollDownBtn:SetExtent(100, 35)
        scrollDownBtn:AddAnchor("BOTTOMRIGHT", settingsWindow, -MARGIN_RIGHT, -15)
        scrollDownBtn:SetText("Down")
        ApplyButtonSkin(scrollDownBtn, BUTTON_BASIC.DEFAULT)
        if scrollOffset >= totalEntries - MAX_VISIBLE_ROWS then
            scrollDownBtn:Enable(false)
        end
        function scrollDownBtn:OnClick()
            scrollOffset = math.min(totalEntries - MAX_VISIBLE_ROWS, scrollOffset + MAX_VISIBLE_ROWS)
            refreshSettingsWindow()
        end
        scrollDownBtn:SetHandler("OnClick", scrollDownBtn.OnClick)
        table.insert(settingsRows, scrollDownBtn)

        local pageLabel = api.Interface:CreateWidget("label", "tmPageLabel", settingsWindow)
        pageLabel:SetExtent(200, 24)
        pageLabel:AddAnchor("BOTTOM", settingsWindow, 0, -20)
        pageLabel:SetText(string.format("Showing %d-%d of %d",
            scrollOffset + 1,
            math.min(scrollOffset + MAX_VISIBLE_ROWS, totalEntries),
            totalEntries))
        pageLabel.style:SetFontSize(FONT_SIZE.MIDDLE)
        pageLabel.style:SetAlign(ALIGN.CENTER)
        pageLabel.style:SetColor(0.3, 0.3, 0.3, 1)
        table.insert(settingsRows, pageLabel)
    end

    settingsWindow:SetExtent(WINDOW_WIDTH, WINDOW_HEIGHT)
end

local function createSettingsWindow()
    settingsWindow = api.Interface:CreateWindow("treasureTrackSettings", "Saved Locations", 600, 450)
    settingsWindow:AddAnchor("CENTER", "UIParent", 0, 0)
    settingsWindow:Show(false)
end

local function showSettingsWindow()
    if not settingsWindow then return end
    refreshSettingsWindow()
    settingsWindow:Show(true)
end

local function OnUpdate(dt)
    scanTimer = scanTimer + dt
    if scanTimer < SCAN_INTERVAL then return end
    scanTimer = 0

    local bagFrame = ADDON:GetContent(UIC.BAG)
    if not bagFrame or not bagFrame:IsVisible() then
        hideAllOverlays()
        return
    end

    updateMapLabels()
end

local function OnLoad()
    settings = api.GetSettings("treasure_track")
    if settings.savedMaps == nil then
        settings.savedMaps = {
            ["S_3_33_39_W_0_51_42"] = "Marcala",
            ["S_19_16_33_E_1_24_5"] = "Falcorth",
            ["S_3_35_46_W_0_25_49"] = "Calmlands",
        }
    end
    api.SaveSettings()

    createSettingsWindow()

    api.On("UPDATE", OnUpdate)

    api.Log:Info("[" .. treasure_track.name .. "] v" .. treasure_track.version .. " by " .. treasure_track.author)
end

local function OnUnload()
    hideAllOverlays()
    slotOverlays = {}
    clearSettingsRows()

    if settingsWindow ~= nil then
        settingsWindow:Show(false)
        api.Interface:Free(settingsWindow)
        settingsWindow = nil
    end

    scanTimer = 0
    scrollOffset = 0

    api.SaveSettings()
end

local function OnSettingToggle()
    showSettingsWindow()
end

treasure_track.OnLoad = OnLoad
treasure_track.OnUnload = OnUnload
treasure_track.OnSettingToggle = OnSettingToggle

return treasure_track
