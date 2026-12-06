local addonName, ChatterNatter = ...

--  Key bindings (Game Menu > Options > Keybindings > AddOns > ChatterNatter)
--  The bindings themselves are in Bindings.xml; this file names them and
--  does the work.

BINDING_HEADER_CHATTERNATTER       = "ChatterNatter"
BINDING_NAME_CHATTERNATTER_SEARCH  = "Search the current chat tab"
BINDING_NAME_CHATTERNATTER_COPY    = "Copy the current chat tab"
BINDING_NAME_CHATTERNATTER_WHISPERS = "Open / close the whisper window"
BINDING_NAME_CHATTERNATTER_LOOT    = "Open / close the loot window"
BINDING_NAME_CHATTERNATTER_BOTTOM  = "Scroll chat to the bottom"
BINDING_NAME_CHATTERNATTER_NEXTTAB = "Next chat tab (Classic only)"
BINDING_NAME_CHATTERNATTER_PREVTAB = "Previous chat tab (Classic only)"
BINDING_NAME_CHATTERNATTER_SETTINGS = "Open ChatterNatter settings"

local SecureClient = ChatterNatter.IsSecureClient

local function ActiveChatFrame()
    if GeneralDockManager and GeneralDockManager.selected then return GeneralDockManager.selected end
    if FCF_GetCurrentChatFrame then
        local ok, f = pcall(FCF_GetCurrentChatFrame)
        if ok and f then return f end
    end
    return SELECTED_DOCK_FRAME or DEFAULT_CHAT_FRAME or ChatFrame1
end

-- Classic only: on Retail/Forever selecting chat windows from addon code
-- breaks Blizzard's whisper tabs, so tabs are switched by clicking there.
local function CycleTab(step)
    if SecureClient() then
        print("|cff00ff00ChatterNatter:|r Switching tabs by key isn't possible on this game version (it would break whisper tabs). Click the tab instead.")
        return
    end
    local dock = GENERAL_CHAT_DOCK
    local list = dock and dock.DOCKED_CHAT_FRAMES
    if type(list) ~= "table" or #list < 2 or not FCF_SelectDockFrame then return end
    local current = ActiveChatFrame()
    local index = 1
    for i, f in ipairs(list) do
        if f == current then index = i end
    end
    for _ = 1, #list do
        index = ((index - 1 + step) % #list) + 1
        local f = list[index]
        local tab = f and _G[(f:GetName() or "") .. "Tab"]
        if f and (not tab or tab:IsShown()) then
            pcall(FCF_SelectDockFrame, f)
            return
        end
    end
end

local ACTIONS = {
    search = function()
        if ChatterNatter.ChatSearch then ChatterNatter.ChatSearch:Toggle() end
    end,
    copy = function()
        local cf = ActiveChatFrame()
        if ChatterNatter.CopyFeature and cf then ChatterNatter.CopyFeature:OpenForFrame(cf) end
    end,
    whispers = function()
        if ChatterNatter.WhisperWindow then ChatterNatter.WhisperWindow:Toggle() end
    end,
    loot = function()
        if ChatterNatter.LootTracker then ChatterNatter.LootTracker:Toggle() end
    end,
    bottom = function()
        local cf = ActiveChatFrame()
        if cf and cf.ScrollToBottom then pcall(cf.ScrollToBottom, cf) end
    end,
    nexttab = function() CycleTab(1) end,
    prevtab = function() CycleTab(-1) end,
    settings = function()
        if ChatterNatter.UI and ChatterNatter.UI.ToggleSettings then ChatterNatter.UI:ToggleSettings() end
    end,
}

function ChatterNatter_Binding(action)
    local fn = ACTIONS[action]
    if fn then
        local ok, err = pcall(fn)
        if not ok and ChatterNatter:GetSetting("debug") then
            print("|cffff0000ChatterNatter:|r key binding " .. tostring(action) .. ": " .. tostring(err))
        end
    end
end
