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
    elseif _G.ChatterNatterConfigPanel then
        -- Fallback: try to open legacy config panel
        _G.ChatterNatterConfigPanel:Show()
    else
        print("|cffff0000ChatterNatter:|r UI module not loaded.")
        print("  ChatterNatter.UI = " .. tostring(ChatterNatter.UI))
        print("  ChatterNatter.Settings = " .. tostring(ChatterNatter.Settings))
        print("  Please reload UI with /reload")
    end
end

-- Reload UI command
SLASH_RL1 = "/rl"
SLASH_RL2 = "/reload"
SlashCmdList["RL"] = function()
    ReloadUI()
end
