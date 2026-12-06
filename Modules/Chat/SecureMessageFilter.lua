local addonName, ChatterNatter = ...

-- Secure Message Filter (Midnight-engine clients only: Retail 12.x, Forever)
--
-- On these clients the AddMessage processor chain is never installed (see
-- ChatterNatter:IsSecureChatClient in Core/Init.lua). The message-body
-- features that do not need the rest of the line - keyword highlighting and
-- URL detection - run here instead, through Blizzard's own message filter
-- API, which Blizzard runs safely on these clients.
--
-- Rules:
--   * Only the message body (arg1) is ever changed; every other argument is
--     returned exactly as received.
--   * A secret message is returned untouched (no string ops at all).
--   * The filter is only registered outside group instances, so instance
--     chat (where secret payloads occur) stays fully Blizzard-owned.

local SecureMessageFilter = {}

local EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL",
}

local IsSecret = ChatterNatter.IsSecret

local function BodyFilter(self, event, msg, ...)
    if IsSecret(msg) or type(msg) ~= "string" or msg == "" then
        return false
    end

    local out = msg

    local kh = ChatterNatter.KeywordHighlighting
    if kh and kh.ProcessKeywords and ChatterNatter:GetSetting("enableKeywordHighlighting") then
        local ok, result = pcall(kh.ProcessKeywords, kh, out)
        if ok and type(result) == "string" and result ~= "" then
            out = result
        end
    end

    local ud = ChatterNatter.URLDetection
    if ud and ud.ProcessURLs and ChatterNatter:GetSetting("enableURLDetection") then
        local ok, result = pcall(ud.ProcessURLs, ud, out)
        if ok and type(result) == "string" and result ~= "" then
            out = result
        end
    end

    if out == msg then
        return false
    end
    return false, out, ...
end

function SecureMessageFilter:RefreshAll()
    if not (ChatterNatter.IsSecureChatClient and ChatterNatter:IsSecureChatClient()) then
        return
    end

    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
        or ChatFrame_AddMessageEventFilter
    local removeFilter = (ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter)
        or ChatFrame_RemoveMessageEventFilter
    if not (addFilter and removeFilter) then return end

    -- When the display engine runs, keywords and URLs are handled by the
    -- normal processors on the engine's copy; this filter would double them.
    local engine = ChatterNatter.DisplayEngine
    local engineOn = engine and engine.ShouldBeActive and engine:ShouldBeActive()

    local wanted = (not engineOn) and (ChatterNatter:GetSetting("enableKeywordHighlighting")
        or ChatterNatter:GetSetting("enableURLDetection"))
    local enabled = wanted and not ChatterNatter:IsChatRestricted()

    for _, evt in ipairs(EVENTS) do
        pcall(removeFilter, evt, BodyFilter)
        if enabled then
            pcall(addFilter, evt, BodyFilter)
        end
    end
end

function SecureMessageFilter:Initialize()
    self:RefreshAll()
    if not self._restrictionHooked and ChatterNatter.OnChatRestrictionChanged then
        self._restrictionHooked = true
        ChatterNatter:OnChatRestrictionChanged(function()
            SecureMessageFilter:RefreshAll()
        end)
    end
end

ChatterNatter:RegisterModule("SecureMessageFilter", SecureMessageFilter)
