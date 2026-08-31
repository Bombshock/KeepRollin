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
--   seq.opener         = name of the player who rolled first
--   seq.opponent       = name of the other player (nil until known)
--   seq.mine           = true once YOU have rolled in this sequence; only
--                        sequences with mine=true may ever be scored
local seq = nil

-- A game between two other players. Tracked only so its rolls aren't
-- mistaken for new sequences; never scored.
local foreignSeq = nil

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

-- Auto-roll is armed for one game only: cleared whenever the sequence
-- ends (win, loss, abort, reset) and never written to KeepRollinDB.
local autoRoll = false

-- Rolls with a max at or below this never auto-show the window and never
-- start a new game; keeps loot rolls and other small /rolls out of scoring.
local MIN_GAME_MAX = 1000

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
    autoRoll = false
end

local function SaveAllToDB()
    if not KeepRollinDB then return end
    KeepRollinDB.overallScore   = overallScore
    KeepRollinDB.overallWins    = overallWins
    KeepRollinDB.overallLosses  = overallLosses
    KeepRollinDB.history        = history
    KeepRollinDB.lastRollAmount = ui.GetInputValue()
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
-- UI helpers
-- ─────────────────────────────────────────────

local BTN_NORMAL_BG  = { 0.13, 0.11, 0.20, 0.92 }
local BTN_NORMAL_BD  = { 0.28, 0.22, 0.42, 1 }
local BTN_HOVER_BG   = { 0.22, 0.18, 0.34, 0.95 }
local BTN_HOVER_BD   = { 0.55, 0.42, 0.85, 1 }

local BTN_GREEN_BG   = { 0.08, 0.22, 0.10, 0.92 }
local BTN_GREEN_BD   = { 0.15, 0.45, 0.20, 1 }
local BTN_GREEN_HBG  = { 0.12, 0.32, 0.15, 0.95 }
local BTN_GREEN_HBD  = { 0.28, 0.65, 0.32, 1 }

local BTN_RED_BG     = { 0.22, 0.07, 0.07, 0.92 }
local BTN_RED_BD     = { 0.48, 0.14, 0.14, 1 }
local BTN_RED_HBG    = { 0.34, 0.10, 0.10, 0.95 }
local BTN_RED_HBD    = { 0.72, 0.22, 0.22, 1 }

local BTN_BLUE_BG    = { 0.08, 0.18, 0.30, 0.92 }
local BTN_BLUE_BD    = { 0.18, 0.38, 0.62, 1 }
local BTN_BLUE_HBG   = { 0.13, 0.25, 0.40, 0.95 }
local BTN_BLUE_HBD   = { 0.30, 0.55, 0.88, 1 }

local BTN_DIM_BG     = { 0.10, 0.10, 0.13, 0.75 }
local BTN_DIM_BD     = { 0.20, 0.19, 0.26, 0.7 }

local FLAT_BACKDROP = {
    bgFile   = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = true, tileSize = 8, edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

local function ApplyFlatBackdrop(frame, bg, bd)
    frame:SetBackdrop(FLAT_BACKDROP)
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4])
end

local function HookButtonHover(btn, normalBg, normalBd, hoverBg, hoverBd)
    btn:SetScript("OnEnter", function(self)
        if self:IsEnabled() then
            self:SetBackdropColor(hoverBg[1], hoverBg[2], hoverBg[3], hoverBg[4])
            self:SetBackdropBorderColor(hoverBd[1], hoverBd[2], hoverBd[3], hoverBd[4])
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(normalBg[1], normalBg[2], normalBg[3], normalBg[4])
        self:SetBackdropBorderColor(normalBd[1], normalBd[2], normalBd[3], normalBd[4])
    end)
end

local function MakeFlatButton(parent, w, h, text, textColor, bgColors, bdColors, hBgColors, hBdColors)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(w, h)
    ApplyFlatBackdrop(btn, bgColors, bdColors)
    HookButtonHover(btn, bgColors, bdColors, hBgColors, hBdColors)
    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetAllPoints()
    label:SetText(text or "")
    if textColor then label:SetTextColor(textColor[1], textColor[2], textColor[3]) end
    btn.label = label
    return btn
end

-- ─────────────────────────────────────────────
-- UI
-- ─────────────────────────────────────────────

local function CreateUI()
    -- ── Window ────────────────────────────────────────────────────────────
    local win = CreateFrame("Frame", "KeepRollinWindow", UIParent, "BackdropTemplate")
    win:SetSize(282, 325)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetFrameStrata("HIGH")
    ApplyFlatBackdrop(win,
        { 0.07, 0.07, 0.11, 0.97 },
        { 0.22, 0.18, 0.32, 1 })

    -- ── Header bar ────────────────────────────────────────────────────────
    local headerBg = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    headerBg:SetPoint("TOPLEFT",  win, "TOPLEFT",  1, -1)
    headerBg:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -1)
    headerBg:SetHeight(32)
    headerBg:SetColorTexture(0.13, 0.10, 0.22, 1)

    -- Purple accent stripe below header
    local accentLine = win:CreateTexture(nil, "BORDER")
    accentLine:SetPoint("TOPLEFT",  headerBg, "BOTTOMLEFT",  0, 0)
    accentLine:SetPoint("TOPRIGHT", headerBg, "BOTTOMRIGHT", 0, 0)
    accentLine:SetHeight(2)
    accentLine:SetColorTexture(0.52, 0.32, 0.92, 1)

    -- Dice icon
    local headerIcon = win:CreateTexture(nil, "OVERLAY")
    headerIcon:SetSize(18, 18)
    headerIcon:SetPoint("LEFT", headerBg, "LEFT", 10, 0)
    headerIcon:SetTexture("Interface\\Icons\\inv_misc_dice_02")

    -- Title
    local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", headerBg, "CENTER", 0, 0)
    title:SetText(L.TITLE)
    title:SetTextColor(1, 0.86, 0.42)

    -- Close button
    local close = CreateFrame("Button", nil, win)
    close:SetSize(24, 24)
    close:SetPoint("RIGHT", headerBg, "RIGHT", -6, 0)
    local closeBg = close:CreateTexture(nil, "BACKGROUND")
    closeBg:SetAllPoints()
    closeBg:SetColorTexture(0.5, 0.1, 0.1, 0)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    closeLabel:SetAllPoints()
    closeLabel:SetText("x")
    closeLabel:SetTextColor(0.55, 0.45, 0.70)
    close:SetScript("OnEnter", function()
        closeBg:SetColorTexture(0.5, 0.1, 0.1, 0.7)
        closeLabel:SetTextColor(1, 0.35, 0.35)
    end)
    close:SetScript("OnLeave", function()
        closeBg:SetColorTexture(0.5, 0.1, 0.1, 0)
        closeLabel:SetTextColor(0.55, 0.45, 0.70)
    end)
    close:SetScript("OnClick", function() win:Hide() end)

    -- ── Stat boxes (session left, overall right) ──────────────────────────
    local function MakeStatBox(anchor, side)
        local box = CreateFrame("Frame", nil, win, "BackdropTemplate")
        box:SetSize(126, 54)
        box:SetPoint("TOP" .. side, win, "TOP" .. side,
            side == "LEFT" and 8 or -8,
            -42)
        ApplyFlatBackdrop(box,
            { 0.10, 0.10, 0.16, 0.85 },
            { 0.26, 0.22, 0.38, 0.9 })
        return box
    end

    local sessBox = MakeStatBox(win, "LEFT")
    local sessBoxTitle = sessBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sessBoxTitle:SetPoint("TOPLEFT", sessBox, "TOPLEFT", 7, -6)
    sessBoxTitle:SetText("|cff9988CC" .. L.BOX_SESSION .. "|r")

    local scoreLabel = sessBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    scoreLabel:SetPoint("TOPLEFT", sessBoxTitle, "BOTTOMLEFT", 0, -2)
    scoreLabel:SetWidth(116)
    win.scoreLabel = scoreLabel

    local sessWL = sessBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sessWL:SetPoint("TOPLEFT", scoreLabel, "BOTTOMLEFT", 0, -2)
    sessWL:SetWidth(116)
    win.sessWL = sessWL

    local overallBox = MakeStatBox(win, "RIGHT")
    local overallBoxTitle = overallBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    overallBoxTitle:SetPoint("TOPLEFT", overallBox, "TOPLEFT", 7, -6)
    overallBoxTitle:SetText("|cff9988CC" .. L.BOX_OVERALL .. "|r")

    local overallLabel = overallBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    overallLabel:SetPoint("TOPLEFT", overallBoxTitle, "BOTTOMLEFT", 0, -2)
    overallLabel:SetWidth(116)
    win.overallLabel = overallLabel

    local overallWL = overallBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    overallWL:SetPoint("TOPLEFT", overallLabel, "BOTTOMLEFT", 0, -2)
    overallWL:SetWidth(116)
    win.overallWL = overallWL

    -- ── Separator ─────────────────────────────────────────────────────────
    local sep1 = win:CreateTexture(nil, "ARTWORK")
    sep1:SetHeight(1)
    sep1:SetPoint("TOPLEFT",  win, "TOPLEFT",  1, -104)
    sep1:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -104)
    sep1:SetColorTexture(0.30, 0.25, 0.44, 0.7)

    -- ── Sequence status ───────────────────────────────────────────────────
    local status = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    status:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -114)
    status:SetWidth(258)
    win.status = status

    local opponentLabel = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    opponentLabel:SetPoint("TOPLEFT", status, "BOTTOMLEFT", 0, -4)
    opponentLabel:SetWidth(258)
    win.opponentLabel = opponentLabel

    -- ── Separator ─────────────────────────────────────────────────────────
    local sep2 = win:CreateTexture(nil, "ARTWORK")
    sep2:SetHeight(1)
    sep2:SetPoint("TOPLEFT",  win, "TOPLEFT",  1, -152)
    sep2:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -152)
    sep2:SetColorTexture(0.30, 0.25, 0.44, 0.7)

    -- ── History table ─────────────────────────────────────────────────────
    -- Column layout (x offsets from window left edge, content width = 262px)
    local HC_LEFT   = 10   -- result col x
    local HC_AMOUNT = 34   -- amount col x
    local HC_OPP    = 140  -- opponent col x
    local HIST_Y    = -160 -- top of the table
    local ROW_H     = 14

    -- Column header bar
    local histHeaderBg = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    histHeaderBg:SetHeight(16)
    histHeaderBg:SetPoint("TOPLEFT",  win, "TOPLEFT",  1,  HIST_Y)
    histHeaderBg:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, HIST_Y)
    histHeaderBg:SetColorTexture(0.15, 0.12, 0.24, 1)

    local function ColHeader(x, text)
        local fs = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", win, "TOPLEFT", x, HIST_Y - 1)
        fs:SetTextColor(0.60, 0.52, 0.80)
        fs:SetText(text)
        return fs
    end
    ColHeader(HC_AMOUNT, L.COL_AMOUNT)
    ColHeader(HC_OPP,    L.COL_OPPONENT)

    -- Zebra row colors
    local ZEBRA = {
        { 0.09, 0.08, 0.14, 0.65 },
        { 0.13, 0.11, 0.20, 0.50 },
    }

    win.histRows = {}
    for i = 1, HISTORY_DISPLAY do
        local y = HIST_Y - 16 - (i - 1) * ROW_H

        local rowBg = win:CreateTexture(nil, "BACKGROUND", nil, 1)
        rowBg:SetHeight(ROW_H)
        rowBg:SetPoint("TOPLEFT",  win, "TOPLEFT",  1,  y)
        rowBg:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, y)
        local zc = ZEBRA[(i % 2) + 1]
        rowBg:SetColorTexture(zc[1], zc[2], zc[3], zc[4])

        local function RowCell(x, w)
            local fs = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            fs:SetPoint("TOPLEFT", win, "TOPLEFT", x, y - 1)
            fs:SetWidth(w)
            fs:SetJustifyH("LEFT")
            return fs
        end

        win.histRows[i] = {
            bg       = rowBg,
            result   = RowCell(HC_LEFT + 2, HC_AMOUNT - HC_LEFT - 4),
            amount   = RowCell(HC_AMOUNT,   HC_OPP - HC_AMOUNT - 4),
            opponent = RowCell(HC_OPP,      262 - HC_OPP),
        }
    end

    -- Empty-state label (spans full row width, shown when no history)
    local histEmpty = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    histEmpty:SetPoint("TOPLEFT", win, "TOPLEFT", HC_AMOUNT, HIST_Y - 17)
    histEmpty:SetWidth(200)
    histEmpty:SetText(L.HISTORY_EMPTY)
    histEmpty:Hide()
    win.histEmpty = histEmpty

    -- ── Separator ─────────────────────────────────────────────────────────
    local sep3 = win:CreateTexture(nil, "ARTWORK")
    sep3:SetHeight(1)
    sep3:SetPoint("TOPLEFT",  win, "TOPLEFT",  1, -252)
    sep3:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -252)
    sep3:SetColorTexture(0.30, 0.25, 0.44, 0.7)

    -- ── Bottom row 1: roll controls ───────────────────────────────────────

    -- Abort button (sequence active)
    local abortBtn = MakeFlatButton(win, 80, 24, L.ABORT_BTN,
        { 1, 0.55, 0.55 },
        BTN_RED_BG, BTN_RED_BD, BTN_RED_HBG, BTN_RED_HBD)
    abortBtn:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 10, 42)
    abortBtn:SetScript("OnClick", function()
        ResetSequence()
        UpdateUI()
    end)
    win.abortBtn = abortBtn

    -- Roll button (sequence active)
    local btn = MakeFlatButton(win, 158, 24, "",
        { 0.55, 1, 0.60 },
        BTN_GREEN_BG, BTN_GREEN_BD, BTN_GREEN_HBG, BTN_GREEN_HBD)
    btn:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -10, 42)
    btn:SetEnabled(false)
    btn:Hide()
    btn:SetScript("OnClick", function()
        if seq then RandomRoll(1, seq.currentMax) end
    end)
    win.btn = btn

    -- Max value input (no sequence)
    local input = CreateFrame("EditBox", nil, win, "BackdropTemplate")
    input:SetSize(148, 24)
    input:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 10, 42)
    input:SetAutoFocus(false)
    input:SetMaxLetters(11)
    input:SetFontObject("GameFontNormal")
    input:SetTextInsets(8, 24, 0, 0)
    input:SetText("50" .. THOUSANDS_SEP .. "000")
    ApplyFlatBackdrop(input,
        { 0.05, 0.05, 0.09, 0.97 },
        { 0.28, 0.23, 0.40, 1 })
    input:SetScript("OnEscapePressed",     function(self) self:ClearFocus() end)
    input:SetScript("OnEditFocusGained",   function(self)
        self:SetBackdropBorderColor(0.55, 0.42, 0.88, 1)
    end)
    input:SetScript("OnEditFocusLost",     function(self)
        self:SetBackdropBorderColor(0.28, 0.23, 0.40, 1)
    end)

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
        if KeepRollinDB and #raw > 0 then
            KeepRollinDB.lastRollAmount = tonumber(raw)
        end
    end)

    local function GetInputValue()
        return tonumber((input:GetText():gsub("[^%d]", ""))) or 50000
    end
    win.input = input
    win.GetInputValue = GetInputValue

    -- Start roll button (no sequence)
    local startBtn = MakeFlatButton(win, 100, 24, L.START_ROLL_BTN,
        { 0.55, 0.85, 1 },
        BTN_BLUE_BG, BTN_BLUE_BD, BTN_BLUE_HBG, BTN_BLUE_HBD)
    startBtn:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -10, 42)
    startBtn:SetScript("OnClick", function()
        -- Below the tracking threshold HandleRoll would ignore the roll,
        -- so refuse to start a game the addon can't follow.
        local max = GetInputValue()
        if max > MIN_GAME_MAX then RandomRoll(1, max) end
    end)
    win.startBtn = startBtn

    -- ── Separator ─────────────────────────────────────────────────────────
    local sep4 = win:CreateTexture(nil, "ARTWORK")
    sep4:SetHeight(1)
    sep4:SetPoint("BOTTOMLEFT",  win, "BOTTOMLEFT",  1, 32)
    sep4:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -1, 32)
    sep4:SetColorTexture(0.30, 0.25, 0.44, 0.7)

    -- ── Bottom row 2: one-game auto-roll button ──────────────────────────
    local autoBtn = MakeFlatButton(win, 262, 20, L.AUTO_ROLL_BTN,
        { 0.72, 0.68, 0.88 },
        BTN_NORMAL_BG, BTN_NORMAL_BD, BTN_HOVER_BG, BTN_HOVER_BD)
    autoBtn:SetPoint("BOTTOM", win, "BOTTOM", 0, 6)
    autoBtn:SetScript("OnClick", function()
        autoRoll = not autoRoll
        -- Armed mid-game while it's already our turn: take over right away
        if autoRoll and seq and not seq.lastRolledByMe then
            RandomRoll(1, seq.currentMax)
        end
        UpdateUI()
    end)
    -- State-aware hover: green while armed, purple while idle
    autoBtn:SetScript("OnEnter", function(self)
        if not self:IsEnabled() then return end
        local bg = autoRoll and BTN_GREEN_HBG or BTN_HOVER_BG
        local bd = autoRoll and BTN_GREEN_HBD or BTN_HOVER_BD
        self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
        self:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4])
    end)
    autoBtn:SetScript("OnLeave", function(self)
        if not self:IsEnabled() then return end
        local bg = autoRoll and BTN_GREEN_BG or BTN_NORMAL_BG
        local bd = autoRoll and BTN_GREEN_BD or BTN_NORMAL_BD
        self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
        self:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4])
    end)
    win.autoBtn = autoBtn

    win:SetScript("OnShow", function() if UpdateUI then UpdateUI() end end)
    win:Hide()
    return win
end

ui = CreateUI()

-- ─────────────────────────────────────────────
-- UpdateUI
-- ─────────────────────────────────────────────

UpdateUI = function()
    -- Session stat box
    local sc = sessionScore >= 0 and "|cff33FF66" or "|cffFF4444"
    ui.scoreLabel:SetText(sc .. FormatScore(sessionScore) .. "|r")
    ui.sessWL:SetText(string.format("|cff33CC66%dW|r  |cffCC3333%dL|r", sessionWins, sessionLosses))

    -- Overall stat box
    local oc = overallScore >= 0 and "|cff33FF66" or "|cffFF4444"
    ui.overallLabel:SetText(oc .. FormatScore(overallScore) .. "|r")
    ui.overallWL:SetText(string.format("|cff33CC66%dW|r  |cffCC3333%dL|r", overallWins, overallLosses))

    -- Sequence status
    if seq then
        ui.status:SetText(string.format(L.SEQ_STATUS, FormatNumber(seq.max), FormatNumber(seq.currentMax)))
        if seq.opponent then
            ui.opponentLabel:SetText(string.format(L.SEQ_OPPONENT, seq.opponent))
        else
            ui.opponentLabel:SetText("")
        end

        local rollEnabled = not seq.lastRolledByMe and not autoRoll
        ui.btn.label:SetText(string.format(L.ROLL_BTN, seq.currentMax))
        ui.btn:SetEnabled(rollEnabled)
        if rollEnabled then
            ApplyFlatBackdrop(ui.btn, BTN_GREEN_BG, BTN_GREEN_BD)
            ui.btn.label:SetTextColor(0.55, 1, 0.60)
        else
            ApplyFlatBackdrop(ui.btn, BTN_DIM_BG, BTN_DIM_BD)
            ui.btn.label:SetTextColor(0.38, 0.38, 0.42)
        end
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
    -- One-game auto-roll button: only clickable during an active game of ours
    ui.autoBtn:SetEnabled(seq ~= nil)
    if not seq then
        ApplyFlatBackdrop(ui.autoBtn, BTN_DIM_BG, BTN_DIM_BD)
        ui.autoBtn.label:SetTextColor(0.38, 0.38, 0.42)
        ui.autoBtn.label:SetText(L.AUTO_ROLL_BTN)
    elseif autoRoll then
        ApplyFlatBackdrop(ui.autoBtn, BTN_GREEN_BG, BTN_GREEN_BD)
        ui.autoBtn.label:SetTextColor(0.55, 1, 0.60)
        ui.autoBtn.label:SetText(L.AUTO_ROLL_ON)
    else
        ApplyFlatBackdrop(ui.autoBtn, BTN_NORMAL_BG, BTN_NORMAL_BD)
        ui.autoBtn.label:SetTextColor(0.72, 0.68, 0.88)
        ui.autoBtn.label:SetText(L.AUTO_ROLL_BTN)
    end

    -- History table rows
    if #history == 0 then
        ui.histEmpty:Show()
        for i = 1, HISTORY_DISPLAY do
            ui.histRows[i].result:SetText("")
            ui.histRows[i].amount:SetText("")
            ui.histRows[i].opponent:SetText("")
        end
    else
        ui.histEmpty:Hide()
        for i = 1, HISTORY_DISPLAY do
            local row   = ui.histRows[i]
            local entry = history[i]
            if entry then
                row.result:SetText(entry.won
                    and "|cff33FF66W|r"
                    or  "|cffFF4444L|r")
                row.amount:SetText(entry.won
                    and ("|cff33FF66+" .. FormatScore(entry.amount) .. "|r")
                    or  ("|cffFF4444-" .. FormatScore(entry.amount) .. "|r"))
                row.opponent:SetText("|cff9988BB" .. entry.opponent .. "|r")
            else
                row.result:SetText("")
                row.amount:SetText("")
                row.opponent:SetText("")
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
    if maxVal > MIN_GAME_MAX and not ui:IsShown() and IsGroupMember(player) then
        ui:Show()
    end

    local isMe = (player == playerName)

    -- ── Rolls belonging to a game between two other players ───────────────
    if foreignSeq and not isMe and maxVal == foreignSeq.currentMax then
        if result == 1 then
            foreignSeq = nil
        else
            foreignSeq.currentMax = result
        end
        return
    end

    -- ── No active sequence: this roll starts one ──────────────────────────
    if not seq and maxVal <= MIN_GAME_MAX then return end

    if not seq then
        -- Opener busted on their own opening roll before anyone joined;
        -- we can't know who they meant to play against, so never score it.
        if result == 1 then return end
        seq = {
            max            = maxVal,
            currentMax     = result,
            initiated      = isMe,
            mine           = isMe,
            lastRolledByMe = isMe,
            opener         = player,
            opponent       = (not isMe) and player or nil,
        }
        UpdateUI()
        return
    end

    -- ── Active sequence: only care about rolls matching currentMax ─────────
    if maxVal ~= seq.currentMax then
        return
    end

    if isMe then
        seq.mine = true
    elseif not seq.mine and player ~= seq.opener then
        -- Someone else answered the opening roll before we did:
        -- this game is between two other players, not ours.
        print(string.format(L.FOREIGN_GAME, seq.opener, player))
        foreignSeq = (result > 1) and { currentMax = result } or nil
        ResetSequence()
        UpdateUI()
        return
    elseif seq.mine then
        if not seq.opponent then
            seq.opponent = player
        elseif player ~= seq.opponent then
            -- A third player rolled into our game — ignore it
            return
        end
    end

    if result == 1 then
        if seq.mine then
            ApplyScore(not isMe, false)
        else
            -- Opener rolled their own chain down to 1 with nobody in the game
            ResetSequence()
            UpdateUI()
        end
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
            print(L.LOADED)
        end

    elseif event == "PLAYER_LOGIN" then
        playerName = UnitName("player")
        KeepRollinDB = KeepRollinDB or {}
        overallScore  = KeepRollinDB.overallScore  or 0
        overallWins   = KeepRollinDB.overallWins   or 0
        overallLosses = KeepRollinDB.overallLosses or 0
        history       = KeepRollinDB.history       or {}
        KeepRollinDB.autoRoll = nil  -- legacy persisted flag; auto-roll is per-game now
        if KeepRollinDB.lastRollAmount then
            local raw = tostring(KeepRollinDB.lastRollAmount)
            local formatted = raw:reverse():gsub("(%d%d%d)", "%1" .. THOUSANDS_SEP):reverse()
            if formatted:sub(1, 1) == THOUSANDS_SEP then formatted = formatted:sub(2) end
            ui.input:SetText(formatted)
        end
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
    -- Gap between the minimap edge and the button ring, matching LibDBIcon.
    -- The radius itself is derived from the live minimap size so the button
    -- stays flush when Blizzard (or another addon) resizes the minimap.
    local INSET = 5

    local btn = CreateFrame("Button", "KeepRollinMinimapBtn", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\inv_misc_dice_02")

    -- Circular mask so it looks like a standard minimap icon
    local mask = btn:CreateMaskTexture()
    mask:SetAllPoints(icon)
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    icon:AddMaskTexture(mask)

    -- Border. The tracking-border art is offset inside its texture, so it must
    -- be anchored TOPLEFT to the button - centring it shifts the ring off the icon.
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function UpdatePosition(angle)
        local rad = math.rad(angle)
        local w = (Minimap:GetWidth()  / 2) + INSET
        local h = (Minimap:GetHeight() / 2) + INSET
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", Minimap, "CENTER",
            math.cos(rad) * w,
            math.sin(rad) * h)
    end

    -- Keep the button flush if the minimap changes size after login.
    Minimap:HookScript("OnSizeChanged", function()
        UpdatePosition((KeepRollinDB and KeepRollinDB.minimapAngle) or 225)
    end)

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
        info.disabled  = (seq == nil)
        info.func      = function(_, _, _, checked)
            if not seq then return end
            autoRoll = not checked
            if autoRoll and not seq.lastRolledByMe then
                RandomRoll(1, seq.currentMax)
            end
            UpdateUI()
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
        -- /rm test <result> <max> [me|name]
        -- Simulates a roll. "me" = your own roll, any other word = that
        -- player's roll (lets you simulate two strangers), default "TestOpponent".
        local resultStr, maxStr, who = cmd:match("^test (%d+) (%d+)%s*(.*)")
        local result, maxVal = tonumber(resultStr), tonumber(maxStr)
        if not result or not maxVal then
            print("|cffFF3333[RM]|r Usage: /rm test <result> <max> [me|name]")
        else
            local simulatedName = (who == "me") and playerName
                or (who ~= "" and who)
                or "TestOpponent"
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
