local addonName, ChatterNatter = ...

--- Channel Abbreviations

local ChannelAbbreviations = {}
local reapplyToken = 0

local CHAT_TYPE_FORMATS = {
    CHAT_GUILD_GET = "Guild",
    CHAT_OFFICER_GET = "Officer",
    CHAT_PARTY_GET = "Party",
    CHAT_PARTY_LEADER_GET = "Party",
    CHAT_RAID_GET = "Raid",
    CHAT_RAID_LEADER_GET = "Raid",
    CHAT_RAID_WARNING_GET = "Raid",
    CHAT_INSTANCE_CHAT_GET = "Instance",
    CHAT_INSTANCE_CHAT_LEADER_GET = "Instance",
    CHAT_BATTLEGROUND_GET = "Battleground",
    CHAT_BATTLEGROUND_LEADER_GET = "Battleground",
}

local CHANNEL_ABBREVIATIONS = {
    ["General"] = "|cffffffff[|r|cffffcc00GEN|r|cffffffff]|r",
    ["Trade"] = "|cffffffff[|r|cffff6b26T|r|cffffffff]|r",
    ["LocalDefense"] = "|cffffffff[|r|cffff0000LD|r|cffffffff]|r",
    ["LookingForGroup"] = "|cffffffff[|r|cffff8800LFG|r|cffffffff]|r",
    ["Guild"] = "|cffffffff[|r|cff40ff40G|r|cffffffff]|r",
    ["Officer"] = "|cffffffff[|r|cff40c040O|r|cffffffff]|r",
    ["Party"] = "|cffffffff[|r|cffaaaaffP|r|cffffffff]|r",
    ["Raid"] = "|cffffffff[|r|cffff7f00R|r|cffffffff]|r",
    ["Instance"] = "|cffffffff[|r|cffff7f00I|r|cffffffff]|r",
    ["Say"] = "|cffffffff[|r|cffffffffS|r|cffffffff]|r",
    ["Yell"] = "|cffffffff[|r|cffff2020Y|r|cffffffff]|r",
    ["Whisper"] = "|cffffffff[|r|cffff80ffW|r|cffffffff]|r",
    ["Emote"] = "|cffffffff[|r|cffffaa00E|r|cffffffff]|r",
    ["AFK"] = "|cffffffff[|r|cffffff00AFK|r|cffffffff]|r",
    ["DND"] = "|cffffffff[|r|cffff0000DND|r|cffffffff]|r",
    ["Battleground"] = "|cffffffff[|r|cffffaa00BG|r|cffffffff]|r",
    ["Battleground Leader"] = "|cffffffff[|r|cffffaa00BGL|r|cffffffff]|r",
    ["Arena"] = "|cffffffff[|r|cffff0000A|r|cffffffff]|r",
}

function ChannelAbbreviations:GetAbbreviation(channelName)
    if ChatterNatterDB and ChatterNatterDB.channelAbbreviations and ChatterNatterDB.channelAbbreviations[channelName] then
        local settings = ChatterNatterDB.channelAbbreviations[channelName]

        if not settings.enabled then
            return nil
        end

        return "|cffffffff[|r|c" .. settings.color .. settings.text .. "|r|cffffffff]|r"
    end

    return CHANNEL_ABBREVIATIONS[channelName]
end

function ChannelAbbreviations:Initialize()
    self:SetupLootMessageFormatting()
    self:HookChatFrameHistory()

    if not ChatterNatter:GetSetting("useChannelAbbreviations") then
        self:RestoreChatTypeFormats()
        return
    end

    ChatterNatter:RegisterAddMessageProcessor("ChannelAbbreviations", function(text)
        if ChatterNatter:GetSetting("useChannelAbbreviations") then
            return ChannelAbbreviations:ProcessChannelAbbreviations(text)
        end
        return text
    end, 10)

    self:ApplyChatTypeFormats()
end

function ChannelAbbreviations:HookChatFrameHistory()
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            if not chatFrame.ChatterNatterTooltipHooked then
                chatFrame:HookScript("OnHyperlinkEnter", function(self, link)
                    if ChatterNatter:GetSetting("enableChatTooltips") and link then
                        if link:match("^item:") or link:match("^achievement:") or
                           link:match("^spell:") or link:match("^quest:") or
                           link:match("^enchant:") or link:match("^trade:") or
                           link:match("^talent:") or link:match("^glyph:") or
                           link:match("^battlepet:") or link:match("^battlePetAbil:") or
                           link:match("^currency:") or link:match("^keystone:") or
                           link:match("^transmogappearance:") or link:match("^transmogset:") or
                           link:match("^garrmission:") or link:match("^garrfollower:") or
                           link:match("^recipe:") or link:match("^profession:") then
                            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                            GameTooltip:SetHyperlink(link)
                            GameTooltip:Show()
                        end
                    end
                end)
                chatFrame:HookScript("OnHyperlinkLeave", function()
                    GameTooltip:Hide()
                end)
                chatFrame.ChatterNatterTooltipHooked = true
            end
        end
    end
end

function ChannelAbbreviations:SetupLootMessageFormatting()
    if self._lootFrameCreated then return end
    self._lootFrameCreated = true

    local frame = CreateFrame("FRAME", "ChatterNatterLootFrame")
    frame:RegisterEvent('PLAYER_ENTERING_WORLD')
    frame:RegisterEvent('ZONE_CHANGED_NEW_AREA')
    frame:RegisterEvent('PLAYER_DIFFICULTY_CHANGED')
    frame:RegisterEvent('GROUP_ROSTER_UPDATE')

    local function eventHandler()
        if ChatterNatter.LootCurrencyCustomizer then
            ChatterNatter.LootCurrencyCustomizer:ApplyCustomPrefixes()
        end
        if ChatterNatter:GetSetting("useChannelAbbreviations") then
            ChannelAbbreviations:QueueChatTypeFormatReapply()
        end
    end

    frame:SetScript("OnEvent", eventHandler)
    eventHandler()
end

function ChannelAbbreviations:QueueChatTypeFormatReapply()
    reapplyToken = reapplyToken + 1
    local token = reapplyToken

    local function ReapplyIfCurrent()
        if token == reapplyToken then
            ChannelAbbreviations:ApplyChatTypeFormats()
        end
    end

    if ChatterNatter.Performance and ChatterNatter.Performance.AfterDelay then
        ChatterNatter.Performance:AfterDelay(0.1, ReapplyIfCurrent)
        ChatterNatter.Performance:AfterDelay(1.0, ReapplyIfCurrent)
        ChatterNatter.Performance:AfterDelay(3.0, ReapplyIfCurrent)
    else
        C_Timer.After(0.1, ReapplyIfCurrent)
        C_Timer.After(1.0, ReapplyIfCurrent)
        C_Timer.After(3.0, ReapplyIfCurrent)
    end
end

function ChannelAbbreviations:EnableChannelAbbreviations()
    self:Initialize()
end

function ChannelAbbreviations:DisableChannelAbbreviations()
    ChatterNatter:UnregisterAddMessageProcessor("ChannelAbbreviations")
    self:RestoreChatTypeFormats()
end

function ChannelAbbreviations:GetFormatAbbreviation(channelName)
    local formatted = self:GetAbbreviation(channelName)
    if not formatted then
        return nil
    end

    return formatted:gsub("%%", "%%%%")
end

function ChannelAbbreviations:ApplyChatTypeFormats()
    self._originalChatTypeFormats = self._originalChatTypeFormats or {}

    for globalName, channelName in pairs(CHAT_TYPE_FORMATS) do
        if self._originalChatTypeFormats[globalName] == nil then
            self._originalChatTypeFormats[globalName] = _G[globalName]
        end

        local abbrev = self:GetFormatAbbreviation(channelName)
        if abbrev and _G[globalName] then
            _G[globalName] = abbrev .. " %s: "
        end
    end
end

function ChannelAbbreviations:RestoreChatTypeFormats()
    if not self._originalChatTypeFormats then
        return
    end

    for globalName, originalValue in pairs(self._originalChatTypeFormats) do
        _G[globalName] = originalValue
    end
end

function ChannelAbbreviations:ProcessChannelAbbreviations(text)
    if not text then return text end
    if ChatterNatter and ChatterNatter.SafeText and ChatterNatter.SafeText.ToString then
        local safe = ChatterNatter.SafeText:ToString(text)
        if not safe then
            return text
        end
        text = safe
    end

    local processedText = text

    if text:match("has come online") or text:match("has gone offline") then
        return text
    end
    
    if text:match("^|Hachievement:") or text:match("^|Hitem:") or
       text:match("^|Hspell:") or text:match("^|Hquest:") then
        return text
    end

    for channelName, _ in pairs(CHANNEL_ABBREVIATIONS) do
        local escapedName = channelName:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
        local customAbbrev = self:GetAbbreviation(channelName)

        if customAbbrev then
            local hyperlinkedPattern = "|Hchannel:[^|]+|h%[%d*%.? *" .. escapedName .. "[^%]]*%]|h"
            if processedText:match(hyperlinkedPattern) then
                processedText = processedText:gsub(hyperlinkedPattern, customAbbrev)
            end

            local numberedPattern = "%[%d+[%.%,]%s*" .. escapedName .. "[^%]]*%]"
            if processedText:match(numberedPattern) then
                processedText = processedText:gsub(numberedPattern, customAbbrev)
            end

            local simplePattern = "%[" .. escapedName .. "%]"
            if processedText:match(simplePattern) then
                processedText = processedText:gsub("()%[" .. escapedName .. "%]", function(pos)
                    if pos > 2 then
                        local preceding = processedText:sub(pos - 2, pos - 1)
                        if preceding == "|h" then
                            return nil
                        end
                    end
                    if pos > 1 then
                        local prevChar = processedText:sub(pos - 1, pos - 1)
                        if prevChar == ":" or prevChar:match("%d") then
                            return nil
                        end
                    end
                    return customAbbrev
                end)
            end
        end
    end

    return processedText
end

function ChannelAbbreviations:RefreshAll()
    if ChatterNatter:GetSetting("useChannelAbbreviations") then
        self:EnableChannelAbbreviations()
    else
        self:DisableChannelAbbreviations()
    end
end

function ChannelAbbreviations:Disable()
    self:DisableChannelAbbreviations()
end

--- Register this module
ChatterNatter:RegisterModule("ChannelAbbreviations", ChannelAbbreviations)
