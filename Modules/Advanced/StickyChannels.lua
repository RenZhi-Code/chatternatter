local addonName, ChatterNatter = ...

-- Sticky Channels Module
-- Remembers the last channel you typed in and switches back to it automatically

local StickyChannels = {}
ChatterNatter:RegisterModule("StickyChannels", StickyChannels)

-- Store last channel for each chat frame
local lastChannels = {}

function StickyChannels:Initialize()
    self:RefreshAll()
end

function StickyChannels:EnableStickyChannels()
    -- Retail/Forever: never. This hooks the edit box's focus scripts (which
    -- run inside Blizzard's ActivateChat), writes functions onto the edit box
    -- and sets its chatType/tellTarget from addon code. A tainted chatType is
    -- read back by every send, which can block protected commands and break
    -- Battle.net whisper replies. Blizzard already keeps most chat types
    -- sticky on these clients.
    if ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient() then return end

    -- Hook into edit box show events
    for i = 1, NUM_CHAT_WINDOWS do
        local editBox = _G["ChatFrame" .. i .. "EditBox"]
        if editBox and not editBox.ChatterNatterStickyHooked then
            -- Hook when edit box is hidden (message sent)
            editBox:HookScript("OnEditFocusLost", function(self)
                self:StickyChannels_SaveChannel()
            end)

            -- Hook when edit box is shown
            editBox:HookScript("OnEditFocusGained", function(self)
                self:StickyChannels_RestoreChannel()
            end)

            editBox.StickyChannels_SaveChannel = function(self)
                if not ChatterNatter:GetSetting("enableStickyChannels") then return end

                local chatType = self:GetAttribute("chatType")
                local chatTarget = self:GetAttribute("tellTarget") or self:GetAttribute("channelTarget")

                if chatType and chatType ~= "SAY" then
                    local frameIndex = self:GetID()
                    lastChannels[frameIndex] = {
                        chatType = chatType,
                        chatTarget = chatTarget
                    }
                end
            end

            editBox.StickyChannels_RestoreChannel = function(self)
                if not ChatterNatter:GetSetting("enableStickyChannels") then return end
                if not self then return end

                local frameIndex = self:GetID()
                local lastChannel = lastChannels[frameIndex]

                if lastChannel and lastChannel.chatType then
                    -- Restore the channel
                    local chatFrame = self:GetParent()
                    if not chatFrame or not chatFrame.editBox then return end

                    -- Don't call ChatFrame_OpenChat, just set the attributes directly
                    self:SetAttribute("chatType", lastChannel.chatType)

                    if lastChannel.chatTarget then
                        if lastChannel.chatType == "WHISPER" then
                            self:SetAttribute("tellTarget", lastChannel.chatTarget)
                        elseif lastChannel.chatType == "CHANNEL" then
                            self:SetAttribute("channelTarget", lastChannel.chatTarget)
                        end
                    end

                    if ChatEdit_UpdateHeader then
                        pcall(ChatEdit_UpdateHeader, self)
                    elseif self.UpdateHeader then
                        pcall(self.UpdateHeader, self)
                    end
                end
            end

            editBox.ChatterNatterStickyHooked = true
        end
    end
end

function StickyChannels:DisableStickyChannels()
    -- Clear stored channels
    lastChannels = {}
end

function StickyChannels:RefreshAll()
    if ChatterNatter:GetSetting("enableStickyChannels") then
        self:EnableStickyChannels()
    else
        self:DisableStickyChannels()
    end
end

function StickyChannels:Disable()
    self:DisableStickyChannels()
end
