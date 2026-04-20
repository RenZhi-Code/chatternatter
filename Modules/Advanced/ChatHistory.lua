local addonName, ChatterNatter = ...

local ChatHistory = {}
ChatterNatter:RegisterModule("ChatHistory", ChatHistory)

local function DebugPrint(...)
    if ChatterNatter and ChatterNatter.GetSetting and ChatterNatter:GetSetting("debug") then
        print("|cff00ff00ChatterNatter Debug:|r", ...)
    end
end

local function NormalizeEpochToSeconds(epoch)
    if type(epoch) ~= "number" then return nil end

    -- Some APIs return epoch in microseconds or milliseconds.
    -- Convert to seconds for Lua date()/time() compatibility.
    if epoch > 10000000000000 then -- > ~year 2286 in seconds; treat as microseconds
        return math.floor(epoch / 1000000)
    elseif epoch > 100000000000 then -- treat as milliseconds
        return math.floor(epoch / 1000)
    end

    return epoch
end

local function SafeLower(s)
    if type(s) ~= "string" then return "" end
    return string.lower(s)
end

-- Retail 12.0+ instance gate:
-- In instances (party/raid/arena/battleground) we skip Blizzard guild
-- history restore to avoid extra interaction with HistoryKeeper/secret values.
local function IsInstanceRestricted()
    if not (ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.IsRetail) then
        return false
    end
    if not IsInInstance then
        return false
    end

    local inInstance, instanceType = IsInInstance()
    if not inInstance then
        return false
    end

    -- Treat group/competitive content as “restricted”
    if instanceType == "party" or instanceType == "raid"
       or instanceType == "arena" or instanceType == "pvp" then
        return true
    end
    return false
end

local function GetStreamName(stream)
    if not stream or type(stream) ~= "table" then return nil end
    return stream.name or stream.displayName or stream.streamName
end

local function PickBestGuildStream(streams)
    if not streams or type(streams) ~= "table" or #streams == 0 then
        return nil
    end

    -- Prefer "General" style streams (this is usually where /g chat shows up in the Guild UI).
    if Enum and Enum.ClubStreamType then
        for _, stream in ipairs(streams) do
            if stream and stream.streamType == Enum.ClubStreamType.General then
                return stream
            end
        end
        for _, stream in ipairs(streams) do
            if stream and stream.streamType == Enum.ClubStreamType.Guild then
                return stream
            end
        end
    end

    -- Fallback: name-based heuristic (English clients). If this fails, we still fall back to streams[1].
    for _, stream in ipairs(streams) do
        local name = SafeLower(GetStreamName(stream))
        if name ~= "" and string.find(name, "general", 1, true) then
            return stream
        end
    end

    return streams[1]
end

local function RequestMoreGuildMessages(clubId, streamId, beforeMessageId)
    if not (C_Club and C_Club.RequestMoreMessagesBefore) then return end

    if beforeMessageId ~= nil then
        local ok = pcall(C_Club.RequestMoreMessagesBefore, clubId, streamId, beforeMessageId, 50)
        if ok then return end
        ok = pcall(C_Club.RequestMoreMessagesBefore, clubId, streamId, beforeMessageId)
        if ok then return end
    end

    pcall(C_Club.RequestMoreMessagesBefore, clubId, streamId)
end

function ChatHistory:Initialize()
    self.addedMessageKeys = self.addedMessageKeys or {}
    self.restoreCompleted = false

    -- Re-evaluate when zoning / entering world so we can flip
    -- the instance gate on/off automatically.
    ChatterNatter:RegisterEventCallback("PLAYER_ENTERING_WORLD", "ChatHistory_InstanceGate", function()
        self:RefreshAll()
    end)

    ChatterNatter:RegisterEventCallback("ZONE_CHANGED_NEW_AREA", "ChatHistory_InstanceGateZone", function()
        self:RefreshAll()
    end)

    self:RefreshAll()
end

function ChatHistory:RestoreBlizzardGuildHistory()
    -- Use Blizzard's native guild chat history API
    -- NOTE: C_Club API is Retail-only (Legion 7.0+)
    -- Classic versions don't have guild chat history API
    if not IsInGuild() then
        DebugPrint("No guild; skipping history.")
        return 0, {}
    end

    -- Check if we're on Retail (C_Club API only available in Retail)
    if not ChatterNatter.VersionCompat or not ChatterNatter.VersionCompat.IsRetail then
        -- Classic versions don't have guild chat history API
        DebugPrint("Not Retail; skipping guild history.")
        return 0, {}
    end

    local guildMessages = {}

    -- Try to fetch guild chat history from Blizzard's Communities API
    -- This uses the same backend as the Guild UI (J key)
    -- Validate C_Club APIs exist before using
    if not (ChatterNatter.VersionCompat and ChatterNatter.VersionCompat.features and 
            ChatterNatter.VersionCompat.features.hasGetGuildClubId) then
        DebugPrint("Missing C_Club.GetGuildClubId; skipping guild history.")
        return 0, {}
    end
    
    if C_Club and C_Club.GetGuildClubId then
        local success, clubId = pcall(C_Club.GetGuildClubId)

        if success and clubId then
            DebugPrint("Guild clubId:", clubId)
            if not (ChatterNatter.VersionCompat.features.hasGetStreams) then
                DebugPrint("Missing C_Club.GetStreams; skipping guild history.")
                return 0, {}
            end
            local success2, streams = pcall(C_Club.GetStreams, clubId)

            if success2 and streams and #streams > 0 then
                local targetStream = PickBestGuildStream(streams)
                DebugPrint("Streams:", #streams, "Picked streamId:", targetStream and targetStream.streamId, "name:", GetStreamName(targetStream), "type:", targetStream and targetStream.streamType)

                if targetStream and targetStream.streamId then
                        -- Try to get recent messages with better error handling
                        local success3, messages = pcall(function()
                            -- Request messages to be loaded first
                            local ranges = nil
                            if C_Club.GetMessageRanges then
                                ranges = C_Club.GetMessageRanges(clubId, targetStream.streamId)
                            end

                            if ranges and type(ranges) == "table" and #ranges > 0 and ranges[1] and ranges[1].oldestMessageId then
                                RequestMoreGuildMessages(clubId, targetStream.streamId, ranges[1].oldestMessageId)
                            else
                                RequestMoreGuildMessages(clubId, targetStream.streamId)
                            end

                            -- Get message ranges first
                            if ranges and type(ranges) == "table" and #ranges > 0 then
                                local range = ranges[1]
                                if range and range.oldestMessageId and range.newestMessageId then
                                    if C_Club.GetMessagesInRange then
                                        return C_Club.GetMessagesInRange(clubId, targetStream.streamId, range.oldestMessageId, range.newestMessageId)
                                    end
                                end
                            end
                            
                            -- Fallback: try GetMessages without range
                            if C_Club.GetMessages then
                                return C_Club.GetMessages(clubId, targetStream.streamId)
                            end
                            
                            return nil
                        end)

                        if success3 and messages and type(messages) == "table" then
                            DebugPrint("Fetched messages table; count (#):", #messages)
                            -- Process messages
                            for _, msg in pairs(messages) do
                                if msg and type(msg) == "table" then
                                    -- Handle different message content formats
                                    local messageText = ""
                                    if type(msg.content) == "string" then
                                        messageText = msg.content
                                    elseif msg.content and type(msg.content) == "table" then
                                        if type(msg.content.message) == "string" then
                                            messageText = msg.content.message
                                        elseif type(msg.content.text) == "string" then
                                            messageText = msg.content.text
                                        elseif type(msg.content.content) == "string" then
                                            messageText = msg.content.content
                                        elseif msg.messageInfo and type(msg.messageInfo.message) == "string" then
                                            messageText = msg.messageInfo.message
                                        end
                                        -- Some messages have content as a table with segments
                                        if messageText == "" and msg.content.segments then
                                            for _, segment in ipairs(msg.content.segments) do
                                                if segment and segment.text then
                                                    messageText = messageText .. segment.text
                                                end
                                            end
                                        end
                                    elseif type(msg.message) == "string" then
                                        messageText = msg.message
                                    elseif type(msg.text) == "string" then
                                        messageText = msg.text
                                    elseif type(msg.body) == "string" then
                                        messageText = msg.body
                                    end
                                    
                                    -- Get sender name
                                    local senderName = "Unknown"
                                    if msg.author then
                                        if type(msg.author) == "string" then
                                            senderName = msg.author
                                        elseif type(msg.author) == "table" then
                                            senderName = msg.author.name or msg.author.characterName or msg.author.presence or "Unknown"
                                        end
                                    elseif msg.authorName then
                                        senderName = msg.authorName
                                    end
                                    
                                    -- Get timestamp
                                    local msgTime = time()
                                    if msg.messageId then
                                        if type(msg.messageId) == "table" and msg.messageId.epoch then
                                            msgTime = NormalizeEpochToSeconds(msg.messageId.epoch) or msgTime
                                        elseif type(msg.messageId) == "number" then
                                            msgTime = NormalizeEpochToSeconds(msg.messageId) or msgTime
                                        end
                                    elseif msg.timestamp then
                                        msgTime = NormalizeEpochToSeconds(msg.timestamp) or msgTime
                                    elseif msg.time then
                                        msgTime = NormalizeEpochToSeconds(msg.time) or msgTime
                                    end

                                    if messageText ~= "" then
                                        table.insert(guildMessages, {
                                            message = messageText,
                                            sender = senderName,
                                            timestamp = msgTime,
                                        })
                                    end
                                end
                            end
                        end
                end
            else
                DebugPrint("No streams returned for clubId.")
            end
        else
            DebugPrint("C_Club.GetGuildClubId failed or returned nil.")
        end
    end

    return #guildMessages, guildMessages
end

function ChatHistory:RestoreHistory(force)
    if not force and not ChatterNatter:GetSetting("enableChatHistory") then
        return
    end

    -- If we've already successfully restored history this session, don't
    -- run it again on every zone/instance transition unless explicitly forced.
    if self.restoreCompleted and not force then
        DebugPrint("History already restored; skipping additional restore.")
        return
    end

    -- Do not run history restore while inside an instance; this keeps
    -- Blizzard’s live chat/HistoryKeeper path as clean as possible.
    if IsInstanceRestricted() then
        DebugPrint("In instance; skipping chat history restore.")
        return
    end

    -- Suppress keyword sounds during history restoration
    if ChatterNatter.KeywordHighlighting then
        ChatterNatter.KeywordHighlighting.suppressSounds = true
    end

    -- IMPORTANT: Disable fading on all chat frames before restoring history
    -- Otherwise messages will be invisible or fade immediately
    for i = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. i]
        if chatFrame then
            chatFrame:SetFading(false)
            chatFrame:SetAlpha(1.0)
        end
    end

    -- Fetch Blizzard's guild chat history
    local blizzardGuildCount, blizzardGuildMessages = self:RestoreBlizzardGuildHistory()
    blizzardGuildCount = blizzardGuildCount or 0
    blizzardGuildMessages = blizzardGuildMessages or {}

    DebugPrint("Guild history messages parsed:", blizzardGuildCount)

    -- If the Communities message cache isn't ready yet, wait for the history event and retry.
    if blizzardGuildCount == 0
        and IsInGuild()
        and ChatterNatter.VersionCompat
        and ChatterNatter.VersionCompat.IsRetail
        and not self.waitingForGuildHistoryEvent
    then
        self.waitingForGuildHistoryEvent = true
        ChatterNatter:RegisterEventCallback("CLUB_MESSAGE_HISTORY_RECEIVED", "ChatHistory", function()
            if not ChatterNatter:GetSetting("enableChatHistory") then return end
            C_Timer.After(0.2, function()
                pcall(ChatHistory.RestoreHistory, ChatHistory)
            end)
        end)
    end

    local anyInserted = false
    
    -- Restore to all appropriate chat frames
    for frameIndex = 1, NUM_CHAT_WINDOWS do
        local chatFrame = _G["ChatFrame" .. frameIndex]
        if chatFrame then
            -- Check which message types this frame is listening to
            local frameListens = {}
            local messageTypes = {GetChatWindowMessages(frameIndex)}
            for _, msgType in ipairs(messageTypes) do
                frameListens[msgType] = true
            end

            -- Restore Blizzard's guild chat history if this frame listens to GUILD
            if frameListens["GUILD"] and blizzardGuildCount > 0 then
                local insertedForFrame = 0
                for i, msg in ipairs(blizzardGuildMessages) do
                    if msg and msg.timestamp and msg.sender and msg.message then
                        -- Create a unique key for this message to avoid duplicates
                        local msgKey = msg.timestamp .. "_" .. (msg.sender or "") .. "_" .. (msg.message or "")
                        
                        -- Skip if we've already added this message in this session
                        if not self.addedMessageKeys[msgKey] then
                            self.addedMessageKeys[msgKey] = true
                             
                            -- Format timestamp
                            local timeStr = date("[%H:%M]", msg.timestamp) or ""

                            -- Get channel prefix - respect abbreviation settings
                            local channelPrefix = "[Guild]"
                            if ChatterNatter:GetSetting("useChannelAbbreviations") and ChatterNatter.ChannelAbbreviations then
                                local abbrev = ChatterNatter.ChannelAbbreviations:GetAbbreviation("Guild")
                                if abbrev then
                                    channelPrefix = abbrev
                                end
                            end

                            local displayMsg = (timeStr ~= "" and (timeStr .. " ") or "") .. channelPrefix .. " " .. msg.sender .. ": " .. msg.message

                            -- Use original AddMessage to bypass processors during restoration
                            if chatFrame.ChatterNatter_OriginalAddMessage then
                                chatFrame:ChatterNatter_OriginalAddMessage(displayMsg, 0.25, 1.0, 0.25)
                            else
                                chatFrame:AddMessage(displayMsg, 0.25, 1.0, 0.25)
                            end
                            insertedForFrame = insertedForFrame + 1
                        end
                    end
                end
                if insertedForFrame > 0 then
                    anyInserted = true
                end
                DebugPrint("Inserted into ChatFrame" .. frameIndex .. ":", insertedForFrame, "listensToGuild:", true)
            elseif frameListens["GUILD"] then
                DebugPrint("ChatFrame" .. frameIndex .. " listens to GUILD but no history available yet.")
            else
                -- Debug only: show where guild is NOT routed
                if ChatterNatter:GetSetting("debug") and frameIndex <= 10 then
                    DebugPrint("ChatFrame" .. frameIndex .. " does not listen to GUILD.")
                end
            end
        end
    end

    if blizzardGuildCount > 0 and self.waitingForGuildHistoryEvent then
        self.waitingForGuildHistoryEvent = false
        ChatterNatter:UnregisterEventCallback("CLUB_MESSAGE_HISTORY_RECEIVED", "ChatHistory")
    end

    if anyInserted then
        self.restoreCompleted = true
    end

    -- Re-enable keyword sounds after restoration
    if ChatterNatter.KeywordHighlighting then
        ChatterNatter.KeywordHighlighting.suppressSounds = false
    end
end

function ChatHistory:RefreshAll()
    -- Only restore if enabled
    if not ChatterNatter:GetSetting("enableChatHistory") then
        return
    end

    -- Instance gate: disable ChatHistory while in instances, and
    -- allow it to run again once we’re back in the open world.
    if IsInstanceRestricted() then
        -- Ensure we try a fresh restore next time we leave the instance.
        self.restoreCompleted = false
        return
    end
    
    -- Restore chat history on login with multiple retry attempts
    -- The Communities API can take time to load, so we retry several times
    
    -- First attempt after 2 seconds
    C_Timer.After(2, function()
        if ChatterNatter:GetSetting("enableChatHistory") then
            self:RestoreHistory()
        end
    end)
    
    -- Second attempt after 5 seconds (in case first failed)
    C_Timer.After(5, function()
        if ChatterNatter:GetSetting("enableChatHistory") then
            self:RestoreHistory()
        end
    end)
    
    -- Third attempt after 10 seconds (final retry)
    C_Timer.After(10, function()
        if ChatterNatter:GetSetting("enableChatHistory") then
            self:RestoreHistory()
        end
    end)

    -- Also retry when guild data / club streams are ready.
    if not self.guildEventsHooked then
        self.guildEventsHooked = true
        ChatterNatter:RegisterEventCallback("PLAYER_GUILD_UPDATE", "ChatHistory", function()
            if ChatterNatter:GetSetting("enableChatHistory") and not self.restoreCompleted then
                C_Timer.After(0.5, function()
                    pcall(ChatHistory.RestoreHistory, ChatHistory)
                end)
            end
        end)
        ChatterNatter:RegisterEventCallback("GUILD_ROSTER_UPDATE", "ChatHistory", function()
            if ChatterNatter:GetSetting("enableChatHistory") and not self.restoreCompleted then
                C_Timer.After(0.5, function()
                    pcall(ChatHistory.RestoreHistory, ChatHistory)
                end)
            end
        end)
        ChatterNatter:RegisterEventCallback("CLUB_STREAMS_LOADED", "ChatHistory", function()
            if ChatterNatter:GetSetting("enableChatHistory") and not self.restoreCompleted then
                C_Timer.After(0.2, function()
                    pcall(ChatHistory.RestoreHistory, ChatHistory)
                end)
            end
        end)
    end
end
