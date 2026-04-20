local addonName, ChatterNatter = ...

-- Message storage
-- Provides message storage with IDs, caching, and historical storage

local MessageStorage = {}
ChatterNatter.MessageStorage = MessageStorage

-- Storage configuration
local conversionThreshold = 5000  -- Messages before converting to historical
local batchLimit = 10              -- Number of historical batches to keep
local messageIDCounter = 0

-- Initialize message log structure
local function GetNewLog()
    return {
        current = {},
        historical = {},
        version = 1,
        cleanIndex = 0
    }
end

-- Message storage
local messageStore = {}
local messagesProcessed = {}  -- Cache for processed messages
local messageCount = 0
local pendingMessages = 0  -- Batch processing counter
local messageProcessingFrame = nil  -- Frame for batch processing
local lastPruneTime = 0
local PRUNE_INTERVAL = 30

-- Initialize message storage
function MessageStorage:Initialize()
    -- Initialize or load message log
    if not ChatterNatterDB.messageLog then
        ChatterNatterDB.messageLog = GetNewLog()
    end
    
    -- Ensure version compatibility
    if ChatterNatterDB.messageLog.version ~= 1 then
        ChatterNatterDB.messageLog = GetNewLog()
    end
    
    -- Load current messages
    messageStore = CopyTable(ChatterNatterDB.messageLog.current or {})
    messageCount = #messageStore
    
    -- Initialize processed message cache
    messagesProcessed = {}
    
    -- Generate IDs for messages without them
    self:EnsureMessageIDs()
end

-- Ensure all messages have IDs
function MessageStorage:EnsureMessageIDs()
    local historical = ChatterNatterDB.messageLog.historical or {}
    local idRoot = #historical + 1
    
    -- Handle historical data deserialization if needed
    if #historical > 0 and C_EncodingUtil and C_EncodingUtil.DeserializeJSON then
        for i, batch in ipairs(historical) do
            if type(batch.data) == "string" then
                local success, result = pcall(C_EncodingUtil.DeserializeJSON, batch.data)
                if success and result then
                    batch.data = result
                end
            end
        end
    end
    
    for index, entry in ipairs(messageStore) do
        if not entry.id then
            entry.id = "r" .. idRoot .. "_" .. index
        end
    end
end

-- Add a message to storage (with batch processing)
function MessageStorage:AddMessage(text, r, g, b, metadata)
    metadata = metadata or {}
    
    local message = {
        id = "m" .. messageIDCounter .. "_" .. GetTime(),
        text = text,
        color = {r = r or 1, g = g or 1, b = b or 1},
        timestamp = time(),
        source = metadata.source or "CHAT",
        event = metadata.event or "UNKNOWN",
        recordedBy = UnitName("player"),
        metadata = metadata
    }
    
    messageIDCounter = messageIDCounter + 1
    
    table.insert(messageStore, message)
    messageCount = messageCount + 1
    pendingMessages = pendingMessages + 1
    
    -- Invalidate processed cache for this message
    messagesProcessed[message.id] = nil
    
    -- Batch processing: Use OnUpdate to process multiple messages at once
    if not messageProcessingFrame then
        messageProcessingFrame = CreateFrame("Frame")
    end
    
    messageProcessingFrame:SetScript("OnUpdate", function(self)
        self:SetScript("OnUpdate", nil)
        
        -- Process pending messages
        local pending = pendingMessages
        pendingMessages = 0
        
        -- Prune old messages to prevent unbounded growth
        MessageStorage:PruneOldMessages()
        
        -- Update stored log
        ChatterNatterDB.messageLog.current = messageStore
        
        -- Check if we need to convert to historical
        if messageCount >= conversionThreshold then
            MessageStorage:UpdateStores()
        end
        
        -- Trigger render event if callback registry exists
        if ChatterNatter.CallbackRegistry then
            ChatterNatter.CallbackRegistry:TriggerEvent("Render", pending)
        end
    end)
    
    return message.id
end

-- Get raw message by ID
function MessageStorage:GetMessageRaw(id)
    for _, message in ipairs(messageStore) do
        if message.id == id then
            return message
        end
    end
    return nil
end

-- Get processed message (with caching)
function MessageStorage:GetMessageProcessed(id, processor)
    if not id then return nil end
    
    -- Check cache first
    if messagesProcessed[id] then
        return messagesProcessed[id]
    end
    
    -- Get raw message
    local message = self:GetMessageRaw(id)
    if not message then return nil end
    
    -- Process message if processor provided
    local processed = CopyTable(message)
    if processor and type(processor) == "function" then
        local success, result = pcall(processor, processed)
        if success and result then
            processed = result
        end
    end
    
    -- Cache processed result
    messagesProcessed[id] = processed
    
    return processed
end

-- Invalidate processed message cache
function MessageStorage:InvalidateProcessedMessage(id)
    if messagesProcessed[id] then
        messagesProcessed[id] = nil
        if ChatterNatter.CallbackRegistry then
            ChatterNatter.CallbackRegistry:TriggerEvent("ResetOneMessageCache", id)
        end
    end
end

-- Get message by reverse index (1 = newest, 2 = second newest, etc.)
function MessageStorage:GetMessageRawByIndex(reverseIndex)
    local index = messageCount - reverseIndex + 1
    if index >= 1 and index <= messageCount then
        return messageStore[index]
    end
    return nil
end

-- Prune old messages from current storage to prevent unbounded growth
function MessageStorage:PruneOldMessages()
    if not ChatterNatter.Constants then return end
    
    local pruneAge = ChatterNatter.Constants.MESSAGE_STORAGE.PRUNE_AGE_HOURS * 3600 -- Convert to seconds
    local pruneCountLimit = ChatterNatter.Constants.MESSAGE_STORAGE.PRUNE_COUNT_LIMIT
    local currentTime = time()
    local pruned = 0

    if currentTime - lastPruneTime < PRUNE_INTERVAL and (pruneCountLimit <= 0 or messageCount <= pruneCountLimit) then
        return
    end
    lastPruneTime = currentTime
    
    -- Prune by age
    if pruneAge > 0 then
        for i = #messageStore, 1, -1 do
            local message = messageStore[i]
            if message and message.timestamp then
                local age = currentTime - message.timestamp
                if age > pruneAge then
                    table.remove(messageStore, i)
                    messageCount = messageCount - 1
                    pruned = pruned + 1
                end
            end
        end
    end
    
    -- Prune by count (keep only the most recent messages)
    if pruneCountLimit > 0 and messageCount > pruneCountLimit then
        local toRemove = messageCount - pruneCountLimit
        local newStore = {}
        local newIndex = 1
        for i = toRemove + 1, messageCount do
            newStore[newIndex] = messageStore[i]
            newIndex = newIndex + 1
        end
        messageStore = newStore
        messageCount = #messageStore
        pruned = pruned + toRemove
    end
    
    -- Clear processed cache for pruned messages
    if pruned > 0 then
        messagesProcessed = {}
    end
end

-- Update stores (convert current to historical when threshold reached)
function MessageStorage:UpdateStores()
    local inCombat = false
    if InCombatLockdown then
        inCombat = InCombatLockdown()
    elseif UnitAffectingCombat then
        inCombat = UnitAffectingCombat("player")
    end
    
    if messageCount < conversionThreshold or inCombat then
        if inCombat then
            if ChatterNatter.Performance and ChatterNatter.Performance.AfterCombat then
                ChatterNatter.Performance:AfterCombat(function()
                    MessageStorage:UpdateStores()
                end)
            end
        end
        return
    end
    
    -- Move half of messages to historical
    local newStore = {}
    for i = 1, messageCount - conversionThreshold / 2 - 1 do
        newStore[#newStore + 1] = CopyTable(messageStore[i])
    end
    
    local newCurrent = {}
    for i = messageCount - conversionThreshold / 2, messageCount do
        newCurrent[#newCurrent + 1] = messageStore[i]
    end
    
    -- Update clean index
    ChatterNatterDB.messageLog.cleanIndex = math.max(0, math.floor((ChatterNatterDB.messageLog.cleanIndex or 0) - conversionThreshold / 2))
    
    -- Store historical batch
    if #newStore > 0 then
        local serializedData
        if C_EncodingUtil and C_EncodingUtil.SerializeJSON then
            local success, result = pcall(C_EncodingUtil.SerializeJSON, newStore)
            if success then
                serializedData = result
            else
                serializedData = newStore  -- Fallback to table
            end
        else
            serializedData = newStore  -- Fallback for Classic/Wrath
        end
        
        table.insert(ChatterNatterDB.messageLog.historical, {
            startTimestamp = newStore[1].timestamp,
            endTimestamp = newStore[#newStore].timestamp,
            data = serializedData
        })
    end
    
    -- Update current store
    messageStore = newCurrent
    messageCount = #messageStore
    ChatterNatterDB.messageLog.current = messageStore
    
    -- Clear processed cache (old messages)
    messagesProcessed = {}
    
    -- Purge old historical messages
    self:PurgeOldMessages()
end

-- Purge old historical messages
function MessageStorage:PurgeOldMessages()
    if not ChatterNatter:GetSetting("removeOldMessages") then
        return
    end
    
    local historical = ChatterNatterDB.messageLog.historical or {}
    if #historical > batchLimit then
        for i = 1, #historical - batchLimit do
            historical[i].data = {}
        end
    end
end

-- Get all messages (for copy feature, etc.)
function MessageStorage:GetAllMessages(filterFunc, maxMessages)
    maxMessages = maxMessages or 200
    local messages = {}
    local count = 0
    
    for i = messageCount, 1, -1 do
        if count >= maxMessages then break end
        
        local message = messageStore[i]
        if message and (not filterFunc or filterFunc(message)) then
            count = count + 1
            messages[count] = message
        end
    end

    for i = 1, math.floor(count / 2) do
        local j = count - i + 1
        messages[i], messages[j] = messages[j], messages[i]
    end
    
    return messages
end

-- Get messages for a specific chat frame
function MessageStorage:GetMessagesForFrame(chatFrame, maxMessages)
    maxMessages = maxMessages or 200
    if not chatFrame then
        return {}
    end
    
    local messages = {}
    local count = 0
    
    for i = messageCount, 1, -1 do
        if count >= maxMessages then break end
        
        local message = messageStore[i]
        if message and message.metadata and message.metadata.chatFrame == chatFrame then
            count = count + 1
            messages[count] = message
        end
    end

    for i = 1, math.floor(count / 2) do
        local j = count - i + 1
        messages[i], messages[j] = messages[j], messages[i]
    end
    
    return messages
end

-- Get message text for a chat frame (for copy feature)
function MessageStorage:GetMessageText(chatFrame, maxMessages, includeTimestamps)
    maxMessages = maxMessages or 200
    includeTimestamps = includeTimestamps or false
    
    local messages = self:GetMessagesForFrame(chatFrame, maxMessages)
    local parts = {}
    local partCount = 0
    
    for _, message in ipairs(messages) do
        if message and message.text then
            local msgText = message.text
            
            -- Clean up hyperlinks and color codes
            msgText = msgText:gsub("|c%x%x%x%x%x%x%x%x", "") -- Color start
            msgText = msgText:gsub("|r", "") -- Color reset
            msgText = msgText:gsub("|H.-|h", "") -- Hyperlink start
            msgText = msgText:gsub("|h", "") -- Hyperlink end
            msgText = msgText:gsub("|n", "\n") -- Newline
            msgText = msgText:gsub("|t", "\t") -- Tab
            
            -- Add timestamp if requested
            if includeTimestamps and message.timestamp then
                local timeStr = date("[%H:%M]", message.timestamp) or ""
                if timeStr ~= "" then
                    msgText = timeStr .. " " .. msgText
                end
            end
            
            partCount = partCount + 1
            parts[partCount] = msgText
        end
    end
    
    if partCount == 0 then
        return ""
    end

    return table.concat(parts, "\n") .. "\n"
end

-- Clear all messages
function MessageStorage:ClearAll()
    messageStore = {}
    messageCount = 0
    messagesProcessed = {}
    ChatterNatterDB.messageLog = GetNewLog()
end

-- Get message count
function MessageStorage:GetMessageCount()
    return messageCount
end

-- Remove messages by player GUID (for reporting integration)
function MessageStorage:RemoveMessagesByGUID(guid)
    if not guid then return 0 end
    
    local removedIDs = {}
    local removedCount = 0
    
    -- Remove from current store
    for i = messageCount, 1, -1 do
        local message = messageStore[i]
        if message and message.metadata and message.metadata.playerGUID == guid then
            removedIDs[message.id] = true
            table.remove(messageStore, i)
            messageCount = messageCount - 1
            removedCount = removedCount + 1
            
            -- Invalidate cache
            messagesProcessed[message.id] = nil
            
            -- Trigger cache reset event
            if ChatterNatter.CallbackRegistry then
                ChatterNatter.CallbackRegistry:TriggerEvent("ResetOneMessageCache", message.id)
            end
        end
    end
    
    -- Remove from historical storage
    if ChatterNatterDB.messageLog and ChatterNatterDB.messageLog.historical then
        for _, batch in ipairs(ChatterNatterDB.messageLog.historical) do
            if batch.data then
                local data = batch.data
                if type(data) == "string" and C_EncodingUtil and C_EncodingUtil.DeserializeJSON then
                    local success, resolved = pcall(C_EncodingUtil.DeserializeJSON, data)
                    if success and resolved then
                        for i = #resolved, 1, -1 do
                            local msg = resolved[i]
                            if msg and msg.metadata and msg.metadata.playerGUID == guid then
                                table.remove(resolved, i)
                            end
                        end
                        batch.data = C_EncodingUtil.SerializeJSON(resolved)
                    end
                elseif type(data) == "table" then
                    for i = #data, 1, -1 do
                        local msg = data[i]
                        if msg and msg.metadata and msg.metadata.playerGUID == guid then
                            table.remove(data, i)
                        end
                    end
                end
            end
        end
    end
    
    -- Trigger render if messages were removed
    if removedCount > 0 and ChatterNatter.CallbackRegistry then
        if not messageProcessingFrame then
            messageProcessingFrame = CreateFrame("Frame")
        end
        messageProcessingFrame:SetScript("OnUpdate", function(self)
            self:SetScript("OnUpdate", nil)
            ChatterNatter.CallbackRegistry:TriggerEvent("Render")
        end)
    end
    
    return removedCount
end
