local addonName, ChatterNatter = ...

local TabAlerts = {}
ChatterNatter:RegisterModule("TabAlerts", TabAlerts)

function TabAlerts:Initialize()
    self:RefreshAll()
end

function TabAlerts:EnableTabFlashing()
    -- Patch 12+: AddMessage hooks taint the chat path (secret values); skip
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        return
    end
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame and not chatFrame.ChatterNatter_TabFlashHooked then
            hooksecurefunc(chatFrame, "AddMessage", function(self, text, ...)
                if ChatterNatter:GetSetting("enableTabFlashing") then
                    if SELECTED_CHAT_FRAME ~= self then
                        FCF_StartAlertFlash(self)
                    end
                end
            end)
            chatFrame.ChatterNatter_TabFlashHooked = true
        end
    end
end

function TabAlerts:EnableTabColorChange()
    -- Patch 12+: AddMessage hooks taint the chat path (secret values); skip
    if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues then
        return
    end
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
                hooksecurefunc(chatFrame, "AddMessage", function(self, text, ...)
                    if ChatterNatter:GetSetting("enableTabColorChange") then
                        if SELECTED_CHAT_FRAME ~= self and self.tab then
                            -- Change tab color to bright yellow (with nil check)
                            local tabText = ChatterNatter.FrameUtils and ChatterNatter.FrameUtils:SafeGet(self.tab, "Text") or self.tab.Text
                            if tabText then
                                tabText:SetTextColor(1.0, 1.0, 0.0)
                                -- Set flag for restoration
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
