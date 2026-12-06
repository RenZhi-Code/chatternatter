local addonName, ChatterNatter = ...

-- Resizable Chat Windows Module
-- Allows players to resize and reposition chat frames
local ResizableWindows = {}
ChatterNatter:RegisterModule("ResizableWindows", ResizableWindows)

-- Storage for resize widgets
local resizeWidgets = {}
local MIN_WIDTH = 240
local MIN_HEIGHT = 120

function ResizableWindows:Initialize()
    if not ChatterNatter:GetSetting("enableResizableWindows") then
        return
    end

    -- Clear any previously saved layouts for non-primary frames.
    -- These frames are now anchored to ChatFrame1 via SetAllPoints,
    -- so individual saved positions would conflict.
    if ChatterNatterDB and ChatterNatterDB.chatFrameLayouts then
        for i = 2, NUM_CHAT_WINDOWS do
            ChatterNatterDB.chatFrameLayouts[i] = nil
        end
    end

    -- Add resize capability to chat frames (only ChatFrame1)
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            self:MakeChatFrameResizable(chatFrame, i)
        end
    end
end

-- Make a chat frame resizable
function ResizableWindows:MakeChatFrameResizable(chatFrame, frameIndex)
    if not chatFrame or ChatterNatter.GetMark(chatFrame, "ChatterNatter_Resizable") then
        return -- Already made resizable
    end

    -- Non-primary frames are anchored to ChatFrame1 via SetAllPoints
    -- in EnableTabStyle. Making them individually movable would fight
    -- that anchoring and cause frames to appear in the wrong position.
    if frameIndex > 1 then
        return
    end

    -- Mark as resizable
    ChatterNatter.SetMark(chatFrame, "ChatterNatter_Resizable", true)

    -- Make the frame movable and resizable
    chatFrame:SetMovable(true)
    chatFrame:SetResizable(true)
    chatFrame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT)
    chatFrame:SetClampedToScreen(true)

    -- Create resize widget (bottom-right corner)
    local resizeButton = CreateFrame("Button", "ChatterNatter_ResizeButton" .. frameIndex, chatFrame)
    resizeButton:SetSize(16, 16)
    resizeButton:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", -4, 4)
    resizeButton:EnableMouse(true)
    resizeButton:RegisterForDrag("LeftButton")

    local texture = resizeButton:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(0.5, 0.5, 0.5, 0.5)

    -- Resize behavior
    resizeButton:SetScript("OnDragStart", function()
        chatFrame:StartSizing("BOTTOMRIGHT")
    end)

    resizeButton:SetScript("OnDragStop", function()
        chatFrame:StopMovingOrSizing()
        self:SaveChatFrameSize(chatFrame, frameIndex)
    end)

    -- Make title bar draggable for moving.
    -- Retail/Forever: NOT done - it replaces Blizzard's own tab drag scripts
    -- (drag to undock/reorder), which breaks the secure dock and whisper
    -- windows. Blizzard's tab drag already moves windows there.
    local secureClient = ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()
    if not secureClient and not ChatterNatter.GetMark(chatFrame, "ChatterNatter_DragHandle") then
        -- Use the chat tab as drag handle
        local tab = _G["ChatFrame" .. frameIndex .. "Tab"]
        if tab then
            tab:SetScript("OnDragStart", function(self)
                if not ChatterNatter:GetSetting("lockChatFrames") then
                    chatFrame:StartMoving()
                end
            end)

            tab:SetScript("OnDragStop", function(self)
                chatFrame:StopMovingOrSizing()
                ResizableWindows:SaveChatFramePosition(chatFrame, frameIndex)
            end)

            tab:RegisterForDrag("LeftButton")
            ChatterNatter.SetMark(chatFrame, "ChatterNatter_DragHandle", tab)
        end
    end

    resizeWidgets[frameIndex] = resizeButton

    -- Load saved size and position
    self:LoadChatFrameLayout(chatFrame, frameIndex)

    self:UpdateResizeWidgetVisibility()
end

-- Persist the frame's layout in Blizzard's own chat-window store.
-- Blizzard restores chat window position/size itself on login
-- (FCF_RestorePositionAndDimensions). If we only save to our own DB,
-- Blizzard puts the OLD layout back and the user's change is lost.
local IsSecureClient = ChatterNatter.IsSecureClient

local function SaveToBlizzard(chatFrame)
    -- Retail/Forever: FCF_* calls from addon code taint the dock, and the
    -- size there is owned by Edit Mode anyway (see ReapplySecureSize).
    if IsSecureClient() then return false end
    if FCF_SavePositionAndDimensions then
        pcall(FCF_SavePositionAndDimensions, chatFrame)
        return true
    end
    return false
end

-- Save chat frame size to settings
function ResizableWindows:SaveChatFrameSize(chatFrame, frameIndex)
    if not chatFrame then return end
    SaveToBlizzard(chatFrame)

    local width, height = chatFrame:GetSize()

    if not ChatterNatterDB.chatFrameLayouts then
        ChatterNatterDB.chatFrameLayouts = {}
    end

    if not ChatterNatterDB.chatFrameLayouts[frameIndex] then
        ChatterNatterDB.chatFrameLayouts[frameIndex] = {}
    end

    ChatterNatterDB.chatFrameLayouts[frameIndex].width = width
    ChatterNatterDB.chatFrameLayouts[frameIndex].height = height
end

-- Save chat frame position to settings
function ResizableWindows:SaveChatFramePosition(chatFrame, frameIndex)
    if not chatFrame then return end
    SaveToBlizzard(chatFrame)

    local point, relativeTo, relativePoint, xOffset, yOffset = chatFrame:GetPoint(1)

    if not ChatterNatterDB.chatFrameLayouts then
        ChatterNatterDB.chatFrameLayouts = {}
    end

    if not ChatterNatterDB.chatFrameLayouts[frameIndex] then
        ChatterNatterDB.chatFrameLayouts[frameIndex] = {}
    end

    ChatterNatterDB.chatFrameLayouts[frameIndex].point = point
    ChatterNatterDB.chatFrameLayouts[frameIndex].relativeTo = relativeTo and relativeTo:GetName() or "UIParent"
    ChatterNatterDB.chatFrameLayouts[frameIndex].relativePoint = relativePoint
    ChatterNatterDB.chatFrameLayouts[frameIndex].xOffset = xOffset
    ChatterNatterDB.chatFrameLayouts[frameIndex].yOffset = yOffset
end

-- Load saved chat frame layout
function ResizableWindows:LoadChatFrameLayout(chatFrame, frameIndex)
    if not chatFrame or not ChatterNatterDB.chatFrameLayouts or not ChatterNatterDB.chatFrameLayouts[frameIndex] then
        return
    end

    -- Retail/Forever: ChatFrame1 is an Edit Mode window. Edit Mode applies
    -- the layout's width/height on every load, after us, which undid the
    -- handle's size. Re-apply only our saved SIZE once Edit Mode is done;
    -- position stays with Blizzard (tab drag / Edit Mode).
    if IsSecureClient() then
        self:WatchSecureSize(chatFrame, frameIndex)
        return
    end

    -- Classic: Blizzard owns the layout when it can save it: it restores
    -- position and size on login. Re-applying our copy here would overwrite
    -- a newer Blizzard layout with a stale one. Our copy is only a fallback
    -- for clients without it.
    if FCF_SavePositionAndDimensions then
        return
    end

    local layout = ChatterNatterDB.chatFrameLayouts[frameIndex]

    -- Restore size
    if layout.width and layout.height then
        chatFrame:SetSize(layout.width, layout.height)
    end

    -- Restore position
    if layout.point then
        chatFrame:ClearAllPoints()
        local relativeTo = _G[layout.relativeTo] or UIParent
        chatFrame:SetPoint(
            layout.point,
            relativeTo,
            layout.relativePoint or layout.point,
            layout.xOffset or 0,
            layout.yOffset or 0
        )
    end
end

-- Retail/Forever: put the handle's saved size back after Edit Mode
-- applies its layout (login, reload, layout switch, UI scale change).
function ResizableWindows:ReapplySecureSize(chatFrame, frameIndex)
    local layouts = ChatterNatterDB and ChatterNatterDB.chatFrameLayouts
    local layout = layouts and layouts[frameIndex]
    if not layout or not layout.width or not layout.height then return end
    -- Don't fight Edit Mode while the user is editing in it.
    if EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive
        and EditModeManagerFrame:IsEditModeActive() then
        return
    end
    local w, h = chatFrame:GetSize()
    if math.abs((w or 0) - layout.width) > 0.5 or math.abs((h or 0) - layout.height) > 0.5 then
        chatFrame:SetSize(layout.width, layout.height)
    end
end

function ResizableWindows:WatchSecureSize(chatFrame, frameIndex)
    local function reapply()
        self:ReapplySecureSize(chatFrame, frameIndex)
    end
    reapply()
    if self._secureSizeWatcher then return end
    local watcher = CreateFrame("Frame")
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED",
                          "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        pcall(watcher.RegisterEvent, watcher, ev)
    end
    watcher:SetScript("OnEvent", function()
        -- Edit Mode applies its layout in the same frame as these events;
        -- run after it, and once more in case it defers.
        C_Timer.After(0, reapply)
        C_Timer.After(1, reapply)
    end)
    self._secureSizeWatcher = watcher
end

-- Update visibility of resize widgets based on lock setting
function ResizableWindows:UpdateResizeWidgetVisibility()
    local locked = ChatterNatter:GetSetting("lockChatFrames")

    for frameIndex, widget in pairs(resizeWidgets) do
        if widget then
            widget:SetShown(not locked)
        end
    end
end

-- Reset all chat frames to default layout
function ResizableWindows:ResetAllLayouts()
    ChatterNatterDB.chatFrameLayouts = {}

    -- Retail/Forever: FCF_* calls from addon code taint the dock (whisper
    -- windows then break). Only ChatterNatter's saved sizes are cleared.
    if IsSecureClient() then
        print("|cff00ff00ChatterNatter|r: Saved chat window sizes cleared. To reset position and size, use Edit Mode (Esc > Edit Mode) or right-click a chat tab.")
        return
    end

    if FCF_ResetChatWindows then
        FCF_ResetChatWindows()
    end

    print("|cff00ff00ChatterNatter|r: Chat window layouts reset to defaults")
end

SlashCmdList["CHATTERNATTER_RESETWINDOWS"] = function()
    ResizableWindows:ResetAllLayouts()
end
SLASH_CHATTERNATTER_RESETWINDOWS1 = "/cnresetwindows"

return ResizableWindows
