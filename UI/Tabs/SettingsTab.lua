local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

--- Create Settings tab content (Account-wide settings management)
function UI:CreateSettingsTab(parent)
    local settingsLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    settingsLabel:SetPoint("TOPLEFT", 10, -10)
    settingsLabel:SetText("Account Settings")

    local description = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    description:SetPoint("TOPLEFT", settingsLabel, "BOTTOMLEFT", 0, -10)
    description:SetText("Manage account-wide settings and character-specific overrides.")
    description:SetWidth(500)
    description:SetJustifyH("LEFT")

    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -30, 10)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(scrollFrame:GetWidth() - 20, 1)
    scrollFrame:SetScrollChild(scrollChild)

    local yOffset = -10

    -- Account-Wide Settings Toggle Section
    local accountSectionLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    accountSectionLabel:SetPoint("TOPLEFT", 10, yOffset)
    accountSectionLabel:SetText("Account Settings")
    yOffset = yOffset - 25

    -- Enable account-wide settings checkbox
    local accountCheck = CreateFrame("CheckButton", nil, scrollChild, "ChatConfigCheckButtonTemplate")
    accountCheck:SetPoint("TOPLEFT", 10, yOffset)
    accountCheck.Text:SetText("Use account-wide settings (shared across all characters)")
    accountCheck:SetScript("OnClick", function(self)
        if ChatterNatter.AccountSettings then
            ChatterNatter.AccountSettings:ToggleAccountWideSettings(self:GetChecked())
        end
    end)
    yOffset = yOffset - 25

    -- Migrate button
    local migrateButton = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    migrateButton:SetPoint("TOPLEFT", 30, yOffset)
    migrateButton:SetSize(200, 25)
    if ChatterNatter.UI then
        ChatterNatter.UI:StyleSidebarButton(migrateButton)
    end
    local migrateButtonText = migrateButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    migrateButtonText:SetPoint("CENTER")
    migrateButtonText:SetText("Migrate to Account-wide")
    migrateButton:SetScript("OnClick", function()
        if ChatterNatter.AccountSettings then
            ChatterNatter.AccountSettings:MigrateToAccountWide()
        end
    end)

    local migrateHelp = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    migrateHelp:SetPoint("LEFT", migrateButton, "RIGHT", 10, 0)
    migrateHelp:SetText("Copy current character settings to account-wide")
    migrateHelp:SetWidth(250)
    migrateHelp:SetJustifyH("LEFT")
    migrateHelp:SetTextColor(0.7, 0.7, 0.7, 1)
    yOffset = yOffset - 35

    -- Reset Section
    local resetLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    resetLabel:SetPoint("TOPLEFT", 10, yOffset)
    resetLabel:SetText("Reset Settings")
    yOffset = yOffset - 25

    -- Reset Account-Wide Settings
    local resetAccountBtn = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    resetAccountBtn:SetPoint("TOPLEFT", 10, yOffset)
    resetAccountBtn:SetSize(220, 25)
    if ChatterNatter.UI then
        ChatterNatter.UI:StyleSidebarButton(resetAccountBtn)
    end
    local resetAccountBtnText = resetAccountBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetAccountBtnText:SetPoint("CENTER")
    resetAccountBtnText:SetText("Reset Account-Wide Settings")
    resetAccountBtn:SetScript("OnClick", function()
        StaticPopup_Show("CHATTERNATTER_RESET_ACCOUNT")
    end)

    local resetAccountDesc = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    resetAccountDesc:SetPoint("LEFT", resetAccountBtn, "RIGHT", 10, 0)
    resetAccountDesc:SetText("Reset all account-wide settings to defaults")
    resetAccountDesc:SetWidth(300)
    resetAccountDesc:SetJustifyH("LEFT")
    resetAccountDesc:SetTextColor(0.7, 0.7, 0.7, 1)
    yOffset = yOffset - 35

    -- Reset Character Overrides
    local resetCharBtn = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
    resetCharBtn:SetPoint("TOPLEFT", 10, yOffset)
    resetCharBtn:SetSize(220, 25)
    if ChatterNatter.UI then
        ChatterNatter.UI:StyleSidebarButton(resetCharBtn)
    end
    local resetCharBtnText = resetCharBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetCharBtnText:SetPoint("CENTER")
    resetCharBtnText:SetText("Reset Character Overrides")
    resetCharBtn:SetScript("OnClick", function()
        StaticPopup_Show("CHATTERNATTER_RESET_CHARACTER")
    end)

    local resetCharDesc = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    resetCharDesc:SetPoint("LEFT", resetCharBtn, "RIGHT", 10, 0)
    resetCharDesc:SetText("Reset this character's specific overrides")
    resetCharDesc:SetWidth(300)
    resetCharDesc:SetJustifyH("LEFT")
    resetCharDesc:SetTextColor(0.7, 0.7, 0.7, 1)
    yOffset = yOffset - 35

    -- Information Section
    local infoLabel = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    infoLabel:SetPoint("TOPLEFT", 10, yOffset)
    infoLabel:SetText("How It Works")
    yOffset = yOffset - 25

    local infoText = scrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    infoText:SetPoint("TOPLEFT", 10, yOffset)
    infoText:SetText([[Settings Priority Order:
1. Character-Specific Overrides (highest priority)
2. Account-Wide Settings
3. Default Values (lowest priority)

With account-wide settings enabled, changing a setting will apply it to all characters. You can still create character-specific overrides by using the migration or reset buttons above.

Settings are automatically saved when changed.]])
    infoText:SetWidth(550)
    infoText:SetJustifyH("LEFT")
    infoText:SetSpacing(3)
    infoText:SetTextColor(0.8, 0.8, 0.8, 1)
    yOffset = yOffset - 120

    scrollChild:SetHeight(math.abs(yOffset) + 20)

    -- Store references
    self.settingsControls = self.settingsControls or {}
    self.settingsControls.accountCheck = accountCheck
end

-- Create StaticPopup dialogs for reset confirmations
StaticPopupDialogs["CHATTERNATTER_RESET_ACCOUNT"] = {
    text = "Reset all account-wide settings to defaults?\n\nThis will affect all characters.",
    button1 = "Reset",
    button2 = "Cancel",
    OnAccept = function()
        if ChatterNatter.AccountSettings and ChatterNatter.AccountSettings.ResetAccountWide then
            ChatterNatter.AccountSettings:ResetAccountWide()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["CHATTERNATTER_RESET_CHARACTER"] = {
    text = "Reset this character's specific overrides?\n\nThis character will use account-wide settings after reset.",
    button1 = "Reset",
    button2 = "Cancel",
    OnAccept = function()
        if ChatterNatter.AccountSettings then
            ChatterNatter.AccountSettings:ResetCharacterOverrides()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}
