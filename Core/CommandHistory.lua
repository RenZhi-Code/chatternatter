local addonName, ChatterNatter = ...

-- Command history for /cn.

local CommandHistory = {}
ChatterNatter.CommandHistory = CommandHistory

local MAX_ITEMS = 30

local function EnsureDB()
    ChatterNatterDB = ChatterNatterDB or {}
    ChatterNatterDB.commandHistory = ChatterNatterDB.commandHistory or {}
end

function CommandHistory:Add(rawMsg)
    EnsureDB()
    rawMsg = tostring(rawMsg or "")
    rawMsg = rawMsg:gsub("^%s+", ""):gsub("%s+$", "")
    if rawMsg == "" then
        return
    end

    local history = ChatterNatterDB.commandHistory
    if history[#history] == rawMsg then
        return
    end

    table.insert(history, rawMsg)
    while #history > MAX_ITEMS do
        table.remove(history, 1)
    end
end

function CommandHistory:List()
    EnsureDB()
    return ChatterNatterDB.commandHistory
end

function CommandHistory:GetFromEnd(indexFromEnd)
    EnsureDB()
    local history = ChatterNatterDB.commandHistory
    indexFromEnd = tonumber(indexFromEnd)
    if not indexFromEnd or indexFromEnd < 1 then
        return nil
    end
    return history[#history - indexFromEnd + 1]
end
