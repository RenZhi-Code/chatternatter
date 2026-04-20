local addonName, ChatterNatter = ...

local Customizer = {}
ChatterNatter.AltNamesCustomizer = Customizer

local altRows = {}
local scrollChild
local emptyStateText = nil

local function DebugPrint(...)
    if ChatterNatter and ChatterNatter.GetSetting and ChatterNatter:GetSetting("debug") then
        print("|cff00ff00ChatterNatter Debug:|r", ...)
    end
end

function Customizer:InitializeDatabase()
    if not ChatterNatterDB.customAltMappings then
        ChatterNatterDB.customAltMappings = {}
    end
end

--- Create a row for an alt mapping
local function CreateAltRow(parent, altName, yOffset, onUpdate, onDelete)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(30)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOffset)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, yOffset)

    local mainName = ChatterNatterDB.customAltMappings[altName]
    if not mainName then return row end

    -- Alt name label
    local altLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    altLabel:SetPoint("LEFT", row, "LEFT", 0, 0)
    altLabel:SetText(altName)
    altLabel:SetWidth(150)
    altLabel:SetJustifyH("LEFT")

    -- Arrow
    local arrow = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    arrow:SetPoint("LEFT", altLabel, "RIGHT", 10, 0)
    arrow:SetText("->")

    -- Main name label
    local mainLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    mainLabel:SetPoint("LEFT", arrow, "RIGHT", 10, 0)
    mainLabel:SetText("|cff00ff00" .. mainName .. "|r")
    mainLabel:SetWidth(150)
    mainLabel:SetJustifyH("LEFT")

    -- Edit main name button
    local editBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    editBtn:SetPoint("LEFT", mainLabel, "RIGHT", 10, 0)
    editBtn:SetSize(60, 22)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(editBtn)
    end
    local editBtnText = editBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    editBtnText:SetPoint("CENTER")
    editBtnText:SetText("Edit")
    editBtn:SetScript("OnClick", function()
        -- Create edit popup
        StaticPopupDialogs["CHATTERNATTER_EDIT_ALT"] = {
            text = "Edit main name for |cffffcc00" .. altName .. "|r:",
            button1 = "Save",
            button2 = "Cancel",
            hasEditBox = true,
            editBoxWidth = 200,
            OnShow = function(self)
                -- Edit box might not be ready immediately, use a small delay
                C_Timer.After(0.01, function()
                    local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
                    if editBox then
                        editBox:SetText(mainName)
                        editBox:HighlightText()
                    end
                end)
            end,
            OnAccept = function(self)
                local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
                if editBox then
                    local newMain = editBox:GetText()
                    if newMain and newMain ~= "" then
                        ChatterNatterDB.customAltMappings[altName] = newMain
                        mainLabel:SetText("|cff00ff00" .. newMain .. "|r")
                        if onUpdate then onUpdate() end
                    end
                end
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            preferredIndex = 3,
        }
        StaticPopup_Show("CHATTERNATTER_EDIT_ALT")
    end)

    -- Delete button
    local deleteBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    deleteBtn:SetPoint("LEFT", editBtn, "RIGHT", 5, 0)
    deleteBtn:SetSize(60, 22)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(deleteBtn)
    end
    local deleteBtnText = deleteBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    deleteBtnText:SetPoint("CENTER")
    deleteBtnText:SetText("Delete")
    deleteBtn:SetScript("OnClick", function()
        if onDelete then onDelete(altName) end
    end)

    return row
end

-- Flag to prevent multiple simultaneous rebuilds
local isRebuilding = false
local rebuildTimer = nil

--- Rebuild alt list - shows both custom and guild-scanned mappings
local function RebuildAltList(frame, onUpdate)
    -- Prevent multiple simultaneous rebuilds
    if isRebuilding then
        return
    end
    isRebuilding = true
    
    -- Clear any pending rebuild timer
    if rebuildTimer then
        rebuildTimer:Cancel()
        rebuildTimer = nil
    end
    -- Clear existing rows - but don't set parent to nil if scrollChild exists
    for _, row in ipairs(altRows) do
        if row then
            row:Hide()
            -- Only clear parent if scrollChild doesn't exist or is different
            local currentParent = row:GetParent()
            if currentParent and currentParent ~= scrollChild then
                row:SetParent(nil)
            end
        end
    end
    altRows = {}
    
    -- Clear empty state text if it exists
    if emptyStateText then
        emptyStateText:Hide()
        emptyStateText:SetParent(nil)
        emptyStateText = nil
    end

    -- Get scanned alt mappings from guild
    local scannedMappings = {}
    if ChatterNatter.AltNames and ChatterNatter.AltNames.altMappings then
        -- Copy the mappings to ensure we have the data
        for alt, main in pairs(ChatterNatter.AltNames.altMappings) do
            if alt and main then
                scannedMappings[alt] = main
            end
        end
    end

    -- Get custom mappings
    local customMappings = {}
    if ChatterNatterDB and ChatterNatterDB.customAltMappings then
        customMappings = ChatterNatterDB.customAltMappings
    end
    
    -- Count mappings for sizing/debug
    local scannedCount = 0
    for _ in pairs(scannedMappings) do scannedCount = scannedCount + 1 end
    local customCount = 0
    for _ in pairs(customMappings) do customCount = customCount + 1 end
    DebugPrint("RebuildAltList", "guild:", scannedCount, "custom:", customCount, "scrollChild:", scrollChild and "yes" or "no")

    -- Merge mappings (custom take priority, but show both)
    local allMappings = {}
    local mappingSource = {} -- Track source: "guild" or "custom"

    -- Add guild mappings first
    for alt, main in pairs(scannedMappings) do
        allMappings[alt] = main
        mappingSource[alt] = "guild"
    end

    -- Add/override with custom mappings
    for alt, main in pairs(customMappings) do
        allMappings[alt] = main
        mappingSource[alt] = "custom"
    end

    -- Count total mappings
    local count = 0
    for _ in pairs(allMappings) do
        count = count + 1
    end

    if scrollChild then
        local newHeight = math.max(count * 35 + 10, 50)
        scrollChild:SetHeight(newHeight)
        DebugPrint("Alt list - count: " .. count .. ", height: " .. newHeight)
    else
        DebugPrint("Alt list - scrollChild is nil")
    end

    if count == 0 then
        if scrollChild then
            emptyStateText = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            emptyStateText:SetPoint("CENTER", scrollChild, "CENTER", 0, 0)
            emptyStateText:SetText("|cff888888No alt mappings yet. Add one above or use 'Scan Guild' to scan guild notes.|r")
        end
        isRebuilding = false
        return
    end

    -- Sort by alt name for display
    local sortedAlts = {}
    for alt in pairs(allMappings) do
        table.insert(sortedAlts, alt)
    end
    table.sort(sortedAlts)

    -- Create rows for all mappings
    if not scrollChild then
        DebugPrint("ERROR: scrollChild is nil, cannot create rows!")
        return -- Can't create rows without scrollChild
    end
    
    -- Ensure scrollChild is valid and visible
    if not scrollChild:IsShown() then
        scrollChild:Show()
    end
    
    local yOffset = -5
    local rowsCreated = 0
    for _, altName in ipairs(sortedAlts) do
        local mainName = allMappings[altName]
        if mainName then
            local source = mappingSource[altName] or "unknown"
            
            -- Only show Edit/Delete buttons for custom mappings
            local showEditDelete = (source == "custom")
            
            -- Create row directly with scrollChild as parent
            local row = CreateFrame("Frame", nil, scrollChild)
            row:SetHeight(30)
            row:Show() -- Ensure row is visible
            
            -- Set points - parent is already set via CreateFrame
            -- Use TOPLEFT as anchor point with negative yOffset for downward positioning
            row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 10, yOffset)
            row:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -10, yOffset)
            
            -- Ensure row is actually visible and has proper frame level
            row:SetFrameLevel(scrollChild:GetFrameLevel() + 1)
            
            -- Verify parent was set correctly
            local parent = row:GetParent()
            if not parent or parent ~= scrollChild then
                row:SetParent(scrollChild) -- Force set
            end

            -- Alt name label
            local altLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            altLabel:SetPoint("LEFT", row, "LEFT", 0, 0)
            altLabel:SetText(altName)
            altLabel:SetWidth(150)
            altLabel:SetJustifyH("LEFT")
            altLabel:Show()

            -- Arrow
            local arrow = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            arrow:SetPoint("LEFT", altLabel, "RIGHT", 10, 0)
            arrow:SetText("->")
            arrow:Show()

            -- Main name label
            local mainLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            mainLabel:SetPoint("LEFT", arrow, "RIGHT", 10, 0)
            mainLabel:SetText("|cff00ff00" .. mainName .. "|r")
            mainLabel:SetWidth(150)
            mainLabel:SetJustifyH("LEFT")
            mainLabel:Show()

            -- Source indicator
            local sourceText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            sourceText:SetPoint("LEFT", mainLabel, "RIGHT", 10, 0)
            if source == "guild" then
                sourceText:SetText("|cff888888(Guild)|r")
            elseif source == "custom" then
                sourceText:SetText("|cff888888(Custom)|r")
            end
            sourceText:Show()

            -- Delete button (only for custom mappings) - create first to anchor edit button
            local deleteBtn = nil
            if showEditDelete then
                deleteBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
                deleteBtn:SetPoint("RIGHT", row, "RIGHT", -10, 0)
                deleteBtn:SetSize(60, 22)
                if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
                    ChatterNatter.UI:StyleSidebarButton(deleteBtn)
                end
                local deleteBtnText = deleteBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                deleteBtnText:SetPoint("CENTER")
                deleteBtnText:SetText("Delete")
                deleteBtn:SetScript("OnClick", function()
                    ChatterNatterDB.customAltMappings[altName] = nil
                    RebuildAltList(frame, onUpdate)
                    if onUpdate then onUpdate() end
                end)
            end

            -- Edit button (only for custom mappings) - anchor to delete button
            if showEditDelete then
                local editBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
                editBtn:SetPoint("RIGHT", deleteBtn, "LEFT", -5, 0)
                editBtn:SetSize(60, 22)
                if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
                    ChatterNatter.UI:StyleSidebarButton(editBtn)
                end
                local editBtnText = editBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                editBtnText:SetPoint("CENTER")
                editBtnText:SetText("Edit")
                editBtn:SetScript("OnClick", function()
                    StaticPopupDialogs["CHATTERNATTER_EDIT_ALT"] = {
                        text = "Edit main name for |cffffcc00" .. altName .. "|r:",
                        button1 = "Save",
                        button2 = "Cancel",
                        hasEditBox = true,
                        editBoxWidth = 200,
                        OnShow = function(self)
                            -- Edit box might not be ready immediately, use a small delay
                            C_Timer.After(0.01, function()
                                local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
                                if editBox then
                                    editBox:SetText(mainName)
                                    editBox:HighlightText()
                                end
                            end)
                        end,
                        OnAccept = function(self)
                            local editBox = self.editBox or _G[self:GetName() .. "EditBox"]
                            if editBox then
                                local newMain = editBox:GetText()
                                if newMain and newMain ~= "" then
                                    ChatterNatterDB.customAltMappings[altName] = newMain
                                    RebuildAltList(frame, onUpdate)
                                    if onUpdate then onUpdate() end
                                end
                            end
                        end,
                        timeout = 0,
                        whileDead = true,
                        hideOnEscape = true,
                        preferredIndex = 3,
                    }
                    StaticPopup_Show("CHATTERNATTER_EDIT_ALT")
                end)
            end

            -- Store row reference and ensure parent is set
            row:SetParent(scrollChild) -- Force set parent again before storing
            
            -- Ensure row is visible
            row:Show()
            
            -- Ensure all labels are visible
            altLabel:Show()
            arrow:Show()
            mainLabel:Show()
            sourceText:Show()
            
            table.insert(altRows, row)
            rowsCreated = rowsCreated + 1
            
            yOffset = yOffset - 35
        end
    end
    DebugPrint("Created rows:", rowsCreated, "expected:", count)
    
    -- Ensure scrollChild is properly sized and the scroll frame updates its range.
    if scrollChild and count > 0 then
        local newHeight = math.max(count * 35 + 10, 50)
        scrollChild:SetHeight(newHeight)
        scrollChild:Show()

        local scrollFrame = scrollChild:GetParent()
        if scrollFrame and scrollFrame.UpdateScrollChildRect then
            scrollFrame:UpdateScrollChildRect()
        end
    elseif not scrollChild then
        DebugPrint("ERROR: scrollChild is nil after creating rows!")
    end
    
    -- Reset rebuild flag to allow future rebuilds
    isRebuilding = false
end

--- Show the customizer window
function Customizer:Show(frame)
    self:InitializeDatabase()

    -- Clear all existing children to prevent overlapping
    local children = {frame:GetChildren()}
    for _, child in ipairs(children) do
        child:Hide()
        child:SetParent(nil)
    end
    local regions = {frame:GetRegions()}
    for _, region in ipairs(regions) do
        if region:IsObjectType("FontString") or region:IsObjectType("Texture") then
            region:Hide()
            region:SetParent(nil)
        end
    end

    -- Title
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -15)
    title:SetText("Alt Name Management")

    -- Subtitle
    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    subtitle:SetPoint("TOP", title, "BOTTOM", 0, -5)
    subtitle:SetText("Map alt character names to main character names in chat")

    -- Enable Alt Names checkbox
    local enableCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    enableCheck:SetPoint("TOP", subtitle, "BOTTOM", 0, -15)
    enableCheck.Text:SetText("Enable Alt Names (shows main character names for alts)")
    enableCheck:SetChecked(ChatterNatter:GetSetting("enableAltNames"))
    enableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableAltNames", self:GetChecked())
        if ChatterNatter.AltNames and ChatterNatter.AltNames.RefreshAll then
            ChatterNatter.AltNames:RefreshAll()
        end
    end)

    -- Add alt section - increased height for better layout
    local addFrame = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    addFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -90)
    addFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -90)
    addFrame:SetHeight(100)
    addFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })
    addFrame:SetBackdropColor(0, 0, 0, 0.3)
    addFrame:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    -- Alt name input
    local altLabel = addFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    altLabel:SetPoint("TOPLEFT", addFrame, "TOPLEFT", 10, -10)
    altLabel:SetText("Alt Name:")

    local altInput = CreateFrame("EditBox", nil, addFrame, "InputBoxTemplate")
    altInput:SetPoint("TOPLEFT", altLabel, "BOTTOMLEFT", 0, -5)
    altInput:SetSize(150, 20)
    altInput:SetAutoFocus(false)
    altInput:SetMaxLetters(12)

    -- Main name input
    local mainLabel = addFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mainLabel:SetPoint("TOPLEFT", addFrame, "TOPLEFT", 10, -10)
    mainLabel:SetPoint("LEFT", altLabel, "RIGHT", 120, 0)
    mainLabel:SetText("Main Name:")

    local mainInput = CreateFrame("EditBox", nil, addFrame, "InputBoxTemplate")
    mainInput:SetPoint("TOPLEFT", mainLabel, "BOTTOMLEFT", 0, -5)
    mainInput:SetSize(150, 20)
    mainInput:SetAutoFocus(false)
    mainInput:SetMaxLetters(12)

    -- Add button - position below inputs to avoid horizontal crowding
    local addBtn = CreateFrame("Button", nil, addFrame, "BackdropTemplate")
    addBtn:SetPoint("TOPLEFT", altInput, "BOTTOMLEFT", 0, -8)
    addBtn:SetSize(100, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(addBtn)
    end
    local addBtnText = addBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    addBtnText:SetPoint("CENTER")
    addBtnText:SetText("Add Alt")
    addBtn:SetScript("OnClick", function()
        local altName = altInput:GetText()
        local mainName = mainInput:GetText()

        if altName and altName ~= "" and mainName and mainName ~= "" then
            -- Normalize
            altName = altName:lower()
            mainName = mainName:gsub("^%l", string.upper) -- Capitalize first letter

            ChatterNatterDB.customAltMappings[altName] = mainName
            altInput:SetText("")
            mainInput:SetText("")
            RebuildAltList(frame, nil)
        else
            print("|cffff0000ChatterNatter:|r Please enter both alt and main names")
        end
    end)

    altInput:SetScript("OnEnterPressed", function()
        mainInput:SetFocus()
    end)
    mainInput:SetScript("OnEnterPressed", function()
        addBtn:Click()
    end)
    altInput:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    mainInput:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    -- Scan Guild button - position next to Add button
    local scanBtn = CreateFrame("Button", nil, addFrame, "BackdropTemplate")
    scanBtn:SetPoint("LEFT", addBtn, "RIGHT", 10, 0)
    scanBtn:SetSize(110, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(scanBtn)
    end
    local scanBtnText = scanBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    scanBtnText:SetPoint("CENTER")
    scanBtnText:SetText("Scan Guild")
    scanBtn:SetScript("OnClick", function()
        if not IsInGuild() then
            print("|cffff0000ChatterNatter:|r You must be in a guild")
            return
        end

        print("|cff00ff00ChatterNatter:|r Scanning guild for alts...")
        DebugPrint("Scanning guild roster...")
        if ChatterNatter.AltNames and ChatterNatter.AltNames.ScanGuildRoster then
            -- Force a fresh scan
            ChatterNatter.AltNames.lastScanTime = 0
            ChatterNatter.AltNames:ScanGuildRoster(false)

            -- Wait for the scan to complete, then show result and refresh list
            C_Timer.After(1.5, function()
                if not scrollChild then
                    C_Timer.After(0.5, function()
                        if scrollChild then
                            RebuildAltList(frame, nil)
                        end
                    end)
                    return
                end

                local scannedMappings = ChatterNatter.AltNames.altMappings or {}
                local foundCount = 0
                for _ in pairs(scannedMappings) do
                    foundCount = foundCount + 1
                end

                if foundCount == 0 then
                    print("|cff00ff00ChatterNatter:|r Guild scan complete. No alt names found in guild notes.")
                else
                    print("|cff00ff00ChatterNatter:|r Guild scan complete. Found " .. foundCount .. " alt(s) from guild notes.")
                end

                RebuildAltList(frame, nil)
            end)
        end
    end)

    -- Help text - position below buttons
    local helpText = addFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    helpText:SetPoint("TOPLEFT", addBtn, "BOTTOMLEFT", 0, -8)
    helpText:SetPoint("RIGHT", addFrame, "RIGHT", -10, 0)
    helpText:SetJustifyH("LEFT")
    helpText:SetText("|cff888888Example: Alt Name = 'bankalt'  Main Name = 'MyMain' - Shows 'MyMain' instead of 'bankalt' in chat|r")

    -- Scroll frame for alt mappings
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", addFrame, "BOTTOMLEFT", 0, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 80)

    -- Only create scrollChild if it doesn't exist or has no parent
    if not scrollChild or not scrollChild:GetParent() then
        scrollChild = CreateFrame("Frame", nil, scrollFrame)
        scrollChild:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
        scrollChild:SetHeight(200)
        scrollFrame:SetScrollChild(scrollChild)
    else
        -- Re-parent existing scrollChild to the new scrollFrame
        scrollChild:SetParent(scrollFrame)
        scrollChild:ClearAllPoints()
        scrollChild:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
        -- Must call SetScrollChild AFTER setting parent and points
        scrollFrame:SetScrollChild(scrollChild)
        -- Update scroll rect after setting scroll child
        if scrollFrame.UpdateScrollChildRect then
            scrollFrame:UpdateScrollChildRect()
        end
    end

    -- Keep scroll child width aligned but allow vertical scrolling (avoid TOPRIGHT anchor).
    scrollChild:SetWidth(math.max(scrollFrame:GetWidth() - 30, 1))
    scrollFrame:HookScript("OnSizeChanged", function(self)
        if scrollChild then
            scrollChild:SetWidth(math.max(self:GetWidth() - 30, 1))
        end
    end)

    -- Info panel
    local infoPanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    infoPanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 40)
    infoPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 40)
    infoPanel:SetHeight(30)
    infoPanel:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })
    infoPanel:SetBackdropColor(0, 0, 0, 0.5)
    infoPanel:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local infoText = infoPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    infoText:SetPoint("LEFT", infoPanel, "LEFT", 10, 0)
    infoText:SetPoint("RIGHT", infoPanel, "RIGHT", -10, 0)
    infoText:SetJustifyH("LEFT")
    infoText:SetText("|cffffcc00Tip:|r Alt names are case-insensitive. Main names will display with proper capitalization.")

    -- Clear All button
    local clearAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    clearAllBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10)
    clearAllBtn:SetSize(120, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(clearAllBtn)
    end
    local clearAllBtnText = clearAllBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    clearAllBtnText:SetPoint("CENTER")
    clearAllBtnText:SetText("Clear All")
    clearAllBtn:SetScript("OnClick", function()
        ChatterNatterDB.customAltMappings = {}
        RebuildAltList(frame, nil)
    end)

    -- Initial alt list build - ensure guild roster is scanned if needed
    if ChatterNatter.AltNames and ChatterNatter.AltNames.ScanGuildRoster then
        -- Scan guild roster if in guild (force scan when showing UI)
        if IsInGuild() then
            print("|cff00ff00ChatterNatter:|r Scanning guild for alts...")
            -- Request guild roster update first
            if C_GuildInfo and C_GuildInfo.GuildRoster then
                C_GuildInfo.GuildRoster()
            elseif _G.GuildRoster then
                _G.GuildRoster()
            end

            -- Wait for roster to update, then scan
            local waitFrame = CreateFrame("Frame")
            local attempts = 0
            local scanTimer = nil
            waitFrame:RegisterEvent("GUILD_ROSTER_UPDATE")
            waitFrame:SetScript("OnEvent", function(self, event)
                attempts = attempts + 1
                if attempts >= 2 or GetNumGuildMembers() > 0 then
                    if scanTimer then
                        scanTimer:Cancel()
                        scanTimer = nil
                    end

                    ChatterNatter.AltNames.lastScanTime = 0
                    ChatterNatter.AltNames:ScanGuildRoster(false)

                    scanTimer = C_Timer.After(0.5, function()
                        scanTimer = nil
                        RebuildAltList(frame, nil)
                    end)

                    self:UnregisterAllEvents()
                    self:SetScript("OnEvent", nil)
                end
            end)
            -- Also try immediately if roster is already loaded
            if GetNumGuildMembers() > 0 and not scanTimer then
                ChatterNatter.AltNames.lastScanTime = 0
                ChatterNatter.AltNames:ScanGuildRoster(false)
                scanTimer = C_Timer.After(0.5, function()
                    scanTimer = nil
                    RebuildAltList(frame, nil)
                end)
            end
        end
    end
    
    -- Initial alt list build (immediate, will update again after scan)
    -- Use a small delay to ensure scrollChild is fully set up
    -- Cancel any existing timer first
    if rebuildTimer then
        rebuildTimer:Cancel()
        rebuildTimer = nil
    end
    rebuildTimer = C_Timer.After(0.1, function()
        rebuildTimer = nil
        if scrollChild then
            RebuildAltList(frame, nil)
        end
    end)
end
