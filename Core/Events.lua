local addonName, ChatterNatter = ...

local historyTokenWrapped = false

local lastMidnightInstanceNoticeKey = nil

ChatterNatter.eventCallbacks = {}

function ChatterNatter:RegisterEventCallback(event, callbackName, callback)
    if not event or not callbackName or not callback then return end

    if not self.eventCallbacks[event] then
        self.eventCallbacks[event] = {}
        self.eventFrame:RegisterEvent(event)
    end

    self.eventCallbacks[event][callbackName] = callback
end

function ChatterNatter:UnregisterEventCallback(event, callbackName)
    if not self.eventCallbacks[event] then return end

    self.eventCallbacks[event][callbackName] = nil

    if not next(self.eventCallbacks[event]) then
        self.eventFrame:UnregisterEvent(event)
        self.eventCallbacks[event] = nil
    end
end

local function SetupSecretSafeHistoryToken()
    -- Disabled. Replacing Blizzard's ChatHistory_GetToken is itself the kind
    -- of write that taints the secure chat handler on Midnight-engine clients.
    -- It only existed to paper over errors caused by the (now removed)
    -- AddMessage replacement; Blizzard's own version handles secret values
    -- correctly when nothing upstream is tainted.
    do return end

    if historyTokenWrapped or type(ChatHistory_GetToken) ~= "function" then
        return
    end

    -- Replace Blizzard's implementation with a pcall-protected variant that
    -- never propagates errors from string operations on "secret" values.
    local function SafeLowerOrEmpty(v)
        if type(v) ~= "string" then
            return ""
        end
        local ok, lowered = pcall(string.lower, v)
        if ok and type(lowered) == "string" then
            return lowered
        end
        return ""
    end

    ChatHistory_GetToken = function(chatType, chatTarget, chanSender)
        -- NOTE: This intentionally does not call the original implementation.
        -- We only need a stable token; exact content is irrelevant, but we
        -- must avoid any unprotected string ops on potentially secret values.
        local t  = SafeLowerOrEmpty(chatType)
        local tg = SafeLowerOrEmpty(chatTarget)
        local cs = SafeLowerOrEmpty(chanSender)
        return t .. ";;" .. tg .. ";;" .. cs
    end

    historyTokenWrapped = true
end

local function MaybePrintMidnightInstanceNotice()
    if not (ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.HasSecretValues) then
        return
    end

    if type(IsInInstance) ~= "function" then
        return
    end

    local inInstance, instanceType = IsInInstance()
    if not inInstance then
        lastMidnightInstanceNoticeKey = nil
        return
    end

    local isGroupInstance =
        (instanceType == "party") or (instanceType == "raid") or (instanceType == "scenario") or
        (instanceType == "arena") or (instanceType == "pvp")

    if not isGroupInstance then
        return
    end

    local instanceName, _, _, _, _, _, _, instanceID = "", nil, nil, nil, nil, nil, nil, 0
    if type(GetInstanceInfo) == "function" then
        instanceName, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    end

    local key = tostring(instanceType) .. ":" .. tostring(instanceID or 0) .. ":" .. tostring(instanceName or "")
    if key == lastMidnightInstanceNoticeKey then
        return
    end
    lastMidnightInstanceNoticeKey = key

    if ChatterNatter:GetSetting("debug") then
        print("|cff00ff00ChatterNatter:|r Instance chat compatibility mode active.")
    end
end

local function OnEvent(self, event, ...)
    local arg1 = ...
    if event == "ADDON_LOADED" and arg1 == addonName then
        if ChatterNatter.VersionCompat then
            if ChatterNatter:GetSetting("debug") then
                print("|cff00ff00ChatterNatter|r: Running on " .. ChatterNatter.VersionCompat:GetVersionString())
            end
        end

        ChatterNatter:InitializeDatabase()

        if ChatterNatter.Skins and ChatterNatter.Skins.Initialize then
            pcall(ChatterNatter.Skins.Initialize, ChatterNatter.Skins)
        end

        if ChatterNatter.MessageStorage then
            ChatterNatter.MessageStorage:Initialize()
        end

        if ChatterNatter.AccountSettings then
            ChatterNatter.AccountSettings:Initialize()
        end

        if ChatterNatter.MediaManager then
            ChatterNatter.MediaManager:Initialize()
        end

        if ChatterNatter.ChatFrameMonitor then
            ChatterNatter.ChatFrameMonitor:Initialize()
        end

        -- Options > AddOns > ChatterNatter (a button that opens our window)
        if ChatterNatter.UI and ChatterNatter.UI.RegisterWithBlizzardSettings then
            pcall(ChatterNatter.UI.RegisterWithBlizzardSettings, ChatterNatter.UI)
        end

        print("|cff00ff00ChatterNatter|r version " .. ChatterNatter.version .. " loaded")

    elseif event == "PLAYER_ENTERING_WORLD" then
        SetupSecretSafeHistoryToken()
        MaybePrintMidnightInstanceNotice()
        pcall(ChatterNatter.InitializeAddMessageHooks, ChatterNatter)

        pcall(ChatterNatter.InitializeModules, ChatterNatter)

        C_Timer.After(1.5, function()
            pcall(ChatterNatter.RefreshAll, ChatterNatter)
        end)

        ChatterNatter.eventFrame:UnregisterEvent("PLAYER_ENTERING_WORLD")

        C_Timer.After(1, function()
            local incompatibleAddons = {
                "Prat-3.0", "BasicChatMods", "alaChat", "Chatter",
                "DejaChat", "ls_Glass", "XanChat", "MinimalistChat",
            }

            for _, incompatAddon in ipairs(incompatibleAddons) do
                local isLoaded = false
                local incompatTitle = incompatAddon

                if C_AddOns and C_AddOns.IsAddOnLoaded then
                    isLoaded = C_AddOns.IsAddOnLoaded(incompatAddon)
                    if isLoaded then
                        -- GetAddOnInfo is a plain function, not a method: passing
                        -- C_AddOns as arg 1 looks up an addon literally named
                        -- "C_AddOns". Title is the 2nd return, not the 1st.
                        local success, _, title = pcall(C_AddOns.GetAddOnInfo, incompatAddon)
                        if success and title and title ~= "" then
                            incompatTitle = title
                        end
                    end
                elseif _G.IsAddOnLoaded then
                    -- Classic-era clients: these globals were removed from retail
                    -- in 11.0, so this branch only runs where they still exist.
                    isLoaded = _G.IsAddOnLoaded(incompatAddon)
                    if isLoaded and _G.GetAddOnMetadata then
                        local title = _G.GetAddOnMetadata(incompatAddon, "Title")
                        if title and title ~= "" then
                            incompatTitle = title
                        end
                    end
                end

                if isLoaded then
                    local text = string.format("ChatterNatter detected an incompatible addon: %s. This may cause conflicts. Would you like to disable it?", incompatTitle)

                    if ChatterNatter.Dialogs and ChatterNatter.Dialogs.ShowConfirm then
                        ChatterNatter.Dialogs.ShowConfirm(
                            text,
                            DISABLE or "Disable",
                            IGNORE or "Ignore",
                            function()
                                if C_AddOns and C_AddOns.DisableAddOn then
                                    C_AddOns.DisableAddOn(incompatAddon)
                                else
                                    DisableAddOn(incompatAddon)
                                end
                                print("|cff00ff00ChatterNatter:|r Disabled " .. incompatTitle .. ". Please reload UI with /reload")
                            end
                        )
                    else
                        print("|cffff0000ChatterNatter Warning:|r " .. text)
                    end
                    break
                end
            end
        end)

        if ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.IsRetail then
            if ChatFrame_AddCommunitiesChannel and hooksecurefunc then
                hooksecurefunc("ChatFrame_AddCommunitiesChannel", function()
                    if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
                        C_Timer.After(0.1, function()
                            ChatterNatter.ChannelAbbreviations:RefreshAll()
                        end)
                    end
                end)
            end

            if ChatFrame_RemoveCommunitiesChannel and hooksecurefunc then
                hooksecurefunc("ChatFrame_RemoveCommunitiesChannel", function()
                    if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
                        C_Timer.After(0.1, function()
                            ChatterNatter.ChannelAbbreviations:RefreshAll()
                        end)
                    end
                end)
            end

            if ChatFrameUtil and ChatFrameUtil.AddCommunitiesChannel and hooksecurefunc then
                hooksecurefunc(ChatFrameUtil, "AddCommunitiesChannel", function()
                    if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
                        C_Timer.After(0.1, function()
                            ChatterNatter.ChannelAbbreviations:RefreshAll()
                        end)
                    end
                end)
            end

            if ChatFrameUtil and ChatFrameUtil.RemoveCommunitiesChannel and hooksecurefunc then
                hooksecurefunc(ChatFrameUtil, "RemoveCommunitiesChannel", function()
                    if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
                        C_Timer.After(0.1, function()
                            ChatterNatter.ChannelAbbreviations:RefreshAll()
                        end)
                    end
                end)
            end

            if C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex and hooksecurefunc then
                hooksecurefunc(C_ChatInfo, "SwapChatChannelsByChannelIndex", function()
                    if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
                        C_Timer.After(0.1, function()
                            ChatterNatter.ChannelAbbreviations:RefreshAll()
                        end)
                    end
                end)
            end
        end
    elseif event == "PLAYER_REPORT_SUBMITTED" then
        if ChatterNatter:GetSetting("debug") then
            print("|cff00ff00ChatterNatter:|r Player reported (message removal skipped in 12.0+)")
        end
    elseif event == "UPDATE_CHAT_WINDOWS" or event == "CHANNEL_UI_UPDATE" or event == "CHANNEL_LEFT" then
        if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.RefreshAll then
            C_Timer.After(0.1, function()
                ChatterNatter.ChannelAbbreviations:RefreshAll()
            end)
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_DIFFICULTY_CHANGED" then
        MaybePrintMidnightInstanceNotice()
        if ChatterNatter.ChannelAbbreviations and ChatterNatter.ChannelAbbreviations.QueueChatTypeFormatReapply then
            ChatterNatter.ChannelAbbreviations:QueueChatTypeFormatReapply()
        end
    end

    if ChatterNatter.eventCallbacks[event] then
        for callbackName, callback in pairs(ChatterNatter.eventCallbacks[event]) do
            local success, err = pcall(callback, event, ...)
            if not success and ChatterNatter:GetSetting("debug") then
                print("|cffff0000ChatterNatter:|r Event callback failed:", callbackName, tostring(err))
            end
        end
    end
end

ChatterNatter.eventFrame:RegisterEvent("ADDON_LOADED")
ChatterNatter.eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
ChatterNatter.eventFrame:RegisterEvent("PLAYER_REPORT_SUBMITTED")
ChatterNatter.eventFrame:RegisterEvent("UPDATE_CHAT_WINDOWS")
ChatterNatter.eventFrame:RegisterEvent("CHANNEL_UI_UPDATE")
ChatterNatter.eventFrame:RegisterEvent("CHANNEL_LEFT")
ChatterNatter.eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ChatterNatter.eventFrame:RegisterEvent("PLAYER_DIFFICULTY_CHANGED")
ChatterNatter.eventFrame:SetScript("OnEvent", OnEvent)
