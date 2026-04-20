local addonName, ChatterNatter = ...

--- Line Spacing Module
-- Adjusts line spacing in chat frames

local LineSpacing = {}

--- Initialize Line Spacing
function LineSpacing:Initialize()
    self:RefreshAll()
end

function LineSpacing:RefreshAll()
    local spacing = ChatterNatter:GetSetting("lineSpacing")

    if type(spacing) ~= "number" then
        spacing = 0
    end

    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            chatFrame:SetSpacing(spacing)
        end
    end
end

--- Register this module
ChatterNatter:RegisterModule("LineSpacing", LineSpacing)
