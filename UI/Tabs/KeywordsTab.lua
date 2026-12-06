local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

local LABEL_X       = 10
local INPUT_X       = 15   -- InputBoxTemplate art reaches ~5px left of the box
local INPUT_WIDTH   = 200
local BUTTON_X      = 230
local BUTTON_WIDTH  = 100
local BUTTON_HEIGHT = 25
local ROW_HEIGHT    = 25
local SECTION_GAP   = 20

-- KW: Keyword Highlighting
function UI:CreateKW_Highlighting(parent)
    -- Header (outside scroll, always visible)
    local keywordsLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    keywordsLabel:SetPoint("TOPLEFT", LABEL_X, -10)
    keywordsLabel:SetText("Keyword Highlighting")

    local description = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    description:SetPoint("TOPLEFT", keywordsLabel, "BOTTOMLEFT", 0, -6)
    description:SetText("Add keywords to highlight in chat.")
    description:SetWidth(500)
    description:SetJustifyH("LEFT")

    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -20, 0)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(scrollFrame:GetWidth() - 20, 1)
    scrollFrame:SetScrollChild(scrollChild)

    local yOffset = -10

    -- Enable Keyword Highlighting checkbox
    local enableCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    enableCheck:SetPoint("TOPLEFT", LABEL_X, yOffset)
    enableCheck.Text:SetText("Enable Keyword Highlighting")
    enableCheck:SetChecked(ChatterNatter:GetSetting("enableKeywordHighlighting"))
    enableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableKeywordHighlighting", self:GetChecked())
        if ChatterNatter.KeywordHighlighting and ChatterNatter.KeywordHighlighting.RefreshAll then
            ChatterNatter.KeywordHighlighting:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT - 12

    local addKeywordLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    addKeywordLabel:SetPoint("TOPLEFT", LABEL_X, yOffset)
    addKeywordLabel:SetText("Add New Keyword:")
    yOffset = yOffset - 20

    local keywordInput = CreateFrame("EditBox", nil, scrollChild, "InputBoxTemplate")
    keywordInput:SetSize(INPUT_WIDTH, 20)
    keywordInput:SetPoint("TOPLEFT", INPUT_X, yOffset)
    keywordInput:SetAutoFocus(false)
    keywordInput:SetFontObject(ChatFontNormal)

    local addButton = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    addButton:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
    addButton:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", BUTTON_X, yOffset + 2)
    if ChatterNatter.UI then
        ChatterNatter.UI:StyleSidebarButton(addButton)
    end
    local addButtonText = addButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    addButtonText:SetPoint("CENTER")
    addButtonText:SetText("Add")

    local function DoAddKeyword(text)
        if not (text and text ~= "") then return end
        if ChatterNatter.KeywordHighlighting and ChatterNatter.KeywordHighlighting.AddKeyword then
            ChatterNatter.KeywordHighlighting:AddKeyword(text)
        else
            if not ChatterNatterDB.keywords then ChatterNatterDB.keywords = {} end
            local key = text:lower()
            if not ChatterNatterDB.keywords[key] then
                ChatterNatterDB.keywords[key] = {text = text, sound = false}
            end
        end
        keywordInput:SetText("")
        UI:UpdateKeywordList(scrollChild)
    end

    addButton:SetScript("OnClick", function()
        DoAddKeyword(keywordInput:GetText())
    end)
    keywordInput:SetScript("OnEnterPressed", function(self)
        DoAddKeyword(self:GetText())
    end)

    yOffset = yOffset - BUTTON_HEIGHT - SECTION_GAP

    -- Keyword list display
    local keywordListLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    keywordListLabel:SetPoint("TOPLEFT", LABEL_X, yOffset)
    keywordListLabel:SetText("Current Keywords:")
    yOffset = yOffset - ROW_HEIGHT

    local keywordListFrame = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    keywordListFrame:SetPoint("TOPLEFT", INPUT_X, yOffset)
    keywordListFrame:SetPoint("TOPRIGHT", scrollChild, "TOPRIGHT", -10, yOffset)
    keywordListFrame:SetHeight(200)
    keywordListFrame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    keywordListFrame:SetBackdropColor(0, 0, 0, 0.5)
    keywordListFrame:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    if keywordListFrame.SetClipsChildren then
        keywordListFrame:SetClipsChildren(true)
    end
    yOffset = yOffset - 220

    -- Sound option for player name
    local soundCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    soundCheck:SetPoint("TOPLEFT", LABEL_X, yOffset)
    soundCheck.Text:SetText("Play sound when your name is mentioned")
    soundCheck:SetScript("OnClick", function(self)
        if not ChatterNatterDB.keywords then ChatterNatterDB.keywords = {} end
        local playerName = UnitName("player"):lower()
        if not ChatterNatterDB.keywords[playerName] then
            ChatterNatterDB.keywords[playerName] = {text = UnitName("player"), sound = self:GetChecked()}
        else
            ChatterNatterDB.keywords[playerName].sound = self:GetChecked()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.keywordListFrame = keywordListFrame
    self.keywordInput     = keywordInput

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.keywordSoundCheck         = soundCheck
    self.settingsControls.enableKeywordHighlighting = enableCheck

    -- Populate list immediately
    self:UpdateKeywordList(scrollChild)
end

-- Update keyword list display
function UI:UpdateKeywordList(parent)
    if not self.keywordListFrame then return end

    -- Clear existing keyword displays
    if self.keywordListFrame.keywords then
        for _, keywordFrame in pairs(self.keywordListFrame.keywords) do
            keywordFrame:Hide()
            keywordFrame:SetParent(nil)
        end
    end

    self.keywordListFrame.keywords = {}

    if not ChatterNatterDB or not ChatterNatterDB.keywords then return end

    local yOffset = -10
    local index = 1

    for key, info in pairs(ChatterNatterDB.keywords) do
        if info.text then
            local keywordFrame = CreateFrame("Frame", nil, self.keywordListFrame, "BackdropTemplate")
            keywordFrame:SetPoint("TOPLEFT", self.keywordListFrame, "TOPLEFT", 10, yOffset)
            keywordFrame:SetPoint("TOPRIGHT", self.keywordListFrame, "TOPRIGHT", -10, yOffset)
            keywordFrame:SetHeight(20)
            keywordFrame:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 8, edgeSize = 8,
                insets = { left = 2, right = 2, top = 2, bottom = 2 }
            })
            keywordFrame:SetBackdropColor(0.1, 0.1, 0.1, 0.7)
            keywordFrame:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

            local keywordText = keywordFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            keywordText:SetPoint("LEFT", keywordFrame, "LEFT", 5, 0)
            keywordText:SetPoint("RIGHT", keywordFrame, "RIGHT", -30, 0)
            keywordText:SetJustifyH("LEFT")
            keywordText:SetText(info.text)

            local removeButton = CreateFrame("Button", nil, keywordFrame, "UIPanelCloseButton")
            removeButton:SetSize(20, 20)
            removeButton:SetPoint("RIGHT", -5, 0)
            removeButton:SetScript("OnClick", function()
                if ChatterNatter.KeywordHighlighting and ChatterNatter.KeywordHighlighting.RemoveKeyword then
                    ChatterNatter.KeywordHighlighting:RemoveKeyword(info.text)
                else
                    ChatterNatterDB.keywords[key] = nil
                end
                UI:UpdateKeywordList(parent)
            end)

            self.keywordListFrame.keywords[index] = keywordFrame
            yOffset = yOffset - 25
            index = index + 1

            if yOffset < -190 then break end
        end
    end
end
