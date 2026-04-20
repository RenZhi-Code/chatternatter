local addonName, ChatterNatter = ...

local Customizer = {}
ChatterNatter.KeywordCustomizer = Customizer

local keywordRows = {}
local scrollChild
local keywordEmptyStateText = nil

local function DebugPrint(...)
    if ChatterNatter and ChatterNatter.GetSetting and ChatterNatter:GetSetting("debug") then
        print("|cff00ff00ChatterNatter Debug:|r", ...)
    end
end

function Customizer:InitializeDatabase()
    if not ChatterNatterDB.keywords then
        ChatterNatterDB.keywords = {}
    end
end

local function CreateColorPicker(parent, keywordKey, onColorChanged)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(20, 20)

    button:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })

    -- Set initial color
    local keyword = ChatterNatterDB.keywords[keywordKey]
    if keyword and keyword.color then
        button:SetBackdropColor(keyword.color[1], keyword.color[2], keyword.color[3], 1)
    end

    button:SetScript("OnClick", function()
        local keyword = ChatterNatterDB.keywords[keywordKey]
        if not keyword then return end

        local color = keyword.color or {1, 1, 1, 1}

        ColorPickerFrame:SetupColorPickerAndShow({
            r = color[1], g = color[2], b = color[3],
            swatchFunc = function()
                local r, g, b = ColorPickerFrame:GetColorRGB()
                button:SetBackdropColor(r, g, b, 1)
                keyword.color = {r, g, b, 1}
                if onColorChanged then onColorChanged() end
            end,
            cancelFunc = function()
                button:SetBackdropColor(color[1], color[2], color[3], 1)
                keyword.color = color
                if onColorChanged then onColorChanged() end
            end,
        })
    end)

    return button
end

--- Create a row for a keyword
local function CreateKeywordRow(parent, keywordKey, yOffset, onUpdate, onDelete)
    if not parent then return nil end
    
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(30)
    row:Show() -- Ensure row is visible
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOffset)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, yOffset)

    local keyword = ChatterNatterDB.keywords[keywordKey]
    if not keyword or not keyword.text then 
        row:Hide()
        return nil 
    end

    -- Keyword text
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetText(keyword.text)
    label:SetWidth(150)
    label:SetJustifyH("LEFT")

    -- Color picker
    local colorPicker = CreateColorPicker(row, keywordKey, onUpdate)
    colorPicker:SetPoint("LEFT", label, "RIGHT", 10, 0)

    -- Sound checkbox
    local soundCheck = CreateFrame("CheckButton", nil, row, "ChatConfigCheckButtonTemplate")
    soundCheck:SetPoint("LEFT", colorPicker, "RIGHT", 10, 0)
    soundCheck.Text:SetText("Sound Alert")
    soundCheck:SetChecked(keyword.sound)
    soundCheck:SetScript("OnClick", function(self)
        keyword.sound = self:GetChecked()
        if onUpdate then onUpdate() end
    end)

    -- Delete button (only show for non-player name keywords) - create first to anchor preview
    local playerName = UnitName("player")
    local deleteBtn = nil
    if keywordKey ~= (playerName and playerName:lower()) then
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
            if onDelete then onDelete(keywordKey) end
        end)
    end

    -- Preview - anchor to delete button or right edge
    local preview = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    preview:SetPoint("LEFT", soundCheck.Text, "RIGHT", 20, 0)
    if deleteBtn then
        preview:SetPoint("RIGHT", deleteBtn, "LEFT", -10, 0)
    else
        preview:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    end
    preview:SetJustifyH("LEFT")

    local function updatePreview()
        local kw = ChatterNatterDB.keywords[keywordKey]
        if kw and kw.color then
            local colorStr = string.format("|cff%02x%02x%02x",
                math.floor(kw.color[1] * 255),
                math.floor(kw.color[2] * 255),
                math.floor(kw.color[3] * 255))
            preview:SetText(colorStr .. kw.text .. "|r")
        end
    end
    updatePreview()
    row.updatePreview = updatePreview

    return row
end

--- Rebuild keyword list
local function RebuildKeywordList(frame, onUpdate)
    -- Clear existing rows
    for _, row in ipairs(keywordRows) do
        row:Hide()
        row:SetParent(nil)
    end
    keywordRows = {}
    
    -- Clear empty state text if it exists
    if keywordEmptyStateText then
        keywordEmptyStateText:Hide()
        keywordEmptyStateText:SetParent(nil)
        keywordEmptyStateText = nil
    end

    -- Initialize keywords if needed
    if not ChatterNatterDB.keywords then
        ChatterNatterDB.keywords = {}
    end

    -- Count keywords
    local count = 0
    for key, data in pairs(ChatterNatterDB.keywords) do
        if data and data.text then
            count = count + 1
        end
    end

    if scrollChild then
        local newHeight = math.max(count * 35 + 10, 50)
        scrollChild:SetHeight(newHeight)
        DebugPrint("Keyword list - count: " .. count .. ", height: " .. newHeight)
    else
        DebugPrint("Keyword list - scrollChild is nil")
    end

    if count == 0 then
        if scrollChild then
            keywordEmptyStateText = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            keywordEmptyStateText:SetPoint("CENTER", scrollChild, "CENTER", 0, 0)
            keywordEmptyStateText:SetText("|cff888888No keywords yet. Add one above.|r")
        end
        return
    end

    -- Create rows
    if not scrollChild then
        return -- Can't create rows without scrollChild
    end
    
    local yOffset = -5
    for keywordKey, keywordData in pairs(ChatterNatterDB.keywords) do
        if keywordData and keywordData.text then
            local row = CreateKeywordRow(scrollChild, keywordKey, yOffset, onUpdate, function(key)
                -- Delete keyword
                ChatterNatterDB.keywords[key] = nil
                RebuildKeywordList(frame, onUpdate)
                if onUpdate then onUpdate() end
            end)
            if row then
                row:Show() -- Ensure row is visible
                table.insert(keywordRows, row)
                yOffset = yOffset - 35
            end
        end
    end
    
    -- Ensure scrollChild is properly sized and visible
    if scrollChild then
        if count > 0 then
            scrollChild:Show()
            -- Update scroll range
            local scrollFrame = scrollChild:GetParent()
            if scrollFrame and scrollFrame.UpdateScrollChildRect then
                scrollFrame:UpdateScrollChildRect()
            end
        end
    end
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
    title:SetText("Keyword Highlighting Customization")

    -- Subtitle
    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    subtitle:SetPoint("TOP", title, "BOTTOM", 0, -5)
    subtitle:SetText("Customize keywords to highlight in chat with colors and sounds")

    -- Enable Keyword Highlighting checkbox
    local enableCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    enableCheck:SetPoint("TOP", subtitle, "BOTTOM", 0, -15)
    enableCheck.Text:SetText("Enable Keyword Highlighting")
    enableCheck:SetChecked(ChatterNatter:GetSetting("enableKeywordHighlighting"))
    enableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableKeywordHighlighting", self:GetChecked())
        if ChatterNatter.KeywordHighlighting and ChatterNatter.KeywordHighlighting.RefreshAll then
            ChatterNatter.KeywordHighlighting:RefreshAll()
        end
    end)

    -- Add keyword section
    local addFrame = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    addFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -90)
    addFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -90)
    addFrame:SetHeight(40)
    addFrame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })
    addFrame:SetBackdropColor(0, 0, 0, 0.3)
    addFrame:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local addLabel = addFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    addLabel:SetPoint("LEFT", addFrame, "LEFT", 10, 0)
    addLabel:SetText("Add Keyword:")

    local addInput = CreateFrame("EditBox", nil, addFrame, "InputBoxTemplate")
    addInput:SetPoint("LEFT", addLabel, "RIGHT", 10, 0)
    addInput:SetPoint("RIGHT", addFrame, "RIGHT", -100, 0)
    addInput:SetHeight(20)
    addInput:SetAutoFocus(false)
    addInput:SetMaxLetters(30)

    local addBtn = CreateFrame("Button", nil, addFrame, "BackdropTemplate")
    addBtn:SetPoint("LEFT", addInput, "RIGHT", 10, 0)
    addBtn:SetSize(80, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(addBtn)
    end
    local addBtnText = addBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    addBtnText:SetPoint("CENTER")
    addBtnText:SetText("Add")
    addBtn:SetScript("OnClick", function()
        local text = addInput:GetText()
        if text and text ~= "" then
            local key = text:lower()
            ChatterNatterDB.keywords[key] = {
                text = text,
                color = {1, 1, 0, 1}, -- Yellow default
                sound = false
            }
            addInput:SetText("")
            RebuildKeywordList(frame, nil)
        end
    end)

    addInput:SetScript("OnEnterPressed", function()
        addBtn:Click()
    end)
    addInput:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    -- Scroll frame for keywords
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", addFrame, "BOTTOMLEFT", 0, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 80)

    scrollChild = CreateFrame("Frame", nil, scrollFrame)
    -- Use full width available (scrollFrame width minus scrollbar width)
    scrollChild:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, 0)
    scrollChild:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", -20, 0) -- -20 for scrollbar
    scrollChild:SetHeight(200)
    scrollFrame:SetScrollChild(scrollChild)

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
    infoText:SetText("|cffffcc00Note:|r Your character name is always highlighted automatically")

    -- Reset All button
    local resetAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    resetAllBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10)
    resetAllBtn:SetSize(120, 25)
    if ChatterNatter.UI and ChatterNatter.UI.StyleSidebarButton then
        ChatterNatter.UI:StyleSidebarButton(resetAllBtn)
    end
    local resetAllBtnText = resetAllBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetAllBtnText:SetPoint("CENTER")
    resetAllBtnText:SetText("Reset All")
    resetAllBtn:SetScript("OnClick", function()
        ChatterNatterDB.keywords = {}
        -- Re-add player name
        local playerName = UnitName("player")
        if playerName then
            ChatterNatterDB.keywords[playerName:lower()] = {
                text = playerName,
                color = {1, 1, 0, 1},
                sound = true
            }
        end
        RebuildKeywordList(frame, nil)
    end)

    -- Initial keyword list build
    -- Use a small delay to ensure scrollChild is fully set up
    C_Timer.After(0.1, function()
        if scrollChild then
            RebuildKeywordList(frame, nil)
        end
    end)
end
