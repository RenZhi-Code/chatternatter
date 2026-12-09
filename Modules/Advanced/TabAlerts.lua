local addonName, ChatterNatter = ...

local TabAlerts = {}
ChatterNatter:RegisterModule("TabAlerts", TabAlerts)

function TabAlerts:Initialize()
    self:RefreshAll()
end

-- Patch 12+ note: these are post-hooks. They run after Blizzard's AddMessage
-- has already displayed the line and never touch the (possibly secret) text.
--
-- Retail 12.x / Forever: tabs are never written to and FCF_* functions are
-- never called from addon code (both taint Blizzard's dock and whisper
-- windows). A new line just marks the window unread; TabOverlays draws the
-- unread colour and the flash.
local SecureClient = ChatterNatter.IsSecureClient

-- "Only for whispers": is this line a whisper someone sent you?
-- Uses the event name where the client passes it (Retail/Forever), otherwise
-- the line's colour. Protected values are never compared.
local WHISPER_EVENTS = { CHAT_MSG_WHISPER = true, CHAT_MSG_BN_WHISPER = true }

local IsSecret = ChatterNatter.IsSecret
local AlertsOff = ChatterNatter.FrameUtils.AlertsOff

local function IsWhisperLine(event, r, g, b)
    if type(event) == "string" and not IsSecret(event) then
        return WHISPER_EVENTS[event] == true
    end
    if type(r) ~= "number" or IsSecret(r) or IsSecret(g) or IsSecret(b) then return false end
    for _, chatType in ipairs({ "WHISPER", "BN_WHISPER" }) do
        local info = ChatTypeInfo and ChatTypeInfo[chatType]
        if info and type(info.r) == "number"
            and math.abs(info.r - r) < 0.01 and math.abs(info.g - g) < 0.01 and math.abs(info.b - b) < 0.01 then
            return true
        end
    end
    return false
end

local function ShouldAlert(event, r, g, b)
    if not ChatterNatter:GetSetting("tabAlertWhispersOnly") then return true end
    return IsWhisperLine(event, r, g, b)
end

local markHooked = {}
local function EnableUnreadMarking()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame and not markHooked[chatFrame] then
            markHooked[chatFrame] = true
            -- Observer args: frame, text, r, g, b, chatTypeID, accessID, typeID, event
            ChatterNatter:HookAddMessagePost(chatFrame, function(self, _, r, g, b, _, _, _, event)
                if not (ChatterNatter:GetSetting("enableTabFlashing") or ChatterNatter:GetSetting("enableTabColorChange")) then
                    return
                end
                if not ShouldAlert(event, r, g, b) then return end
                local overlays = ChatterNatter.TabOverlays
                if overlays and overlays.MarkUnread then overlays:MarkUnread(self) end
            end)
        end
    end
end

function TabAlerts:EnableTabFlashing()
    if SecureClient() then return EnableUnreadMarking() end
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame and not chatFrame.ChatterNatter_TabFlashHooked then
            ChatterNatter:HookAddMessagePost(chatFrame, function(self, text, r, g, b)
                if ChatterNatter:GetSetting("enableTabFlashing") and ShouldAlert(nil, r, g, b) and not AlertsOff(self) then
                    if SELECTED_CHAT_FRAME ~= self and FCF_StartAlertFlash then
                        pcall(FCF_StartAlertFlash, self)
                    end
                end
            end)
            chatFrame.ChatterNatter_TabFlashHooked = true
        end
    end
end

function TabAlerts:EnableTabColorChange()
    if SecureClient() then return EnableUnreadMarking() end
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame and chatFrame.tab then
            local tab = chatFrame.tab

            if not tab.ChatterNatter_OriginalColor then
                local tabText = ChatterNatter.FrameUtils and ChatterNatter.FrameUtils:SafeGet(tab, "Text") or tab.Text
                if tabText then
                    local r, g, b = tabText:GetTextColor()
                    tab.ChatterNatter_OriginalColor = {
                        r = r or 0.5,
                        g = g or 0.5,
                        b = b or 0.5
                    }
                else
                    tab.ChatterNatter_OriginalColor = {r = 0.5, g = 0.5, b = 0.5}
                end
            end

            if not chatFrame.ChatterNatter_TabColorHooked then
                ChatterNatter:HookAddMessagePost(chatFrame, function(self, text, r, g, b)
                    if ChatterNatter:GetSetting("enableTabColorChange") and ShouldAlert(nil, r, g, b) and not AlertsOff(self) then
                        if SELECTED_CHAT_FRAME ~= self and self.tab then
                            -- Change tab color to bright yellow (with nil check)
                            local tabText = ChatterNatter.FrameUtils and ChatterNatter.FrameUtils:SafeGet(self.tab, "Text") or self.tab.Text
                            if tabText then
                                tabText:SetTextColor(1.0, 1.0, 0.0)
                                self.tab.hasUnread = true
                            end
                        end
                    end
                end)

                chatFrame.ChatterNatter_TabColorHooked = true
            end

            -- Hook tab click to restore original color
            tab:HookScript("OnClick", function(self)
                if self.hasUnread then
                    -- Restore original color (with nil check)
                    local tabText = ChatterNatter.FrameUtils and ChatterNatter.FrameUtils:SafeGet(self, "Text") or self.Text
                    if tabText and self.ChatterNatter_OriginalColor then
                        tabText:SetTextColor(self.ChatterNatter_OriginalColor.r or 0.5,
                                               self.ChatterNatter_OriginalColor.g or 0.5,
                                               self.ChatterNatter_OriginalColor.b or 0.5)
                    end
                    self.hasUnread = false
                end
            end)
        end
    end
end

function TabAlerts:RefreshAll()
    if ChatterNatter:GetSetting("enableTabFlashing") then
        self:EnableTabFlashing()
    end

    if ChatterNatter:GetSetting("enableTabColorChange") then
        self:EnableTabColorChange()
    end
end
