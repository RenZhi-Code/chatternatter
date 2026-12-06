local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

-- Shared layout constants
local CHECKBOX_X    = 10
local SECTION_X     = 10
local BUTTON_X      = 30
local BUTTON_WIDTH  = 150
local BUTTON_HEIGHT = 25
local ROW_HEIGHT    = 25
local SECTION_GAP   = 20

local MakeScrollSection = UI.MakeScrollSection

local NewCheckbox = UI.NewCheckbox

local function SectionTitle(parent, text, yOff)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", SECTION_X, yOff)
    fs:SetText(text)
    return fs
end

-- WUI: Scroll Indicators & Scroll-to-Bottom Button
-- (Tab glow and mouse-over moved to Tabs > Tab Style.)
function UI:CreateWUI_Scroll(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yOffset = -10

    SectionTitle(scrollChild, "Scroll Indicators & Button", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    local scrollCheck = NewCheckbox(scrollChild, "Scroll Indicators (show when new messages arrive)")
    scrollCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    scrollCheck:SetChecked(ChatterNatter:GetSetting("enableScrollIndicators"))
    scrollCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableScrollIndicators", self:GetChecked())
        ChatterNatter.ScrollIndicators:RefreshAll()
    end)
    yOffset = yOffset - ROW_HEIGHT

    local scrollToBottomCheck = NewCheckbox(scrollChild, "Scroll to Bottom Button (show button to jump to latest messages)")
    scrollToBottomCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    scrollToBottomCheck:SetChecked(ChatterNatter:GetSetting("enableScrollToBottom"))
    scrollToBottomCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableScrollToBottom", self:GetChecked())
        if ChatterNatter.ScrollToBottom and ChatterNatter.ScrollToBottom.RefreshAll then
            ChatterNatter.ScrollToBottom:RefreshAll()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.enableScrollIndicators = scrollCheck
    self.settingsControls.enableScrollToBottom   = scrollToBottomCheck
end

-- WUI: Resize & Lock Windows
function UI:CreateWUI_Resize(parent)
    local _, scrollChild = MakeScrollSection(parent)
    local yOffset = -10

    SectionTitle(scrollChild, "Resizable Windows", yOffset)
    yOffset = yOffset - ROW_HEIGHT

    local resizableCheck = NewCheckbox(scrollChild, "Enable Resize Handles")
    resizableCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    resizableCheck:SetChecked(ChatterNatter:GetSetting("enableResizableWindows"))
    resizableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableResizableWindows", self:GetChecked())
        if ChatterNatter.ResizableWindows then
            if self:GetChecked() then
                ChatterNatter.ResizableWindows:Initialize()
            end
        end
        ChatterNatter:RequestReload("Resize handles change after a reload.")
    end)
    yOffset = yOffset - ROW_HEIGHT

    local lockCheck = NewCheckbox(scrollChild, "Lock Chat Frames (prevent moving/resizing)")
    lockCheck:SetPoint("TOPLEFT", CHECKBOX_X, yOffset)
    lockCheck:SetChecked(ChatterNatter:GetSetting("lockChatFrames"))
    lockCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("lockChatFrames", self:GetChecked())
        if ChatterNatter.ResizableWindows and ChatterNatter.ResizableWindows.UpdateResizeWidgetVisibility then
            ChatterNatter.ResizableWindows:UpdateResizeWidgetVisibility()
        end
    end)
    yOffset = yOffset - ROW_HEIGHT - SECTION_GAP

    -- Reset Windows Button
    local resetWindowsBtn = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    resetWindowsBtn:SetPoint("TOPLEFT", BUTTON_X, yOffset)
    resetWindowsBtn:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
    if ChatterNatter.UI then
        ChatterNatter.UI:StyleSidebarButton(resetWindowsBtn)
    end
    local resetWindowsBtnText = resetWindowsBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetWindowsBtnText:SetPoint("CENTER")
    resetWindowsBtnText:SetText("Reset Window Layouts")
    resetWindowsBtn:SetScript("OnClick", function()
        if ChatterNatter.ResizableWindows and ChatterNatter.ResizableWindows.ResetAllLayouts then
            ChatterNatter.ResizableWindows:ResetAllLayouts()
        end
    end)
    yOffset = yOffset - BUTTON_HEIGHT - SECTION_GAP

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    self.settingsControls = self.settingsControls or {}
    self.settingsControls.enableResizableWindows = resizableCheck
    self.settingsControls.lockChatFrames         = lockCheck
end
