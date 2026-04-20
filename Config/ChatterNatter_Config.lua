local addonName, addon = ...
local DEFAULTS = addon.DEFAULTS or (ChatterNatter and ChatterNatter.defaults) or {}

-- Helper function to get setting (uses modular system if available)
local function GetSetting(key)
    if ChatterNatter and ChatterNatter.GetSetting then
        return ChatterNatter:GetSetting(key)
    end
    return ChatterNatter_Settings and ChatterNatter_Settings[key] or (DEFAULTS[key])
end

-- Helper function to set setting (uses modular system if available)
local function SetSetting(key, value)
    if ChatterNatter and ChatterNatter.SetSetting then
        ChatterNatter:SetSetting(key, value)
    else
        if not ChatterNatter_Settings then
            ChatterNatter_Settings = {}
        end
        ChatterNatter_Settings[key] = value
    end
end

local panel = CreateFrame("Frame", "ChatterNatterConfigPanel", UIParent, "BackdropTemplate")
panel.name = "ChatterNatter"
panel:SetSize(650, 720)
panel:SetPoint("CENTER")
panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
})
panel:SetBackdropColor(0, 0, 0, 1)
panel:EnableMouse(true)
panel:SetMovable(true)
panel:SetClampedToScreen(true)
panel:SetFrameStrata("DIALOG")
panel:Hide()

panel:SetScript("OnMouseDown", function(self, button)
    if button == "LeftButton" then
        self:StartMoving()
    end
end)
panel:SetScript("OnMouseUp", function(self)
    self:StopMovingOrSizing()
end)

local closeButton = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -4)

local header = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
header:SetPoint("TOP", 0, -30)
header:SetText("ChatterNatter Settings")

local scrollFrame = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
scrollFrame:SetPoint("TOPLEFT", 20, -80)
scrollFrame:SetPoint("BOTTOMRIGHT", -40, 20)
local content = CreateFrame("Frame", nil, scrollFrame)
scrollFrame:SetScrollChild(content)
content:SetSize(580, 1200)

local fontSection = CreateFrame("Frame", nil, content, "InsetFrameTemplate3")
fontSection:SetPoint("TOPLEFT", 10, -20)
fontSection:SetPoint("TOPRIGHT", -10, -20)
fontSection:SetHeight(200)
local fontLabel = fontSection:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
fontLabel:SetPoint("TOPLEFT", 20, -15)
fontLabel:SetText("Font")
local fontDropdown = CreateFrame("Frame", "CN_FontDropdown", fontSection, "UIDropDownMenuTemplate")
fontDropdown:SetPoint("TOPLEFT", fontLabel, "BOTTOMLEFT", -15, -25)
fontDropdown:SetWidth(150)
UIDropDownMenu_SetWidth(fontDropdown, 150)
local currentFont = GetSetting("font") or "Friz Quadrata"
UIDropDownMenu_SetText(fontDropdown, currentFont)
UIDropDownMenu_Initialize(fontDropdown, function(self, level, menuList)
    local currentFont = GetSetting("font") or "Friz Quadrata"
    
    -- Get font list from MediaManager if available, otherwise use legacy fontPathMap
    local fontList = {}
    if ChatterNatter and ChatterNatter.MediaManager then
        fontList = ChatterNatter.MediaManager:GetFontList()
    elseif addon.fontPathMap then
        for fontName, _ in pairs(addon.fontPathMap) do
            table.insert(fontList, fontName)
        end
    end
    
    for _, fontName in ipairs(fontList) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = fontName
        info.value = fontName
        info.checked = currentFont == fontName
        info.func = function()
            SetSetting("font", fontName)
            UIDropDownMenu_SetText(fontDropdown, fontName)
            if addon and addon.RefreshAll then
                addon:RefreshAll()
            end
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end
        UIDropDownMenu_AddButton(info)
    end
    UIDropDownMenu_SetText(fontDropdown, currentFont)
end)

local styleLabel = fontSection:CreateFontString(nil, "ARTWORK", "GameFontNormal")
styleLabel:SetPoint("LEFT", fontDropdown, "RIGHT", 30, 2)
styleLabel:SetText("Font Style")
local styleDropdown = CreateFrame("Frame", "CN_FontStyleDropdown", fontSection, "UIDropDownMenuTemplate")
styleDropdown:SetPoint("LEFT", styleLabel, "RIGHT", 10, 0)
styleDropdown:SetWidth(150)
UIDropDownMenu_SetWidth(styleDropdown, 150)
local fontStyles = {"NONE", "OUTLINE", "THICKOUTLINE", "MONOCHROME", "MONOCHROMEOUTLINE", "THICKOUTLINEMONOCHROME"}
UIDropDownMenu_SetText(styleDropdown, GetSetting("fontStyle") or "NONE")
UIDropDownMenu_Initialize(styleDropdown, function(self, level, menuList)
    for _, fontStyle in ipairs(fontStyles) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = fontStyle
        info.value = fontStyle
        info.checked = GetSetting("fontStyle") == fontStyle
        info.func = function()
            SetSetting("fontStyle", fontStyle)
            UIDropDownMenu_SetText(styleDropdown, fontStyle)
            if addon and addon.RefreshAll then
                addon:RefreshAll()
            end
            if ChatterNatter and ChatterNatter.RefreshChatFrames then
                ChatterNatter:RefreshChatFrames()
            end
        end
        UIDropDownMenu_AddButton(info)
    end
end)

local sizeLabel = fontSection:CreateFontString(nil, "ARTWORK", "GameFontNormal")
sizeLabel:SetPoint("TOPLEFT", fontDropdown, "BOTTOMLEFT", 15, -40)
sizeLabel:SetText("Font Size")
local sizeSlider = CreateFrame("Slider", "CN_FontSizeSlider", fontSection, "OptionsSliderTemplate")
sizeSlider:SetOrientation("HORIZONTAL")
sizeSlider:SetMinMaxValues(8, 30)
sizeSlider:SetValueStep(1)
sizeSlider:SetWidth(350)
sizeSlider:SetPoint("TOPLEFT", sizeLabel, "BOTTOMLEFT", 0, -20)
sizeSlider:SetObeyStepOnDrag(true)
sizeSlider:SetValue(GetSetting("fontSize") or 14)
sizeSlider:SetScript("OnValueChanged", function(self, value)
    SetSetting("fontSize", math.floor(value + 0.5))
    _G[self:GetName() .. "Text"]:SetText(GetSetting("fontSize"))
    if addon and addon.RefreshAll then
        addon:RefreshAll()
    end
    if ChatterNatter and ChatterNatter.RefreshChatFrames then
        ChatterNatter:RefreshChatFrames()
    end
end)
_G[sizeSlider:GetName() .. "Low"]:SetText("8")
_G[sizeSlider:GetName() .. "High"]:SetText("30")
_G[sizeSlider:GetName() .. "Text"]:SetText(GetSetting("fontSize") or 14)

local tagSection = CreateFrame("Frame", nil, content, "InsetFrameTemplate3")
tagSection:SetPoint("TOPLEFT", fontSection, "BOTTOMLEFT", 0, -40)
tagSection:SetPoint("TOPRIGHT", fontSection, "BOTTOMRIGHT", 0, -40)
tagSection:SetHeight(80)
local tagLabel = tagSection:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
tagLabel:SetPoint("TOPLEFT", 20, -15)
tagLabel:SetText("Channel Tag Style")
local tagDropdown = CreateFrame("Frame", "CN_TagStyleDropdown", tagSection, "UIDropDownMenuTemplate")
tagDropdown:SetPoint("TOPLEFT", tagLabel, "BOTTOMLEFT", -15, -15)
tagDropdown:SetWidth(200)
UIDropDownMenu_SetWidth(tagDropdown, 200)
local tagStyles = {
    { text = "Default (Blizzard)", value = "Default" },
    { text = "Short (Abbreviated)", value = "Short" },
    { text = "Normal (Full Tag)", value = "Normal" },
}
UIDropDownMenu_SetText(tagDropdown, GetSetting("tagStyle") or "Default")
UIDropDownMenu_Initialize(tagDropdown, function(self, level, menuList)
    for _, opt in ipairs(tagStyles) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = opt.text
        info.value = opt.value
        info.checked = GetSetting("tagStyle") == opt.value
        info.func = function()
            SetSetting("tagStyle", opt.value)
            UIDropDownMenu_SetText(tagDropdown, opt.text)
            if addon and addon.RefreshAll then
                addon:RefreshAll()
            end
        end
        UIDropDownMenu_AddButton(info)
    end
end)

local timeSection = CreateFrame("Frame", nil, content, "InsetFrameTemplate3")
timeSection:SetPoint("TOPLEFT", tagSection, "BOTTOMLEFT", 0, -40)
timeSection:SetPoint("TOPRIGHT", tagSection, "BOTTOMRIGHT", 0, -40)
timeSection:SetHeight(80)
local timeLabel = timeSection:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
timeLabel:SetPoint("TOPLEFT", 20, -15)
timeLabel:SetText("Timestamps")

local tsCheckbox = CreateFrame("CheckButton", "CN_TimestampCheckbox", timeSection, "ChatConfigCheckButtonTemplate")
tsCheckbox:SetPoint("TOPLEFT", timeLabel, "BOTTOMLEFT", 0, -15)
tsCheckbox.Text:SetText("Show Timestamps")
tsCheckbox:SetChecked(GetSetting("showTimestamps"))
tsCheckbox:SetScript("OnClick", function(self)
    SetSetting("showTimestamps", self:GetChecked())
    if addon and addon.RefreshAll then
        addon:RefreshAll()
    end
end)

local tsLabel = timeSection:CreateFontString(nil, "OVERLAY", "GameFontNormal")
tsLabel:SetPoint("LEFT", tsCheckbox, "RIGHT", 40, 0)
tsLabel:SetText("Format:")
local tsDropdown = CreateFrame("Frame", "CN_TimestampFormatDropdown", timeSection, "UIDropDownMenuTemplate")
tsDropdown:SetPoint("LEFT", tsLabel, "RIGHT", 5, -2)
tsDropdown:SetWidth(200)
UIDropDownMenu_SetWidth(tsDropdown, 200)
local timeFormats = {
    { text = "24-hour (HH:MM)", value = "[%H:%M]" },
    { text = "24-hour + Sec (HH:MM:SS)", value = "[%H:%M:%S]" },
    { text = "12-hour (hh:mm AM/PM)", value = "[%I:%M %p]" },
    { text = "12-hour + Sec (hh:mm:ss AM/PM)", value = "[%I:%M:%S %p]" },
}
UIDropDownMenu_SetText(tsDropdown, GetSetting("timestampFormat") or "[%H:%M]")
UIDropDownMenu_Initialize(tsDropdown, function(self, level, menuList)
    for _, opt in ipairs(timeFormats) do
        local info = UIDropDownMenu_CreateInfo()
        info.text = opt.text
        info.value = opt.value
        info.checked = GetSetting("timestampFormat") == opt.value
        info.func = function()
            SetSetting("timestampFormat", opt.value)
            UIDropDownMenu_SetText(tsDropdown, opt.text)
            if addon and addon.RefreshAll then
                addon:RefreshAll()
            end
        end
        UIDropDownMenu_AddButton(info)
    end
end)

local opacitySection = CreateFrame("Frame", nil, content, "InsetFrameTemplate3")
opacitySection:SetPoint("TOPLEFT", timeSection, "BOTTOMLEFT", 0, -40)
opacitySection:SetPoint("TOPRIGHT", timeSection, "BOTTOMRIGHT", 0, -40)
opacitySection:SetHeight(80)
local opacityLabel = opacitySection:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
opacityLabel:SetPoint("TOPLEFT", 20, -15)
opacityLabel:SetText("Background Opacity")

local opacitySlider = CreateFrame("Slider", "CN_OpacitySlider", opacitySection, "OptionsSliderTemplate")
opacitySlider:SetOrientation("HORIZONTAL")
opacitySlider:SetMinMaxValues(0, 100)
opacitySlider:SetValueStep(1)
opacitySlider:SetWidth(350)
opacitySlider:SetPoint("TOPLEFT", opacityLabel, "BOTTOMLEFT", 20, -15)
opacitySlider:SetObeyStepOnDrag(true)
opacitySlider:SetValue(GetSetting("opacity") or 30)
opacitySlider:SetScript("OnValueChanged", function(self, value)
    SetSetting("opacity", math.floor(value + 0.5))
    _G[self:GetName() .. "Text"]:SetText(GetSetting("opacity") .. "%")
    if addon and addon.RefreshAll then
        addon:RefreshAll()
    end
    if ChatterNatter and ChatterNatter.RefreshChatFrames then
        ChatterNatter:RefreshChatFrames()
    end
end)
_G[opacitySlider:GetName() .. "Low"]:SetText("0%")
_G[opacitySlider:GetName() .. "High"]:SetText("100%")
_G[opacitySlider:GetName() .. "Text"]:SetText((GetSetting("opacity") or 30) .. "%")

local inputBoxSection = CreateFrame("Frame", nil, content, "InsetFrameTemplate3")
inputBoxSection:SetPoint("TOPLEFT", opacitySection, "BOTTOMLEFT", 0, -40)
inputBoxSection:SetPoint("TOPRIGHT", opacitySection, "BOTTOMRIGHT", 0, -40)
inputBoxSection:SetHeight(80)
local inputLabel = inputBoxSection:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
inputLabel:SetPoint("TOPLEFT", 20, -15)
inputLabel:SetText("Chat Input Box")

local inputBoxCheckbox = CreateFrame("CheckButton", "CN_InputBoxCheckbox", inputBoxSection, "ChatConfigCheckButtonTemplate")
inputBoxCheckbox:SetPoint("TOPLEFT", inputLabel, "BOTTOMLEFT", 0, -15)
inputBoxCheckbox.Text:SetText("Move Chat Input Box to Top")
inputBoxCheckbox:SetChecked(GetSetting("inputBoxOnTop"))
inputBoxCheckbox:SetScript("OnClick", function(self)
    SetSetting("inputBoxOnTop", self:GetChecked())
    if addon and addon.ApplyInputBoxPosition then
        addon:ApplyInputBoxPosition()
    end
end)


-- Slash commands are handled by Core/SlashCommands.lua in modular system
-- Keep this for backward compatibility
if not SlashCmdList["CN"] then
    SLASH_CHATTERNATTER1 = "/chatternatter"
    SLASH_CHATTERNATTER2 = "/cn"
    SlashCmdList["CHATTERNATTER"] = function()
        if ChatterNatter and ChatterNatter.UI and ChatterNatter.UI.OpenSettings then
            ChatterNatter.UI:OpenSettings()
        else
            panel:Show()
        end
    end
end

-- Settings and copy icons are provided by MinimalistMode's custom tab bar.

