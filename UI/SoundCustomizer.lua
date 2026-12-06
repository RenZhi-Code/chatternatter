local addonName, ChatterNatter = ...

local Customizer = {}
ChatterNatter.SoundCustomizer = Customizer

-- Default sounds with descriptions
local DEFAULT_SOUNDS = {
    {id = "whisper", name = "Whisper Received", soundID = 3081, description = "TellMessage"},
    {id = "mention", name = "Name Mentioned", soundID = 12867, description = "RaidWarning"},
    {id = "guild", name = "Guild Message", soundID = 8959, description = "MapPing"},
    {id = "party", name = "Party Message", soundID = 8959, description = "MapPing"},
    {id = "raid", name = "Raid Message", soundID = 8959, description = "MapPing"},
    {id = "system", name = "System Event", soundID = 3333, description = "QuestComplete"},
}

-- Sound order for display
local SOUND_ORDER = {"whisper", "mention", "guild", "party", "raid", "system"}

-- Initialize database with default values
function Customizer:InitializeDatabase()
    if not ChatterNatterDB.customSounds then
        ChatterNatterDB.customSounds = {}
    end
end

-- Create a row for a sound event
local function CreateSoundRow(parent, soundData, yOffset, onUpdate)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(600, 30)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, yOffset)

    -- Event name label
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", row, "LEFT", 0, 0)
    label:SetText(soundData.name)
    label:SetWidth(150)
    label:SetJustifyH("LEFT")

    -- Get current sound ID (custom or default)
    local currentSoundID = ChatterNatterDB.customSounds[soundData.id] or soundData.soundID

    -- Sound ID input
    local input = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    input:SetPoint("LEFT", label, "RIGHT", 10, 0)
    input:SetSize(80, 20)
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    input:SetMaxLetters(6)
    input:SetText(tostring(currentSoundID))
    input:SetScript("OnTextChanged", function(self)
        local soundID = tonumber(self:GetText())
        if soundID then
            ChatterNatterDB.customSounds[soundData.id] = soundID
            if onUpdate then onUpdate() end
        end
    end)
    input:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    input:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)

    -- Description label
    local desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("LEFT", input, "RIGHT", 10, 0)
    desc:SetText("|cff888888" .. soundData.description .. "|r")
    desc:SetWidth(100)
    desc:SetJustifyH("LEFT")

    -- Test button
    local testBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    testBtn:SetPoint("LEFT", desc, "RIGHT", 10, 0)
    testBtn:SetSize(60, 22)
    ChatterNatter.UI:StyleSidebarButton(testBtn)
    local testBtnText = testBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    testBtnText:SetPoint("CENTER")
    testBtnText:SetText("Test")
    testBtn:SetScript("OnClick", function()
        local soundID = tonumber(input:GetText())
        if soundID then
            PlaySound(soundID, "Master")
        end
    end)

    -- Reset button
    local resetBtn = CreateFrame("Button", nil, row, "BackdropTemplate")
    resetBtn:SetPoint("LEFT", testBtn, "RIGHT", 5, 0)
    resetBtn:SetSize(60, 22)
    ChatterNatter.UI:StyleSidebarButton(resetBtn)
    local resetBtnText = resetBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetBtnText:SetPoint("CENTER")
    resetBtnText:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        ChatterNatterDB.customSounds[soundData.id] = nil
        input:SetText(tostring(soundData.soundID))
        if onUpdate then onUpdate() end
    end)

    -- Info icon (tooltip with common sound IDs)
    local infoBtn = CreateFrame("Button", nil, row)
    infoBtn:SetSize(16, 16)
    infoBtn:SetPoint("LEFT", resetBtn, "RIGHT", 10, 0)
    infoBtn:SetNormalTexture("Interface\\Common\\help-i")
    infoBtn:SetHighlightTexture("Interface\\Common\\help-i")
    infoBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Common Sound IDs", 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("TellMessage: 3081", 0.7, 0.7, 1)
        GameTooltip:AddLine("RaidWarning: 12867", 0.7, 0.7, 1)
        GameTooltip:AddLine("MapPing: 8959", 0.7, 0.7, 1)
        GameTooltip:AddLine("QuestComplete: 3333", 0.7, 0.7, 1)
        GameTooltip:AddLine("AuctionWindowOpen: 5274", 0.7, 0.7, 1)
        GameTooltip:AddLine("ReadyCheck: 8960", 0.7, 0.7, 1)
        GameTooltip:AddLine("LevelUp: 888", 0.7, 0.7, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Enter any valid sound ID from WoW's sound library.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    infoBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    return row
end

-- Show the customizer window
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
    title:SetText("Sound Notification Customization")

    -- Subtitle
    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    subtitle:SetPoint("TOP", title, "BOTTOM", 0, -5)
    subtitle:SetText("Customize sound alerts for different chat events")

    -- Enable Sound Alerts checkbox
    local enableCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    enableCheck:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -75)
    enableCheck.Text:SetText("Enable Sound Alerts")
    enableCheck:SetChecked(ChatterNatter:GetSetting("enableSoundNotifications"))
    enableCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("enableSoundNotifications", self:GetChecked())
        if ChatterNatter.SoundNotifications and ChatterNatter.SoundNotifications.RefreshAll then
            ChatterNatter.SoundNotifications:RefreshAll()
        end
    end)

    -- Sound option checkboxes
    local INDENT_X = 30

    local soundWhisperCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    soundWhisperCheck:SetPoint("TOPLEFT", enableCheck, "BOTTOMLEFT", INDENT_X - 10, -5)
    soundWhisperCheck.Text:SetText("Alert on Whisper")
    soundWhisperCheck:SetChecked(ChatterNatter:GetSetting("soundOnWhisper"))
    soundWhisperCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundOnWhisper", self:GetChecked())
    end)

    local soundWhisperFirstCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    soundWhisperFirstCheck:SetPoint("TOPLEFT", soundWhisperCheck, "BOTTOMLEFT", 20, -5)
    soundWhisperFirstCheck.Text:SetText("Only for the first whisper (quiet until they've been silent 5 min)")
    soundWhisperFirstCheck:SetChecked(ChatterNatter:GetSetting("soundWhisperFirstOnly") == true)
    soundWhisperFirstCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundWhisperFirstOnly", self:GetChecked() and true or false)
    end)

    local soundMentionCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    soundMentionCheck:SetPoint("TOPLEFT", soundWhisperFirstCheck, "BOTTOMLEFT", -20, -5)
    soundMentionCheck.Text:SetText("Alert when Name Mentioned")
    soundMentionCheck:SetChecked(ChatterNatter:GetSetting("soundOnMention"))
    soundMentionCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundOnMention", self:GetChecked())
    end)

    local soundGuildCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    soundGuildCheck:SetPoint("TOPLEFT", soundMentionCheck, "BOTTOMLEFT", 0, -5)
    soundGuildCheck.Text:SetText("Alert on Guild Chat")
    soundGuildCheck:SetChecked(ChatterNatter:GetSetting("soundOnGuild"))
    soundGuildCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundOnGuild", self:GetChecked())
    end)

    local soundPartyCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    soundPartyCheck:SetPoint("TOPLEFT", soundGuildCheck, "BOTTOMLEFT", 0, -5)
    soundPartyCheck.Text:SetText("Alert on Party Chat")
    soundPartyCheck:SetChecked(ChatterNatter:GetSetting("soundOnParty"))
    soundPartyCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundOnParty", self:GetChecked())
    end)

    local soundRaidCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    soundRaidCheck:SetPoint("TOPLEFT", soundPartyCheck, "BOTTOMLEFT", 0, -5)
    soundRaidCheck.Text:SetText("Alert on Raid Chat")
    soundRaidCheck:SetChecked(ChatterNatter:GetSetting("soundOnRaid"))
    soundRaidCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundOnRaid", self:GetChecked())
    end)

    local ignoreSelfCheck = CreateFrame("CheckButton", nil, frame, "ChatConfigCheckButtonTemplate")
    ignoreSelfCheck:SetPoint("TOPLEFT", soundRaidCheck, "BOTTOMLEFT", 0, -5)
    ignoreSelfCheck.Text:SetText("Ignore My Own Messages")
    ignoreSelfCheck:SetChecked(ChatterNatter:GetSetting("soundIgnoreSelf") ~= false)
    ignoreSelfCheck:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting("soundIgnoreSelf", self:GetChecked())
    end)

    -- Scroll frame for sound events (anchor below the last checkbox to avoid overlap at different UI scales)
    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", ignoreSelfCheck, "BOTTOMLEFT", -(INDENT_X - 10), -25)
    scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 80)

    -- Instructions - positioned right above the scroll frame
    local instructions = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    instructions:SetPoint("BOTTOMLEFT", scrollFrame, "TOPLEFT", 0, 5)
    instructions:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
    instructions:SetJustifyH("LEFT")
    instructions:SetText("|cff888888Enter sound IDs, click Test to preview, hover ? for common sounds|r")

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    local scrollWidth = scrollFrame:GetWidth() - 20
    scrollChild:SetSize(scrollWidth, #SOUND_ORDER * 35)
    scrollFrame:SetScrollChild(scrollChild)

    local rows = {}

    local function updateAll()
        -- Currently nothing to update visually, but keeping pattern consistent
    end

    local yOffset = -5
    for i, soundId in ipairs(SOUND_ORDER) do
        -- Find sound data
        local soundData
        for _, sound in ipairs(DEFAULT_SOUNDS) do
            if sound.id == soundId then
                soundData = sound
                break
            end
        end

        if soundData then
            local row = CreateSoundRow(scrollChild, soundData, yOffset, updateAll)
            table.insert(rows, row)
            yOffset = yOffset - 35
        end
    end

    -- Help panel at bottom
    local helpPanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    helpPanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 40)
    helpPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 40)
    helpPanel:SetHeight(30)
    helpPanel:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 2, top = 2, right = 2, bottom = 2 }
    })
    helpPanel:SetBackdropColor(0, 0, 0, 0.5)
    helpPanel:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local helpText = helpPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    helpText:SetPoint("LEFT", helpPanel, "LEFT", 10, 0)
    helpText:SetPoint("RIGHT", helpPanel, "RIGHT", -10, 0)
    helpText:SetJustifyH("LEFT")
    helpText:SetText("|cffffcc00Tip:|r Find more sound IDs at wow.tools or use /fstack to inspect Blizzard UI sounds")

    -- Reset All button
    local resetAllBtn = CreateFrame("Button", nil, frame, "BackdropTemplate")
    resetAllBtn:SetPoint("BOTTOM", frame, "BOTTOM", 0, 10)
    resetAllBtn:SetSize(120, 25)
    ChatterNatter.UI:StyleSidebarButton(resetAllBtn)
    local resetAllBtnText = resetAllBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resetAllBtnText:SetPoint("CENTER")
    resetAllBtnText:SetText("Reset All")
    resetAllBtn:SetScript("OnClick", function()
        ChatterNatterDB.customSounds = {}

        -- Reload the UI
        frame:Hide()
        Customizer:Show(frame)
        frame:Show()
    end)
end

-- Get custom sound for event type
function Customizer:GetSoundForEvent(eventType)
    if ChatterNatterDB and ChatterNatterDB.customSounds and ChatterNatterDB.customSounds[eventType] then
        return ChatterNatterDB.customSounds[eventType]
    end

    for _, sound in ipairs(DEFAULT_SOUNDS) do
        if sound.id == eventType then
            return sound.soundID
        end
    end

    return nil
end
