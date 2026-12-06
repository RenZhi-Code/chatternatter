local addonName, ChatterNatter = ...

-- Dialog helpers
-- Provides clean dialog boxes for input, confirmation, etc.

local Dialogs = {}

-- Generate a dialog frame
local function GenerateDialog()
    local dialog = CreateFrame("Frame", "ChatterNatterDialog" .. math.random(10000, 99999), UIParent, "BackdropTemplate")
    dialog:SetToplevel(true)
    table.insert(UISpecialFrames, dialog:GetName())
    dialog:SetPoint("CENTER")
    dialog:EnableMouse(true)
    dialog:SetFrameStrata("DIALOG")
    dialog:SetMovable(true)
    dialog:SetClampedToScreen(true)

    dialog:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
    dialog:SetBackdropColor(0, 0, 0, 0.9)

    dialog:SetSize(400, 120)

    dialog.text = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    dialog.text:SetPoint("TOP", 0, -20)
    dialog.text:SetPoint("LEFT", 20, 0)
    dialog.text:SetPoint("RIGHT", -20, 0)
    dialog.text:SetJustifyH("CENTER")
    dialog.text:SetJustifyV("TOP")

    dialog:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self:StartMoving()
        end
    end)

    dialog:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
    end)

    return dialog
end

function Dialogs.ShowEditBox(promptText, acceptText, cancelText, confirmCallback)
    local dialog = GenerateDialog()
    dialog:SetSize(400, 130)

    dialog.editBox = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
    dialog.editBox:SetAutoFocus(false)
    dialog.editBox:SetSize(300, 30)
    dialog.editBox:SetPoint("CENTER", 0, -10)
    dialog.editBox:SetFontObject(ChatFontNormal)

    dialog.acceptButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    dialog.acceptButton:SetSize(80, 22)
    dialog.acceptButton:SetText(acceptText or ACCEPT)
    dialog.acceptButton:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -5, 15)

    dialog.cancelButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    dialog.cancelButton:SetSize(80, 22)
    dialog.cancelButton:SetText(cancelText or CANCEL)
    dialog.cancelButton:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 5, 15)

    dialog.text:SetText(promptText or "")

    dialog.acceptButton:SetScript("OnClick", function()
        local text = dialog.editBox:GetText()
        dialog:Hide()
        if confirmCallback then
            confirmCallback(text)
        end
    end)

    dialog.cancelButton:SetScript("OnClick", function()
        dialog:Hide()
    end)

    dialog.editBox:SetScript("OnEnterPressed", function()
        local text = dialog.editBox:GetText()
        dialog:Hide()
        if confirmCallback then
            confirmCallback(text)
        end
    end)

    dialog.editBox:SetScript("OnEscapePressed", function()
        dialog:Hide()
    end)

    dialog.editBox:SetText("")
    dialog:Show()
    dialog.editBox:SetFocus()

    return dialog
end

function Dialogs.ShowMultiLineEditBox(promptText, initialText, acceptText, cancelText, confirmCallback)
    local dialog = GenerateDialog()
    dialog:SetSize(520, 420)

    dialog.text:SetText(promptText or "")
    dialog.text:ClearAllPoints()
    dialog.text:SetPoint("TOP", 0, -20)
    dialog.text:SetPoint("LEFT", 20, 0)
    dialog.text:SetPoint("RIGHT", -20, 0)
    dialog.text:SetJustifyH("LEFT")

    local scrollFrame = CreateFrame("ScrollFrame", nil, dialog, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 20, -70)
    scrollFrame:SetPoint("BOTTOMRIGHT", -40, 55)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetWidth(440)
    -- A multi-line EditBox with no height is 0px tall: once it loses focus there
    -- is nothing to click to get it back, so Ctrl+V / Ctrl+C go nowhere. Give it
    -- the full visible height and lift the default character limits so long
    -- share codes are not truncated on paste.
    editBox:SetHeight(290)
    if editBox.SetMaxLetters then editBox:SetMaxLetters(0) end
    if editBox.SetMaxBytes then editBox:SetMaxBytes(0) end
    editBox:EnableMouse(true)
    editBox:SetScript("OnEscapePressed", function() dialog:Hide() end)
    scrollFrame:SetScrollChild(editBox)

    -- Keep the cursor in view when the text is longer than the box.
    if _G.ScrollingEdit_OnCursorChanged and _G.ScrollingEdit_OnUpdate then
        editBox:SetScript("OnCursorChanged", _G.ScrollingEdit_OnCursorChanged)
        editBox:SetScript("OnUpdate", function(self, elapsed)
            _G.ScrollingEdit_OnUpdate(self, elapsed, scrollFrame)
        end)
    end

    -- Clicking anywhere in the text area puts the cursor back in the box.
    scrollFrame:EnableMouse(true)
    scrollFrame:SetScript("OnMouseDown", function() editBox:SetFocus() end)

    dialog.editBox = editBox

    dialog.acceptButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    dialog.acceptButton:SetSize(110, 24)
    dialog.acceptButton:SetText(acceptText or ACCEPT)
    dialog.acceptButton:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -5, 18)

    dialog.cancelButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    dialog.cancelButton:SetSize(110, 24)
    dialog.cancelButton:SetText(cancelText or CANCEL)
    dialog.cancelButton:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 5, 18)

    dialog.acceptButton:SetScript("OnClick", function()
        local text = dialog.editBox:GetText()
        dialog:Hide()
        if confirmCallback then
            confirmCallback(text)
        end
    end)

    dialog.cancelButton:SetScript("OnClick", function()
        dialog:Hide()
    end)

    dialog.editBox:SetScript("OnEnterPressed", function()
        -- In multi-line mode, Enter adds newline; use Ctrl+Enter to accept
        if IsControlKeyDown and IsControlKeyDown() then
            local text = dialog.editBox:GetText()
            dialog:Hide()
            if confirmCallback then
                confirmCallback(text)
            end
        end
    end)

    dialog.editBox:SetText(initialText or "")
    dialog:Show()
    dialog.editBox:SetFocus()

    return dialog
end

function Dialogs.ShowConfirm(promptText, yesText, noText, confirmCallback)
    local dialog = GenerateDialog()
    dialog:SetSize(400, 120)

    dialog.text:SetText(promptText or "")

    dialog.acceptButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    dialog.acceptButton:SetSize(80, 22)
    dialog.acceptButton:SetText(yesText or YES)
    dialog.acceptButton:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -5, 15)

    dialog.cancelButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    dialog.cancelButton:SetSize(80, 22)
    dialog.cancelButton:SetText(noText or NO)
    dialog.cancelButton:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 5, 15)

    dialog.acceptButton:SetScript("OnClick", function()
        dialog:Hide()
        if confirmCallback then
            confirmCallback()
        end
    end)

    dialog.cancelButton:SetScript("OnClick", function()
        dialog:Hide()
    end)

    dialog:Show()

    return dialog
end

-- Show an acknowledge dialog (OK only)
function Dialogs.ShowAcknowledge(promptText)
    local dialog = GenerateDialog()
    dialog:SetSize(400, 100)

    dialog.text:SetText(promptText or "")

    local okButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    okButton:SetSize(80, 22)
    okButton:SetText(OKAY)
    okButton:SetPoint("BOTTOM", dialog, "BOTTOM", 0, 15)

    okButton:SetScript("OnClick", function()
        dialog:Hide()
    end)

    dialog:Show()

    return dialog
end

ChatterNatter.Dialogs = Dialogs
