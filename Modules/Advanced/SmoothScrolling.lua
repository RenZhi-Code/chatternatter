local addonName, ChatterNatter = ...

local SmoothScrolling = {}
ChatterNatter:RegisterModule("SmoothScrolling", SmoothScrolling)

local SCROLL_SPEED = 3  -- Lines per scroll
local SMOOTH_DURATION = 0.15  -- Seconds for smooth animation

function SmoothScrolling:Initialize()
    self:RefreshAll()
end

function SmoothScrolling:EnableSmoothScrolling(chatFrame)
    if not chatFrame then return end

    if not chatFrame.smoothScrollFrame then
        chatFrame.smoothScrollFrame = CreateFrame("Frame")
        chatFrame.smoothScrollTarget = 0
        chatFrame.smoothScrollCurrent = 0
    end

    -- Enable mouse wheel
    chatFrame:EnableMouseWheel(true)

    -- Hook mouse wheel with enhanced controls
    chatFrame:SetScript("OnMouseWheel", function(self, delta)
        if not ChatterNatter:GetSetting("enableSmoothScrolling") then
            -- Fallback to default scrolling
            if delta > 0 then
                self:ScrollUp()
            else
                self:ScrollDown()
            end
            return
        end

        local multiplier = 1
        if IsShiftKeyDown() then
            multiplier = 1000
        elseif IsControlKeyDown() then
            multiplier = 5
        end

        local scrollAmount = SCROLL_SPEED * delta * multiplier
        self.smoothScrollTarget = (self.smoothScrollTarget or 0) + scrollAmount

        local maxScroll = self:GetNumMessages()
        if self.smoothScrollTarget > maxScroll then
            self.smoothScrollTarget = maxScroll
        elseif self.smoothScrollTarget < 0 then
            self.smoothScrollTarget = 0
        end

        -- Start animation
        if not self.smoothScrollFrame.isAnimating then
            self.smoothScrollFrame.isAnimating = true
            self.smoothScrollCurrent = self:GetScrollOffset() or 0
            self.smoothScrollFrame:SetScript("OnUpdate", function(frame, elapsed)
                SmoothScrolling:OnUpdate(self, elapsed)
            end)
        end
    end)
end

function SmoothScrolling:OnUpdate(chatFrame, elapsed)
    if not chatFrame then return end

    local current = chatFrame.smoothScrollCurrent or 0
    local target = chatFrame.smoothScrollTarget or 0

    -- Calculate smooth interpolation
    local diff = target - current
    local step = diff * (elapsed / SMOOTH_DURATION)

    if math.abs(diff) < 0.1 then
        -- Close enough, snap to target
        chatFrame.smoothScrollCurrent = target
        chatFrame:SetScrollOffset(math.floor(target))
        chatFrame.smoothScrollFrame.isAnimating = false
        chatFrame.smoothScrollFrame:SetScript("OnUpdate", nil)
    else
        -- Continue animation
        current = current + step
        chatFrame.smoothScrollCurrent = current
        chatFrame:SetScrollOffset(math.floor(current))
    end
end

function SmoothScrolling:RefreshAll()
    if ChatterNatter:GetSetting("enableSmoothScrolling") then
        for i = 1, NUM_CHAT_WINDOWS do
            local chatFrame = _G["ChatFrame" .. i]
            if chatFrame then
                self:EnableSmoothScrolling(chatFrame)
            end
        end
    else
        -- Stop the animation only. Do NOT disable the mouse wheel: that broke
        -- wheel scrolling on every chat frame (including ones smooth scrolling
        -- never touched, and the display engine's wheel on Retail/Forever).
        -- A frame that had smooth scrolling keeps its handler, which already
        -- falls back to plain ScrollUp/ScrollDown while the setting is off.
        for i = 1, NUM_CHAT_WINDOWS do
            local chatFrame = _G["ChatFrame" .. i]
            if chatFrame then
                if chatFrame.smoothScrollFrame then
                    chatFrame.smoothScrollFrame:SetScript("OnUpdate", nil)
                end
            end
        end
    end
end
