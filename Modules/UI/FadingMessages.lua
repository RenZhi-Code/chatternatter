local addonName, ChatterNatter = ...

--- Fading Messages Module
-- Makes chat messages fade out over time

local FadingMessages = {}

--- Initialize Fading Messages
function FadingMessages:Initialize()
    self:RefreshAll()
end

function FadingMessages:RefreshAll()
    if ChatterNatter:GetSetting("enableFadingMessages") then
        self:EnableFading()
    else
        self:DisableFading()
    end
end

function FadingMessages:EnableFading()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            chatFrame:SetFading(true)
            local fadeTime = ChatterNatter:GetSetting("messageFadeTime") or 120
            if type(fadeTime) == "number" and fadeTime > 0 then
                chatFrame:SetTimeVisible(fadeTime)
            else
                chatFrame:SetTimeVisible(120)
            end
        end
    end
end

function FadingMessages:DisableFading()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            chatFrame:SetFading(false)
        end
    end
end

--- Register this module
ChatterNatter:RegisterModule("FadingMessages", FadingMessages)
