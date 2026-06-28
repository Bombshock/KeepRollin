-- KeepRollin.lua
-- Tracks /rnd roll sequences; counts +/- the opening max based on who rolls 1 first.

local addonName, addon = ...

local L = addon.L

-- ─────────────────────────────────────────────
-- State
-- ─────────────────────────────────────────────

local playerName = nil   -- set on PLAYER_LOGIN

-- Active sequence:
--   seq.max            = the max from the very first roll of this sequence
--   seq.currentMax     = the max to match right now (changes each round)
--   seq.initiated      = true if YOU started the sequence (rolled first)
--   seq.opponent       = name of the other player (nil until first non-me roll seen)
local seq = nil

local sessionScore  = 0
local overallScore  = 0
local sessionWins   = 0
local sessionLosses = 0
local overallWins   = 0
local overallLosses = 0

-- history: array of {won=bool, amount=number, opponent=string}, newest first
local history = {}
local MAX_HISTORY     = 10
local HISTORY_DISPLAY = 5

local autoRoll = false

-- ─────────────────────────────────────────────
-- Formatting helpers
-- ─────────────────────────────────────────────

local THOUSANDS_SEP = (GetLocale() == "deDE") and "." or ","
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t"

local function FormatNumber(n)
    local s = tostring(math.abs(n)):reverse():gsub("(%d%d%d)", "%1" .. THOUSANDS_SEP):reverse()
    if s:sub(1, 1) == THOUSANDS_SEP then s = s:sub(2) end
    return (n < 0 and "-" or "") .. s
end

local function FormatScore(n)
    local abs = math.abs(n)
    local s = tostring(abs)
    s = s:reverse():gsub("(%d%d%d)", "%1" .. THOUSANDS_SEP):reverse()
    if s:sub(1, 1) == THOUSANDS_SEP then s = s:sub(2) end
    local sign = n < 0 and "-" or ""
    return sign .. s .. " " .. GOLD_ICON
end

-- ─────────────────────────────────────────────
-- Forward declarations
-- ─────────────────────────────────────────────
local ui
local UpdateUI
local minimapBtn

-- ─────────────────────────────────────────────
-- History helpers
-- ─────────────────────────────────────────────

local function AddHistory(won, amount, opponent)
    table.insert(history, 1, {
        won      = won,
        amount   = amount,
        opponent = opponent or L.HISTORY_UNKNOWN,
    })
    if #history > MAX_HISTORY then
        table.remove(history)
    end
    if KeepRollinDB then
        KeepRollinDB.history = history
    end
end

-- ─────────────────────────────────────────────
-- Sequence helpers
-- ─────────────────────────────────────────────

local function ResetSequence()
    seq = nil
end

local function SaveAllToDB()
    if not KeepRollinDB then return end
    KeepRollinDB.overallScore   = overallScore
    KeepRollinDB.overallWins    = overallWins
    KeepRollinDB.overallLosses  = overallLosses
    KeepRollinDB.history        = history
    KeepRollinDB.autoRoll       = autoRoll
    KeepRollinDB.windowOpen     = ui:IsShown()
    local point, _, relPoint, x, y = ui:GetPoint(1)
    if point then
        KeepRollinDB.winPos = { point = point, relPoint = relPoint, x = x, y = y }
    end
end

local function ApplyScore(won, isFinalFirst)
    local delta   = won and seq.max or -seq.max
    local opponent = seq.opponent or L.HISTORY_UNKNOWN

    sessionScore = sessionScore + delta
    overallScore = overallScore + delta
    if won then
        sessionWins  = sessionWins  + 1
        overallWins  = overallWins  + 1
    else
        sessionLosses  = sessionLosses  + 1
        overallLosses  = overallLosses  + 1
    end

    SaveAllToDB()
    AddHistory(won, math.abs(delta), opponent)

    local sign = delta >= 0 and "|cff00FF00+" or "|cffFF3333"
    local template = isFinalFirst and L.ROUND_OVER_FIRST or L.ROUND_OVER
    print(string.format(
        template,
        sign, FormatScore(math.abs(delta)), FormatScore(sessionScore)
    ))
    ResetSequence()
    UpdateUI()
end

-- ─────────────────────────────────────────────
-- UI
-- ─────────────────────────────────────────────

local function CreateUI()
    local win = CreateFrame("Frame", "KeepRollinWindow", UIParent, "BackdropTemplate")
    win:SetSize(270, 296)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetFrameStrata("HIGH")
    win:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
        tile = true, tileSize = 32, edgeSize = 20,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    win:SetBackdropColor(0.05, 0.05, 0.1, 0.95)
    win:SetBackdropBorderColor(1, 1, 1, 1)

    local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", win, "TOP", 0, -10)
    title:SetText(L.TITLE)

    -- Session score line
    local scoreLabel = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    scoreLabel:SetPoint("TOP", title, "BOTTOM", 0, -4)
    scoreLabel:SetWidth(250)
    win.scoreLabel = scoreLabel

    -- Overall score line
    local overallLabel = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    overallLabel:SetPoint("TOP", scoreLabel, "BOTTOM", 0, -2)
    overallLabel:SetWidth(250)
    win.overallLabel = overallLabel

    -- Status line (sequence max / roll now)
    local status = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    status:SetPoint("TOP", overallLabel, "BOTTOM", 0, -6)
    status:SetWidth(250)
    win.status = status

    -- Opponent line
    local opponentLabel = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    opponentLabel:SetPoint("TOP", status, "BOTTOM", 0, -2)
    opponentLabel:SetWidth(250)
    win.opponentLabel = opponentLabel

    -- ── History section ──────────────────────────────────────────────────

    local divider = win:CreateTexture(nil, "ARTWORK")
    divider:SetSize(240, 1)
    divider:SetPoint("TOP", opponentLabel, "BOTTOM", 0, -8)
    divider:SetColorTexture(0.4, 0.35, 0.1, 0.8)
    win.divider = divider

    local histTitle = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    histTitle:SetPoint("TOP", divider, "BOTTOM", 0, -4)
    histTitle:SetText("|cffFFD700" .. L.HISTORY_TITLE .. "|r")
    win.histTitle = histTitle

    win.histRows = {}
    local anchor = histTitle
    for i = 1, HISTORY_DISPLAY do
        local row = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row:SetPoint("TOP", anchor, "BOTTOM", 0, i == 1 and -4 or -2)
        row:SetWidth(250)
        win.histRows[i] = row
        anchor = row
    end

    -- ── Abort button (active sequence only) ─────────────────────────────

    local abortBtn = CreateFrame("Button", nil, win, "GameMenuButtonTemplate")
    abortBtn:SetSize(80, 22)
    abortBtn:SetPoint("BOTTOMLEFT", win, "BOTTOM", -120, 46)
    abortBtn:SetText(L.ABORT_BTN)
    abortBtn:SetScript("OnClick", function()
        ResetSequence()
        UpdateUI()
    end)
    win.abortBtn = abortBtn

    -- ── Auto-roll checkbox ───────────────────────────────────────────────

    local autoRollCheck = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
    autoRollCheck:SetSize(24, 24)
    autoRollCheck:SetPoint("BOTTOMLEFT", win, "BOTTOM", 10, 46)
    autoRollCheck.text:SetText(L.AUTO_ROLL)
    autoRollCheck.text:SetFontObject("GameFontNormalSmall")
    autoRollCheck.text:SetWidth(90)
    autoRollCheck.text:SetWordWrap(false)
    autoRollCheck.text:SetNonSpaceWrap(false)
    autoRollCheck:SetScript("OnClick", function(self)
        autoRoll = self:GetChecked()
        if KeepRollinDB then KeepRollinDB.autoRoll = autoRoll end
    end)
    win.autoRollCheck = autoRollCheck

    -- ── Roll button (active sequence) ────────────────────────────────────

    local btn = CreateFrame("Button", nil, win, "GameMenuButtonTemplate")
    btn:SetSize(200, 28)
    btn:SetPoint("BOTTOM", win, "BOTTOM", 0, 14)
    btn:SetEnabled(false)
    btn:Hide()
    btn:SetScript("OnClick", function()
        if seq then
            RandomRoll(1, seq.currentMax)
        end
    end)
    win.btn = btn

    -- ── Max value input (no active sequence) ─────────────────────────────

    local input = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    input:SetSize(130, 20)
    input:SetPoint("BOTTOMLEFT", win, "BOTTOM", -120, 18)
    input:SetAutoFocus(false)
    input:SetMaxLetters(11)
    input:SetText("50" .. THOUSANDS_SEP .. "000")
    input:SetTextInsets(4, 20, 0, 0)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local inputIcon = input:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    inputIcon:SetPoint("RIGHT", input, "RIGHT", -4, 0)
    inputIcon:SetText(GOLD_ICON)

    local updatingText = false
    input:SetScript("OnTextChanged", function(self, userInput)
        if not userInput or updatingText then return end
        local cursor = self:GetCursorPosition()
        local raw = self:GetText():gsub("[^%d]", "")
        if #raw > 7 then raw = raw:sub(1, 7) end
        local formatted = raw:reverse():gsub("(%d%d%d)", "%1" .. THOUSANDS_SEP):reverse()
        if formatted:sub(1, 1) == THOUSANDS_SEP then formatted = formatted:sub(2) end
        local oldBefore = (self:GetText():sub(1, cursor):gsub("[^" .. THOUSANDS_SEP .. "]", ""))
        local newBefore = (formatted:sub(1, cursor):gsub("[^" .. THOUSANDS_SEP .. "]", ""))
        local cursorAdj = cursor + (#newBefore - #oldBefore)
        updatingText = true
        self:SetText(formatted)
        self:SetCursorPosition(cursorAdj)
        updatingText = false
    end)

    local function GetInputValue()
        return tonumber((input:GetText():gsub("[^%d]", ""))) or 50000
    end
    win.input = input
    win.GetInputValue = GetInputValue

    -- Start roll button (no active sequence)
    local startBtn = CreateFrame("Button", nil, win, "GameMenuButtonTemplate")
    startBtn:SetSize(100, 28)
    startBtn:SetPoint("BOTTOMRIGHT", win, "BOTTOM", 120, 14)
    startBtn:SetText(L.START_ROLL_BTN)
    startBtn:SetScript("OnClick", function()
        local max = GetInputValue()
        if max >= 1 then
            RandomRoll(1, max)
        end
    end)
    win.startBtn = startBtn

    -- Close button
    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() win:Hide() end)

    win:SetScript("OnShow", function() if UpdateUI then UpdateUI() end end)
    win:Hide()
    return win
end

ui = CreateUI()

-- ─────────────────────────────────────────────
-- UpdateUI
-- ─────────────────────────────────────────────

UpdateUI = function()
    -- Score lines
    local sc = sessionScore >= 0 and "|cff00FF00" or "|cffFF3333"
    ui.scoreLabel:SetText(string.format(L.SESSION_SCORE,
        sc, FormatScore(sessionScore), sessionWins, sessionLosses))

    local oc = overallScore >= 0 and "|cff00FF00" or "|cffFF3333"
    ui.overallLabel:SetText(string.format(L.OVERALL_SCORE,
        oc, FormatScore(overallScore), overallWins, overallLosses))

    -- Sequence status
    if seq then
        ui.status:SetText(string.format(L.SEQ_STATUS, FormatNumber(seq.max), FormatNumber(seq.currentMax)))
        if seq.opponent then
            ui.opponentLabel:SetText(string.format(L.SEQ_OPPONENT, seq.opponent))
        else
            ui.opponentLabel:SetText("")
        end
        ui.btn:SetText(string.format(L.ROLL_BTN, seq.currentMax))
        ui.btn:SetEnabled(not seq.lastRolledByMe and not autoRoll)
        ui.btn:Show()
        ui.abortBtn:Show()
        ui.input:Hide()
        ui.startBtn:Hide()
        ui:Show()
    else
        ui.status:SetText(L.WAITING)
        ui.opponentLabel:SetText("")
        ui.btn:Hide()
        ui.abortBtn:Hide()
        ui.input:Show()
        ui.startBtn:Show()
    end
    ui.autoRollCheck:Show()

    -- History rows
    if #history == 0 then
        ui.histRows[1]:SetText(L.HISTORY_EMPTY)
        for i = 2, HISTORY_DISPLAY do
            ui.histRows[i]:SetText("")
        end
    else
        for i = 1, HISTORY_DISPLAY do
            local entry = history[i]
            if entry then
                local template = entry.won and L.HISTORY_WIN or L.HISTORY_LOSS
                ui.histRows[i]:SetText(string.format(template,
                    FormatScore(entry.amount), entry.opponent))
            else
                ui.histRows[i]:SetText("")
            end
        end
    end
end

UpdateUI()

-- ─────────────────────────────────────────────
-- Roll parsing
-- ─────────────────────────────────────────────

local function ParseRoll(msg)
    -- Name stops at first space or "-" (hyphen starts a realm suffix like Name-Realm).
    -- [^%s%-]+ captures the bare name; [^%s]* skips the optional realm suffix.
    -- .+ then skips the verb/text words before the result number.
    local player, result, minVal, maxVal = string.match(msg, "^([^%s%-]+)[^%s]*%s+.+%s+(%d+)%s+%((%d+)-(%d+)%)[.]?$")
    if player then
        return player, tonumber(result), tonumber(minVal), tonumber(maxVal)
    end
end

-- ─────────────────────────────────────────────
-- Core logic
-- ─────────────────────────────────────────────

local function IsGroupMember(name)
    local units = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            units[#units + 1] = "raid" .. i
        end
    elseif IsInGroup() then
        for i = 1, GetNumGroupMembers() - 1 do
            units[#units + 1] = "party" .. i
        end
        units[#units + 1] = "player"
    end
    for _, unit in ipairs(units) do
        if UnitName(unit) == name then
            return true
        end
    end
    return false
end

local function HandleRoll(player, result, maxVal)
    if maxVal > 1000 and not ui:IsShown() and IsGroupMember(player) then
        ui:Show()
    end

    local isMe = (player == playerName)

    -- Track opponent: first non-me player we see in any context
    local function SetOpponentIfUnknown(name)
        if not isMe and seq and not seq.opponent then
            seq.opponent = name
        end
    end

    -- ── No active sequence: this roll starts one ──────────────────────────
    if not seq and maxVal == 100 then return end

    if not seq then
        if result == 1 then
            -- Opener rolled a 1 on their own opening roll — ignore and reset
            if isMe then return end
            -- Opponent opened with a 1 — they lose
            local delta = maxVal
            sessionScore = sessionScore + delta
            overallScore = overallScore + delta
            sessionWins  = sessionWins  + 1
            overallWins  = overallWins  + 1
            SaveAllToDB()

            AddHistory(true, maxVal, player)

            print(string.format(
                L.ROUND_OVER_FIRST,
                "|cff00FF00+", FormatScore(delta), FormatScore(sessionScore)
            ))
            UpdateUI()
            return
        end
        seq = {
            max            = maxVal,
            currentMax     = result,
            initiated      = isMe,
            lastRolledByMe = isMe,
            opponent       = (not isMe) and player or nil,
        }
        UpdateUI()
        -- Opponent opened the sequence; it's our turn
        if not isMe and autoRoll then
            RandomRoll(1, seq.currentMax)
        end
        return
    end

    -- ── Active sequence: only care about rolls matching currentMax ─────────
    if maxVal ~= seq.currentMax then
        return
    end

    SetOpponentIfUnknown(player)

    if result == 1 then
        ApplyScore(not isMe, false)
        return
    end

    seq.currentMax     = result
    seq.lastRolledByMe = isMe
    UpdateUI()
    -- Opponent just rolled; it's our turn
    if not isMe and autoRoll then
        RandomRoll(1, seq.currentMax)
    end
end

-- ─────────────────────────────────────────────
-- Event handler
-- ─────────────────────────────────────────────

local wasShownBeforeCombat = false

local frame = CreateFrame("Frame", "KeepRollinFrame", UIParent)
frame:RegisterEvent("CHAT_MSG_SYSTEM")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_LOGOUT")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... == addonName then
            KeepRollinDB = KeepRollinDB or {}
            -- PLAYER_ENTERING_WORLD handles all state loading and UI refresh
            print(L.LOADED)
        end

    elseif event == "PLAYER_LOGIN" then
        playerName = UnitName("player")
        KeepRollinDB = KeepRollinDB or {}
        overallScore  = KeepRollinDB.overallScore  or 0
        overallWins   = KeepRollinDB.overallWins   or 0
        overallLosses = KeepRollinDB.overallLosses or 0
        history       = KeepRollinDB.history       or {}
        autoRoll      = KeepRollinDB.autoRoll      or false
        ui.autoRollCheck:SetChecked(autoRoll)
        if KeepRollinDB.windowOpen then ui:Show() end
        if KeepRollinDB.winPos then
            local p = KeepRollinDB.winPos
            ui:ClearAllPoints()
            ui:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
        end
        minimapBtn.Init()
        UpdateUI()

    elseif event == "PLAYER_LOGOUT" then
        SaveAllToDB()

    elseif event == "PLAYER_REGEN_DISABLED" then
        wasShownBeforeCombat = ui:IsShown()
        if wasShownBeforeCombat then
            ui:Hide()
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        if wasShownBeforeCombat then
            ui:Show()
            wasShownBeforeCombat = false
        end

    elseif event == "CHAT_MSG_SYSTEM" then
        local msg = ...
        if KeepRollinDB and KeepRollinDB.debug then
            local ok, str = pcall(tostring, msg)
            print("|cffFFFF00[RM debug]|r " .. (ok and str or "<secret>"))
        end
        local ok, player, result, minVal, maxVal = pcall(ParseRoll, msg)
        if ok and player and result and maxVal then
            HandleRoll(player, result, maxVal)
        end
    end
end)

-- ─────────────────────────────────────────────
-- Minimap button
-- ─────────────────────────────────────────────

local function CreateMinimapButton()
    local RADIUS = 80  -- distance from minimap centre

    local btn = CreateFrame("Button", "KeepRollinMinimapBtn", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)

    -- Circular mask so it looks like a standard minimap icon
    local mask = btn:CreateMaskTexture()
    mask:SetAllPoints()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetAllPoints()
    icon:SetTexture("Interface\\Icons\\inv_misc_dice_02")
    icon:AddMaskTexture(mask)

    -- Highlight ring
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    -- Border
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("CENTER")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function UpdatePosition(angle)
        local rad = math.rad(angle)
        btn:SetPoint("CENTER", Minimap, "CENTER",
            RADIUS * math.cos(rad),
            RADIUS * math.sin(rad))
    end

    -- Drag to reposition around minimap
    btn:RegisterForDrag("LeftButton")
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(self)
            local cx, cy = Minimap:GetCenter()
            local mx, my = GetCursorPosition()
            local scale  = Minimap:GetEffectiveScale()
            local angle  = math.deg(math.atan2((my / scale - cy), (mx / scale - cx)))
            KeepRollinDB.minimapAngle = angle
            UpdatePosition(angle)
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    local dropdown = CreateFrame("Frame", "KeepRollinMinimapDropdown", UIParent, "UIDropDownMenuTemplate")
    local function BuildMenu()
        local info = UIDropDownMenu_CreateInfo()

        info.text      = L.MENU_RESET
        info.notCheckable = true
        info.func      = function()
            sessionScore  = 0
            sessionWins   = 0
            sessionLosses = 0
            ResetSequence()
            UpdateUI()
            print(L.SCORE_RESET_SESSION)
        end
        UIDropDownMenu_AddButton(info)

        info = UIDropDownMenu_CreateInfo()
        info.text      = L.MENU_AUTOROLL
        info.checked   = autoRoll
        info.isNotRadio = true
        info.func      = function(_, _, _, checked)
            autoRoll = not checked
            if KeepRollinDB then KeepRollinDB.autoRoll = autoRoll end
            ui.autoRollCheck:SetChecked(autoRoll)
        end
        UIDropDownMenu_AddButton(info)
    end

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then
            if ui:IsShown() then
                ui:Hide()
            else
                ui:Show()
            end
        elseif button == "RightButton" then
            UIDropDownMenu_Initialize(dropdown, BuildMenu, "MENU")
            ToggleDropDownMenu(1, nil, dropdown, self, 0, 0)
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Keep Rollin")
        GameTooltip:AddLine("|cffAAAAAALeft-click|r to toggle window", 1, 1, 1)
        GameTooltip:AddLine("|cffAAAAAARight-click|r for options", 1, 1, 1)
        GameTooltip:AddLine("|cffAAAAAADrag|r to reposition", 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local function Init()
        local angle = (KeepRollinDB and KeepRollinDB.minimapAngle) or 225
        UpdatePosition(angle)
    end

    btn.Init = Init
    return btn
end

minimapBtn = CreateMinimapButton()

-- ─────────────────────────────────────────────
-- Slash commands
-- ─────────────────────────────────────────────

SLASH_KEEPROLLIN1 = "/rm"
SLASH_KEEPROLLIN2 = "/rollmatcher"
SlashCmdList["KEEPROLLIN"] = function(msg)
    local cmd = strtrim(msg):lower()

    if cmd == "debug" then
        KeepRollinDB = KeepRollinDB or {}
        KeepRollinDB.debug = not KeepRollinDB.debug
        print("Keep Rollin debug: " .. (KeepRollinDB.debug and "|cff00FF00on|r" or "|cffFF3333off|r"))

    elseif cmd:sub(1, 5) == "test " then
        -- /rm test <result> <max> [me]
        -- Simulates a roll. Omit "me" to simulate an opponent roll; add "me" for your own.
        local resultStr, maxStr, who = cmd:match("^test (%d+) (%d+)%s*(.*)")
        local result, maxVal = tonumber(resultStr), tonumber(maxStr)
        if not result or not maxVal then
            print("|cffFF3333[RM]|r Usage: /rm test <result> <max> [me]")
        else
            local simulatedName = (who == "me") and playerName or "TestOpponent"
            print(string.format("|cffFFFF00[RM test]|r Injecting roll: %s rolled %d (%d-%d)",
                simulatedName, result, 1, maxVal))
            HandleRoll(simulatedName, result, maxVal)
        end

    elseif cmd == "reset session" then
        sessionScore  = 0
        sessionWins   = 0
        sessionLosses = 0
        ResetSequence()
        UpdateUI()
        print(L.SCORE_RESET_SESSION)

    elseif cmd == "reset all" then
        sessionScore  = 0
        sessionWins   = 0
        sessionLosses = 0
        overallScore  = 0
        overallWins   = 0
        overallLosses = 0
        history       = {}
        if KeepRollinDB then
            KeepRollinDB.overallScore  = 0
            KeepRollinDB.overallWins   = 0
            KeepRollinDB.overallLosses = 0
            KeepRollinDB.history       = {}
        end
        ResetSequence()
        UpdateUI()
        print(L.SCORE_RESET_ALL)

    elseif cmd == "reset" then
        print(L.RESET_USAGE)

    else
        if ui:IsShown() then
            ui:Hide()
        else
            ui:Show()
        end
    end
end
