local addonName, ChatterNatter = ...

-- All addon settings managed via /cn settings UI
-- Keeping these commands minimal per user request

-- Main command to open settings
SLASH_CN1 = "/cn"
SLASH_CN2 = "/chatternatter"
SlashCmdList["CN"] = function(msg)
    local rawMsg = tostring(msg or "")
    local lowerMsg = rawMsg:lower()

    local args = {strsplit(" ", lowerMsg)}
    local command = args[1]

    if command == "help" then
        print("|cff00ff00ChatterNatter Commands:|r")
        print("  |cff00ffff/cn|r or |cff00ffff/cn settings|r - Open settings")
        print("  |cff00ffff/cn debug|r - Toggle debug logging")
        print("  |cff00ffff/cn engine|r on|off|status - Display engine (Retail/Forever)")
        print("  |cff00ffff/cn whispers|r (or |cff00ffff/cn w|r) - Open/close the whisper window")
        print("  |cff00ffff/cn search|r [words] - Search the current chat tab")
        print("  |cff00ffff/cn loot|r - Open/close the loot window")
        print("  |cff00ffff/clear|r (or |cff00ffff/cn clear|r) - Clear the current chat tab; |cff00ffff/clear all|r for every tab")
        print("  |cff00ffff/cn export|r / |cff00ffff/cn import|r - Share your settings as a code")
        print("  |cff00ffff/cn guildhistory|r - Force guild history restore now")
        print("  |cff00ffff/cn history|r - Show recent /cn commands")
        print("  |cff00ffff/cn !N|r - Re-run Nth most recent command (e.g. /cn !1)")
        print("  |cff00ffff/cn profile list|r - List profiles")
        print("  |cff00ffff/cn profile save NAME|r - Save current settings as profile")
        print("  |cff00ffff/cn profile load NAME|r - Apply profile (account scope)")
        print("  |cff00ffff/cn profile delete NAME|r - Delete profile")
        return
    end

    if not (command and command:sub(1, 1) == "!") then
        if ChatterNatter.CommandHistory and ChatterNatter.CommandHistory.Add then
            pcall(ChatterNatter.CommandHistory.Add, ChatterNatter.CommandHistory, rawMsg)
        end
    end

    if command and command:sub(1, 1) == "!" then
        local n = tonumber(command:sub(2))
        if ChatterNatter.CommandHistory and ChatterNatter.CommandHistory.GetFromEnd then
            local previous = ChatterNatter.CommandHistory:GetFromEnd(n)
            if previous then
                SlashCmdList["CN"](previous)
            else
                print("|cffff0000ChatterNatter:|r No history entry for !" .. tostring(n))
            end
        end
        return
    end

    if command == "whispers" or command == "whisper" or command == "w" then
        if ChatterNatter.WhisperWindow then
            ChatterNatter.WhisperWindow:Toggle()
        end
        return
    end

    if command == "search" or command == "find" or command == "s" then
        local query = rawMsg:gsub("^%s*%S+%s*", "")
        if ChatterNatter.ChatSearch then ChatterNatter.ChatSearch:Open(nil, query) end
        return
    end

    if command == "level" or command == "lvl" then
        local name = rawMsg:gsub("^%s*%S+%s*", "")
        if ChatterNatter.ChatExtras and ChatterNatter.ChatExtras.Describe then
            ChatterNatter.ChatExtras:Describe(name)
        end
        return
    end

    if command == "flashtest" then
        local t = ChatterNatter.TabOverlays
        if t and t.Test and ChatterNatter:IsSecureChatClient() then
            t:Test()
        else
            print("|cff00ff00ChatterNatter:|r On this game version the tabs flash with Blizzard's own flash.")
        end
        return
    end

    if command == "history" then
        local h = ChatterNatter.PerFrameHistory
        if h and h.Report then h:Report() end
        return
    end

    if command == "clear" then
        if ChatterNatter.ChatTools then
            ChatterNatter.ChatTools:Clear(args[2])
        else
            print("|cffff0000ChatterNatter:|r /clear isn't loaded yet. New addon files only load when the game starts: exit WoW completely and start it again (a /reload isn't enough).")
        end
        return
    end

    if command == "loot" then
        if ChatterNatter.LootTracker then ChatterNatter.LootTracker:Toggle() end
        return
    end

    if command == "export" then
        if ChatterNatter.UI and ChatterNatter.UI.ShowExportDialog then ChatterNatter.UI:ShowExportDialog() end
        return
    end

    if command == "import" then
        if ChatterNatter.UI and ChatterNatter.UI.ShowImportDialog then ChatterNatter.UI:ShowImportDialog() end
        return
    end

    if command == "history" then
        local list = (ChatterNatter.CommandHistory and ChatterNatter.CommandHistory.List and ChatterNatter.CommandHistory:List()) or {}
        print("|cff00ff00ChatterNatter|r /cn history:")
        local count = 0
        for i = #list, 1, -1 do
            count = count + 1
            print("  !" .. count .. "  " .. tostring(list[i]))
            if count >= 10 then
                break
            end
        end
        if count == 0 then
            print("  (empty)")
        end
        return
    end

    if command == "profile" then
        local sub = args[2]
        local name = rawMsg:gsub("^%s*[Pp][Rr][Oo][Ff][Ii][Ll][Ee]%s+%S+%s*", "")
        name = name:gsub("^%s+", ""):gsub("%s+$", "")

        if not (ChatterNatter.Profiles) then
            print("|cffff0000ChatterNatter:|r Profiles system not loaded.")
            return
        end

        if sub == "list" or sub == "ls" then
            local names = ChatterNatter.Profiles:List()
            print("|cff00ff00ChatterNatter|r Profiles:")
            if #names == 0 then
                print("  (none)")
            else
                for _, n in ipairs(names) do
                    local marker = (ChatterNatterDB and ChatterNatterDB.activeProfile == n) and " *" or ""
                    print("  " .. n .. marker)
                end
            end
            return
        end

        if sub == "save" then
            local ok, err = ChatterNatter.Profiles:Save(name)
            if ok then
                print("|cff00ff00ChatterNatter|r Saved profile: " .. name)
            else
                print("|cffff0000ChatterNatter:|r " .. tostring(err))
            end
            return
        end

        if sub == "load" or sub == "apply" then
            local ok, err = ChatterNatter.Profiles:Apply(name, "account")
            if ok then
                print("|cff00ff00ChatterNatter|r Loaded profile: " .. name)
            else
                print("|cffff0000ChatterNatter:|r " .. tostring(err))
            end
            return
        end

        if sub == "delete" or sub == "del" or sub == "rm" then
            local ok, err = ChatterNatter.Profiles:Delete(name)
            if ok then
                print("|cff00ff00ChatterNatter|r Deleted profile: " .. name)
            else
                print("|cffff0000ChatterNatter:|r " .. tostring(err))
            end
            return
        end

        print("|cffff0000ChatterNatter:|r Unknown profile command. Try: /cn profile list|save|load|delete")
        return
    end

    if command == "hookcheck" then
        print("addMessageHooksInitialized: " .. tostring(ChatterNatter.addMessageHooksInitialized))
        print("NUM_CHAT_WINDOWS: " .. tostring(NUM_CHAT_WINDOWS))
        for i = 1, NUM_CHAT_WINDOWS do
            local f = _G["ChatFrame" .. i]
            if f then
                local hooked = f.ChatterNatter_OriginalAddMessage ~= nil
                local isHook = f.AddMessage ~= f.ChatterNatter_OriginalAddMessage
                print("  ChatFrame" .. i .. ": hooked=" .. tostring(hooked) .. " addMsg~=orig=" .. tostring(isHook))
            end
        end
        print("CHAT_INSTANCE_CHAT_GET: " .. tostring(CHAT_INSTANCE_CHAT_GET))
        print("CHAT_INSTANCE_CHAT_LEADER_GET: " .. tostring(CHAT_INSTANCE_CHAT_LEADER_GET))
        return
    end

    if command == "engine" then
        local engine = ChatterNatter.DisplayEngine
        local sub = args[2]
        if not (ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()) then
            print("|cff00ff00ChatterNatter:|r The display engine is only used on Retail/Forever. This client edits chat directly.")
            return
        end
        if sub == "on" or sub == "off" then
            ChatterNatter:SetSetting("useDisplayEngine", sub == "on")
            if ChatterNatter.RefreshAll then pcall(ChatterNatter.RefreshAll, ChatterNatter) end
        end
        local conflict = engine and engine.GetConflict and engine:GetConflict()
        local active = engine and engine.IsActive and engine:IsActive()
        print("|cff00ff00ChatterNatter|r display engine: " .. (active and "|cff00ff00ACTIVE|r" or "|cffff8800OFF|r")
            .. "  (setting: " .. tostring(ChatterNatter:GetSetting("useDisplayEngine") ~= false) .. ")")
        if conflict then
            print("  Blocked because " .. conflict .. " is loaded (it draws its own chat).")
        end
        return
    end

    if command == "debug" then
        local enabled = not ChatterNatter:GetSetting("debug")
        ChatterNatter:SetSetting("debug", enabled)
        print("|cff00ff00ChatterNatter|r Debug:", enabled and "ON" or "OFF")
        return
    end

    -- Default: Open settings
    if ChatterNatter.UI and ChatterNatter.UI.OpenSettings then
        ChatterNatter.UI:OpenSettings()
    elseif ChatterNatter.Settings and ChatterNatter.Settings.OpenSettingsPanel then
        ChatterNatter.Settings:OpenSettingsPanel()
    elseif Settings and Settings.OpenToCategory then
        Settings.OpenToCategory("ChatterNatter")
    else
        print("|cffff0000ChatterNatter:|r UI module not loaded.")
        print("  ChatterNatter.UI = " .. tostring(ChatterNatter.UI))
        print("  ChatterNatter.Settings = " .. tostring(ChatterNatter.Settings))
        print("  Please reload UI with /reload")
    end
end

-- Ask for a UI reload. Retail/Forever block addons from calling ReloadUI
-- (ADDON_ACTION_BLOCKED, even from a button click), so there we only tell
-- the player to type /reload themselves.
function ChatterNatter:RequestReload(reason)
    local secure = self.IsSecureChatClient and self:IsSecureChatClient()
    if not secure then
        ReloadUI()
        return
    end
    print("|cff00ff00ChatterNatter:|r " .. (reason and (reason .. " ") or "")
        .. "Type |cffffd100/reload|r to finish.")
end

-- /rl shortcut. /reload itself is the game's own command and is left alone:
-- taking it over would make it an addon call, which Retail/Forever block.
SLASH_CHATTERNATTERRL1 = "/rl"
SlashCmdList["CHATTERNATTERRL"] = function()
    ChatterNatter:RequestReload()
end
