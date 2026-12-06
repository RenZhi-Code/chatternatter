local addonName, ChatterNatter = ...

local UI = ChatterNatter.UI
if not UI then return end

--  Settings pages for:
--    Chat Features > Search & Repeats, Text Extras, Chat Tools
--    Appearance    > Skin
--    Whispers      > Pop-ups (whispers and mentions)
--    Loot          > Loot Window
--    Profiles      > Profiles & Sharing

local LABEL_X        = 10
local DROPDOWN_WIDTH = 250
local SLIDER_WIDTH   = 200
local ROW_HEIGHT     = 25
local SECTION_GAP    = 20

local IsSecureClient = ChatterNatter.IsSecureClient

local function Refresh(moduleName)
    local m = moduleName and ChatterNatter[moduleName]
    if m and m.RefreshAll then pcall(m.RefreshAll, m) end
end

local function RedrawChat()
    local engine = ChatterNatter.DisplayEngine
    if engine and engine.QueueRebuildAll then engine:QueueRebuildAll() end
end

local MakeScrollSection = UI.MakeScrollSection

local function SectionTitle(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", LABEL_X, y[1])
    fs:SetText(text)
    y[1] = y[1] - ROW_HEIGHT
    return fs
end

local function Note(parent, y, text, x)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", x or LABEL_X, y[1])
    fs:SetWidth(470 - ((x or LABEL_X) - LABEL_X))
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(0.7, 0.7, 0.7)
    fs:SetText(text)
    y[1] = y[1] - math.max(16, fs:GetStringHeight() + 6)
    return fs
end

local function Check(parent, y, label, key, onChange, indent)
    local cb = CreateFrame("CheckButton", nil, parent, "ChatConfigCheckButtonTemplate")
    cb.Text:SetText(label)
    cb:SetPoint("TOPLEFT", LABEL_X + (indent or 0), y[1])
    local default = ChatterNatter.defaults and ChatterNatter.defaults[key]
    local v = ChatterNatter:GetSetting(key)
    if default == true then cb:SetChecked(v ~= false) else cb:SetChecked(v == true) end
    cb:SetScript("OnClick", function(self)
        ChatterNatter:SetSetting(key, self:GetChecked() and true or false)
        if onChange then onChange(self:GetChecked()) end
    end)
    y[1] = y[1] - ROW_HEIGHT
    return cb
end

local function Slider(parent, y, name, label, minVal, maxVal, step, key, fallback, fmt, onChange)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X, y[1])
    text:SetText(label)
    y[1] = y[1] - 15
    local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetWidth(SLIDER_WIDTH)
    slider:SetPoint("TOPLEFT", LABEL_X, y[1])
    if not slider.Text then slider.Text = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") end
    slider.Text:ClearAllPoints()
    slider.Text:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    if slider.Low then slider.Low:SetText(fmt and fmt(minVal) or tostring(minVal)) end
    if slider.High then slider.High:SetText(fmt and fmt(maxVal) or tostring(maxVal)) end
    local current = tonumber(ChatterNatter:GetSetting(key)) or fallback
    slider:SetValue(current)
    slider.Text:SetText(fmt and fmt(current) or tostring(current))
    slider:SetScript("OnValueChanged", function(self, value)
        if type(value) ~= "number" then return end
        value = math.floor(value / step + 0.5) * step
        self.Text:SetText(fmt and fmt(value) or tostring(value))
        ChatterNatter:SetSetting(key, value)
        if onChange then onChange(value) end
    end)
    y[1] = y[1] - 45
    return slider
end

local function Dropdown(parent, y, label, items, key, fallback, onChange)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X, y[1])
    text:SetText(label)
    y[1] = y[1] - 20
    local current = ChatterNatter:GetSetting(key) or fallback
    local defaultText = current
    for _, it in ipairs(items) do
        if it.value == current then defaultText = it.text end
    end
    local dd = ChatterNatter.Dropdown:Create(parent, nil, DROPDOWN_WIDTH, {
        defaultText = defaultText,
        onChange = function(value)
            ChatterNatter:SetSetting(key, value)
            if onChange then onChange(value) end
        end,
    })
    dd:SetPoint("TOPLEFT", parent, "TOPLEFT", LABEL_X, y[1])
    ChatterNatter.Dropdown:SetItems(dd, items)
    ChatterNatter.Dropdown:SetValue(dd, current)
    y[1] = y[1] - 48
    return dd
end

local function Button(parent, label, width, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 140, 22)
    UI:StyleSidebarButton(btn)
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    fs:SetText(label)
    btn.text = fs
    btn:SetScript("OnClick", onClick)
    return btn
end

local function ButtonRow(parent, y, buttons)
    local prev
    for _, b in ipairs(buttons) do
        if prev then
            b:SetPoint("LEFT", prev, "RIGHT", 8, 0)
        else
            b:SetPoint("TOPLEFT", LABEL_X + 4, y[1])
        end
        prev = b
    end
    y[1] = y[1] - 32
end

local function TextBox(parent, y, label, key, width, onChange)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", LABEL_X + 24, y[1])
    text:SetText(label)
    y[1] = y[1] - 18
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetAutoFocus(false)
    eb:SetSize(width or 260, 20)
    eb:SetPoint("TOPLEFT", LABEL_X + 30, y[1])
    eb:SetText(tostring(ChatterNatter:GetSetting(key) or ""))
    local function Save(self)
        ChatterNatter:SetSetting(key, self:GetText() or "")
        if onChange then onChange() end
    end
    eb:SetScript("OnEnterPressed", function(self) Save(self); self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", Save)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    y[1] = y[1] - 30
    return eb
end

local function Secs(v) return v .. "s" end

--  Chat Features > Search & Repeats
function UI:CreateCF_Search(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }

    SectionTitle(sc, y, "Search")
    Check(sc, y, "Search button on chat windows (magnifier)", "showSearchButton", function()
        Refresh("ChatSearch")
    end)
    Note(sc, y, "Opens a search bar over the chat: type to filter the tab, matches are highlighted and links still work. Also: right-click menu > Search This Tab, /cn search [words], or a key binding.")
    y[1] = y[1] - 6
    ButtonRow(sc, y, {
        Button(sc, "Search now", 120, function()
            if ChatterNatter.ChatSearch then ChatterNatter.ChatSearch:Open() end
        end),
    })
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Repeated Messages")
    Check(sc, y, "Merge repeated messages into one line: \"(x3)\"", "collapseRepeats", function()
        Refresh("RepeatCollapse")
    end)
    Note(sc, y, "When the same player posts the same text again in Trade, LookingForGroup, General, Say or Yell, it isn't shown again; the first line counts the repeats instead.")
    Slider(sc, y, "ChatterNatterRepeatWindowSlider", "Merge repeats within:", 30, 600, 30,
        "collapseRepeatsWindow", 120, Secs)
    if IsSecureClient() then
        Note(sc, y, "Needs the ChatterNatter chat display (Advanced Features). Not used inside dungeons, raids, battlegrounds or arenas.")
    end

    sc:SetHeight(math.abs(y[1]) + 20)
end

--  Chat Features > Text Extras
function UI:CreateCF_TextExtras(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }

    SectionTitle(sc, y, "Names")
    Dropdown(sc, y, "Realm names after player names:", {
        { text = "Show in full (Name-Ravencrest)", value = "full" },
        { text = "Shorten (Name-Rav)", value = "short" },
        { text = "Hide (Name)", value = "hide" },
    }, "realmNameMode", "full", RedrawChat)
    Check(sc, y, "Show which game Battle.net friends are playing (icon before the name)", "bnetClientIcons", RedrawChat)
    Check(sc, y, "Highlight a player's lines when you hover their name", "hoverHighlightPlayer", function()
        Refresh("TextExtras")
    end)
    Note(sc, y, "Everyone else's lines fade while the mouse is on a name, so one person's conversation is easy to follow.", LABEL_X + 24)
    y[1] = y[1] - SECTION_GAP + 10

    SectionTitle(sc, y, "Links")
    Check(sc, y, "Icons before item, spell, achievement and currency links", "linkIcons", RedrawChat)
    Check(sc, y, "Item level inside gear links: [Sword (639)]", "linkItemLevel", RedrawChat)
    y[1] = y[1] - SECTION_GAP + 10

    SectionTitle(sc, y, "Clickable Words")
    Check(sc, y, "Invite words: click \"inv\" in someone's message to invite them", "clickableInvites", RedrawChat)
    TextBox(sc, y, "Words (comma separated):", "inviteWordsText", 260, RedrawChat)
    Check(sc, y, "Click a timestamp to copy that line", "clickableTimestamps", RedrawChat)
    y[1] = y[1] - SECTION_GAP + 10

    SectionTitle(sc, y, "Achievements")
    Check(sc, y, "[Grats] link after achievement announcements", "achievementGrats", RedrawChat)
    TextBox(sc, y, "Grats message (%s = their name):", "gratsText", 260)
    Note(sc, y, "Guild achievements are congratulated in guild chat, group members in your group chat, anyone else by whisper.", LABEL_X + 24)
    Check(sc, y, "Show the date you earned an achievement next to its link", "achievementDates", RedrawChat)
    y[1] = y[1] - SECTION_GAP + 10

    SectionTitle(sc, y, "Layout")
    Check(sc, y, "Indent wrapped lines (long messages line up under the text)", "indentWrappedLines", function()
        if ChatterNatter.RefreshChatFrames then pcall(ChatterNatter.RefreshChatFrames, ChatterNatter) end
    end)

    if IsSecureClient() then
        y[1] = y[1] - 6
        Note(sc, y, "These need the ChatterNatter chat display and pause inside dungeons, raids, battlegrounds and arenas, like the other text features.")
    end

    sc:SetHeight(math.abs(y[1]) + 20)
end

--  Appearance > Skin
local function SkinSwatch(parent, def)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(54, 34)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.25, 0.3, 0.35, 1) -- "game world" behind the panel
    local panel = f:CreateTexture(nil, "ARTWORK")
    panel:SetPoint("TOPLEFT", 6, -6)
    panel:SetPoint("BOTTOMRIGHT", -6, 6)
    local p = def.panel or { r = 0, g = 0, b = 0 }
    panel:SetColorTexture(p.r, p.g, p.b, def.noBackground and 0 or 0.85)
    local line = f:CreateTexture(nil, "OVERLAY")
    line:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 4, -4)
    line:SetSize(16, 2)
    local a = def.accent or { r = 1, g = 0.82, b = 0 }
    line:SetColorTexture(a.r, a.g, a.b, 1)
    local txt = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("CENTER", panel, "CENTER", 0, -2)
    txt:SetText("Aa")
    local edge = def.border or def.boxed
    if edge then
        for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local t = f:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(edge.r, edge.g, edge.b, math.max(0.5, edge.a or 1))
            if side == "TOP" or side == "BOTTOM" then
                t:SetPoint(side .. "LEFT", panel, side .. "LEFT", 0, 0)
                t:SetPoint(side .. "RIGHT", panel, side .. "RIGHT", 0, 0)
                t:SetHeight(def.boxed and 2 or 1)
            else
                t:SetPoint("TOP" .. side, panel, "TOP" .. side, 0, 0)
                t:SetPoint("BOTTOM" .. side, panel, "BOTTOM" .. side, 0, 0)
                t:SetWidth(def.boxed and 2 or 1)
            end
        end
    end
    return f
end

function UI:CreateApp_Skin(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }
    SectionTitle(sc, y, "Chat Skin")
    Note(sc, y, "Changes the chat background, its edge, the input box and the accent colour used for the selected tab. Background opacity is under Font, Size & Opacity.")
    y[1] = y[1] - 6

    local skins = ChatterNatter.Skins
    local radios = {}
    local function Update()
        local current = skins:GetCurrentKey()
        for key, rb in pairs(radios) do rb:SetChecked(key == current) end
    end

    for _, item in ipairs(skins:List()) do
        local row = CreateFrame("Button", nil, sc)
        row:SetPoint("TOPLEFT", LABEL_X, y[1])
        row:SetSize(470, 42)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.05)

        local rb = CreateFrame("CheckButton", nil, row, "UIRadioButtonTemplate")
        rb:SetPoint("LEFT", 2, 0)
        radios[item.value] = rb

        -- Preview built from the skin's own colours.
        local sw = SkinSwatch(row, skins:Get(item.value))
        sw:SetPoint("LEFT", rb, "RIGHT", 6, 0)

        local name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        name:SetPoint("TOPLEFT", sw, "TOPRIGHT", 10, -1)
        name:SetText(item.text)
        local desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
        desc:SetWidth(360)
        desc:SetJustifyH("LEFT")
        desc:SetTextColor(0.75, 0.75, 0.75)
        desc:SetText(item.description or "")

        local function Pick()
            ChatterNatter:SetSetting("chatSkin", item.value)
            Update()
            if ChatterNatter.RefreshAll then pcall(ChatterNatter.RefreshAll, ChatterNatter) end
        end
        row:SetScript("OnClick", Pick)
        rb:SetScript("OnClick", Pick)
        y[1] = y[1] - 48
    end
    Update()

    y[1] = y[1] - 6
    Note(sc, y, "The input box follows the skin unless you turn on your own input box style under Input Box & Padding.")
    sc:SetHeight(math.abs(y[1]) + 20)
end

--  Whispers > Whisper Pop-ups
function UI:CreateWhisper_Toasts(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }
    SectionTitle(sc, y, "Whisper Pop-ups")
    Check(sc, y, "Show a pop-up when someone whispers you", "whisperToasts", function()
        Refresh("WhisperToasts")
        -- Show a sample straight away so it's obvious the pop-ups are on.
        local t = ChatterNatter.WhisperToasts
        if t and t.Test and ChatterNatter:GetSetting("whisperToasts") == true then t:Test() end
    end)
    Note(sc, y, "Name in class colour and the start of the message. Left-click to reply (or open the conversation in the whisper window when that's on), right-click to dismiss. Hover to keep it open.")
    Check(sc, y, "Skip if that person's chat is already open in the whisper window", "whisperToastsHideWhenWindowOpen")
    Slider(sc, y, "ChatterNatterToastDurationSlider", "Show for:", 3, 20, 1, "whisperToastDuration", 7, Secs)

    local toasts = ChatterNatter.WhisperToasts
    local unlockBtn
    unlockBtn = Button(sc, "Unlock to Move", 120, function()
        if not toasts then return end
        toasts:SetUnlocked(not toasts:IsUnlocked())
        unlockBtn.text:SetText(toasts:IsUnlocked() and "Lock" or "Unlock to Move")
    end)
    ButtonRow(sc, y, {
        Button(sc, "Show Example", 120, function() if toasts then toasts:Test() end end),
        unlockBtn,
        Button(sc, "Reset Position", 120, function() if toasts then toasts:ResetPosition() end end),
    })
    if IsSecureClient() then
        Note(sc, y, "Inside dungeons, raids, battlegrounds and arenas the game protects whisper details: the pop-up still shows, but replies wait until you leave.")
    end
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Mention Pop-ups")
    Check(sc, y, "Show a pop-up when someone says my name", "mentionToasts", function()
        Refresh("Mentions")
        local t = ChatterNatter.WhisperToasts
        if t and t.TestMention and ChatterNatter:GetSetting("mentionToasts") == true then t:TestMention() end
    end)
    Note(sc, y, "Covers guild, officer, party, raid, instance, say, yell and emotes. Shows who said it and where, using the same pop-up as whispers (same place, same time on screen). Left-click to whisper them back.")
    Check(sc, y, "Also in public channels (Trade, General, LookingForGroup)", "mentionToastsChannels", nil, 20)
    ButtonRow(sc, y, {
        Button(sc, "Show Example", 120, function()
            local t = ChatterNatter.WhisperToasts
            if t and t.TestMention then t:TestMention() end
        end),
    })
    Note(sc, y, "To colour your name in the chat line itself, turn on Keyword Highlighting (your name is always one of the keywords).")
    if IsSecureClient() then
        Note(sc, y, "Inside dungeons, raids, battlegrounds and arenas the game hides chat text from addons, so there are no mention pop-ups there.")
    end
    sc:SetHeight(math.abs(y[1]) + 20)
end

--  Chat Features > Chat Tools
function UI:CreateCF_Tools(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }

    SectionTitle(sc, y, "Longer Scrollback")
    Note(sc, y, "How many lines each chat tab keeps, so you can scroll further back. The game normally keeps about 128.")
    Slider(sc, y, "ChatterNatterScrollbackSlider", "Lines per tab:", 0, 2000, 100, "chatScrollback", 0,
        function(v) return (v == 0) and "Game default" or tostring(v) end)
    Note(sc, y, "Takes effect after /reload. Very high numbers use a little more memory.")
    if IsSecureClient() then
        Note(sc, y, "If chat ever stops showing messages inside instances, set this back to Game default.")
    end
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Clear Chat")
    Note(sc, y, "Type |cffffd100/clear|r to empty the chat tab you're looking at, or |cffffd100/clear all|r for every tab. Cleared lines don't come back with the saved chat history. (|cffffd100/cn clear|r does the same if another addon already uses /clear.)")
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Login Messages")
    Check(sc, y, "Hide addon login messages", "hideLoginMessages")
    Note(sc, y, "When you log in or /reload, hides the lines addons print while loading (\"... loaded\", \"Type /x for settings\", guide messages) and the played-time line. Real chat, system messages and the guild message of the day stay. Takes effect from the next /reload.")
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Trade / LFG Tab")
    Note(sc, y, "Moves the busy public channels out of your General tab into their own tab. Turning this on:")
    Note(sc, y, "  - adds a new chat tab called |cffffd100Trade|r\n  - shows the Trade, LookingForGroup and Services channels in it\n  - takes those channels out of your other tabs, so General is just guild, party, say, whispers and so on", LABEL_X + 6)
    Note(sc, y, "Turning it off puts the channels back exactly where they were and closes the tab. Nothing else in your chat setup changes. This is per character.")
    local P = ChatterNatter.TradeTab
    local cb, status
    local function UpdateStatus()
        local text, on = "Off", false
        if P and P.Status then text, on = P:Status() end
        cb:SetChecked(on)
        if on then
            status:SetText("|cff33ff33Trade / LFG tab: " .. text .. "|r")
        else
            status:SetText("|cff9a9a9aTrade / LFG tab: " .. text .. "|r")
        end
    end
    cb = Check(sc, y, "Use a separate Trade / LFG tab", "tradeTab", function(on)
        if not P then return end
        P:Set(on)
        UpdateStatus()
    end)
    status = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    status:SetPoint("TOPLEFT", LABEL_X + 4, y[1])
    y[1] = y[1] - 22
    UpdateStatus()
    sc:HookScript("OnShow", UpdateStatus)
    if IsSecureClient() then
        Note(sc, y, "Works straight away. If the chat tabs look out of place afterwards, a /reload tidies them up.")
    end

    sc:SetHeight(math.abs(y[1]) + 20)
end

--  Loot > Loot Window
function UI:CreateLoot_Tracker(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }
    SectionTitle(sc, y, "Loot Window")
    Check(sc, y, "Track loot in a separate loot window", "lootTracker", function() Refresh("LootTracker") end)
    Note(sc, y, "Lists what you loot with icons and vendor value, and keeps a running total: session time, value of your items, money looted and gold per hour. Filter by quality and switch between your loot and everyone's in the window itself.")
    Check(sc, y, "Show my loot and money only in the loot window (not in chat)", "lootTrackerHideInChat",
        function() Refresh("LootTracker") end)
    ButtonRow(sc, y, {
        Button(sc, "Open Loot Window", 140, function()
            local lt = ChatterNatter.LootTracker
            if not lt then return end
            if not lt:IsEnabled() then
                print("|cff00ff00ChatterNatter:|r Turn on \"Track loot in a separate loot window\" first.")
                return
            end
            lt:Open()
        end),
        Button(sc, "Reset Session", 120, function()
            if ChatterNatter.LootTracker then ChatterNatter.LootTracker:Reset() end
            print("|cff00ff00ChatterNatter:|r Loot session reset.")
        end),
    })
    Note(sc, y, "Open it any time with /cn loot or a key binding. The session carries over /reload until you reset it.")
    if IsSecureClient() then
        Note(sc, y, "On this game version some loot lines inside instances are protected and can't be read; those are skipped.")
    end
    sc:SetHeight(math.abs(y[1]) + 20)
end

--  Profiles > Profiles & Sharing
function UI:ShowExportDialog(profileName)
    local P = ChatterNatter.Profiles
    if not (P and P.Export and ChatterNatter.Dialogs) then return end
    local code, err = P:Export(profileName)
    if not code then
        print("|cffff0000ChatterNatter:|r " .. tostring(err))
        return
    end
    local d = ChatterNatter.Dialogs.ShowMultiLineEditBox(
        "Your ChatterNatter settings as a code.\nPress Ctrl+A then Ctrl+C to copy it, and paste it anywhere to share.",
        code, CLOSE or "Close", CANCEL or "Cancel", nil)
    if d and d.editBox then
        d.editBox:HighlightText()
        d.editBox:SetScript("OnTextChanged", function(self, userInput)
            if userInput then self:SetText(code); self:HighlightText() end
        end)
    end
end

-- onDone(name) is called after a successful import so the caller can refresh.
function UI:ShowImportDialog(onDone)
    local P = ChatterNatter.Profiles
    local D = ChatterNatter.Dialogs
    if not (P and P.Import and D) then return end

    local function DoImport(code, name)
        local ok, err = P:Import(code, name)
        if ok then
            print("|cff00ff00ChatterNatter:|r Settings imported and loaded as profile \"" .. name .. "\".")
            if onDone then onDone(name)
            elseif UI.OnProfileImported then UI.OnProfileImported(name) end   -- e.g. /cn import
            if UI.settingsFrame and UI.settingsFrame:IsShown() then UI:UpdateSettingsWindow() end
        else
            print("|cffff0000ChatterNatter:|r " .. tostring(err))
        end
    end

    local function AskName(code)
        local d = D.ShowEditBox("Name this imported profile:", "Import", CANCEL or "Cancel", function(name)
            name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if name == "" then
                print("|cffff0000ChatterNatter:|r Profile name is required.")
                return
            end
            local exists = false
            for _, n in ipairs(P:List()) do if n == name then exists = true break end end
            if exists then
                D.ShowConfirm("A profile called \"" .. name .. "\" already exists.\nReplace it?", YES, NO,
                    function() DoImport(code, name) end)
            else
                DoImport(code, name)
            end
        end)
        if d and d.editBox then
            d.editBox:SetText("Imported")
            d.editBox:HighlightText()
        end
    end

    D.ShowMultiLineEditBox(
        "Paste a ChatterNatter settings code (starts with CN1!), then click Next.\nYou'll be asked to name it, then it's saved as a profile and loaded.",
        "", NEXT or "Next", CANCEL or "Cancel",
        function(text)
            local code = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if code == "" then
                print("|cffff0000ChatterNatter:|r Nothing was pasted.")
                return
            end
            -- Check the code before asking for a name, so a bad paste fails early.
            local SC = ChatterNatter.ShareCode
            if SC and SC.Decode then
                local data, err = SC.Decode(code)
                if not data then
                    print("|cffff0000ChatterNatter:|r " .. tostring(err))
                    return
                end
            end
            AskName(code)
        end)
end

function UI:CreateProfiles_Share(parent)
    local _, sc = MakeScrollSection(parent)
    local y = { -10 }
    local P = ChatterNatter.Profiles

    SectionTitle(sc, y, "Profiles")
    Note(sc, y, "A profile is a saved copy of all your ChatterNatter settings (abbreviations, keywords, alt names, sounds and tab colours too), shared by every character on this account.")

    local selected
    local dd = ChatterNatter.Dropdown:Create(sc, nil, DROPDOWN_WIDTH, {
        defaultText = "Choose a profile...",
        onChange = function(value) selected = (value ~= "__none") and value or nil end,
    })
    dd:SetPoint("TOPLEFT", sc, "TOPLEFT", LABEL_X, y[1])
    local function Fill()
        local items = {}
        for _, n in ipairs(P:List()) do items[#items + 1] = { text = n, value = n } end
        if #items == 0 then items[1] = { text = "(no profiles yet)", value = "__none" } end
        ChatterNatter.Dropdown:SetItems(dd, items)
        if selected then ChatterNatter.Dropdown:SetValue(dd, selected) end
    end
    Fill()
    UI.OnProfileImported = function(name) selected = name; Fill() end
    y[1] = y[1] - 40

    ButtonRow(sc, y, {
        Button(sc, "Load", 90, function()
            if not selected then return end
            local ok, err = P:Apply(selected, "account")
            print(ok and ("|cff00ff00ChatterNatter:|r Loaded profile " .. selected .. ".")
                or ("|cffff0000ChatterNatter:|r " .. tostring(err)))
        end),
        Button(sc, "Delete", 90, function()
            if not selected then return end
            local name = selected
            ChatterNatter.Dialogs.ShowConfirm("Delete the profile \"" .. name .. "\"?", YES, NO, function()
                P:Delete(name)
                selected = nil
                Fill()
                ChatterNatter.Dropdown:SetValue(dd, nil, "Choose a profile...")
            end)
        end),
        Button(sc, "Export This Profile", 140, function()
            if selected then UI:ShowExportDialog(selected) end
        end),
    })
    ButtonRow(sc, y, {
        Button(sc, "Save Current Settings As...", 200, function()
            ChatterNatter.Dialogs.ShowEditBox("Name for this profile:", SAVE or "Save", CANCEL or "Cancel", function(name)
                local ok, err = P:Save(name)
                if ok then
                    selected = name:gsub("^%s+", ""):gsub("%s+$", "")
                    Fill()
                    print("|cff00ff00ChatterNatter:|r Saved profile " .. selected .. ".")
                else
                    print("|cffff0000ChatterNatter:|r " .. tostring(err))
                end
            end)
        end),
    })
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Share Settings")
    Note(sc, y, "Turn your current settings into one line of text to give to a friend or guildmate, or paste theirs. Imported codes are checked and only ever change ChatterNatter settings.")
    ButtonRow(sc, y, {
        Button(sc, "Export Code", 120, function() UI:ShowExportDialog() end),
        Button(sc, "Import Code", 120, function()
            UI:ShowImportDialog(function(name)
                selected = name
                Fill()
            end)
        end),
    })
    y[1] = y[1] - SECTION_GAP

    SectionTitle(sc, y, "Key Bindings")
    Note(sc, y, "Bind keys for search, copy chat, the whisper window, the loot window, scroll to bottom and settings in the game's Keybindings menu, under AddOns > ChatterNatter.")
    sc:SetScript("OnShow", Fill)
    sc:SetHeight(math.abs(y[1]) + 20)
end
