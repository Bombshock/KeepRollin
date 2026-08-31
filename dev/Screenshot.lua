-- dev/Screenshot.lua — screenshot mode, DEV ONLY.
-- Listed in KeepRollin.toc but never shipped: the release build bundles root
-- files only, and WoW silently skips a .toc entry whose file is missing.
--
-- /kr screenshot toggles the mode. While on, the main window and the
-- full-history window render in English (enUS strings + "," thousands
-- separator) with randomized fake history rows (enough to make the history
-- window scroll) and fake session/overall stats; the history window is
-- opened automatically. It is a pure display override through addon.dev:
-- the live score variables, history, and KeepRollinDB are never written,
-- so nothing fake can be persisted — not even on logout.

local _, addon = ...

local enUS    = addon.locales.enUS
local ui      = addon.ui
local histWin = addon.historyWin

local FAKE_OPPONENTS = {
    "Thralla", "Zugzug", "Moonwhisper", "Gankalicious",
    "Rollfiend", "Dicemaster", "Luckbringer", "Goldtooth",
}
local FAKE_AMOUNTS = { 25000, 50000, 50000, 100000, 100000, 150000, 200000, 250000 }

local active     = false
local savedTexts = nil

local function PickOpponents(n)
    local pool = {}
    for i, name in ipairs(FAKE_OPPONENTS) do pool[i] = name end
    local out = {}
    for i = 1, n do
        out[i] = table.remove(pool, math.random(#pool))
    end
    return out
end

-- Enough rows that the full-history window has something to scroll.
local FAKE_ROWS = 14

local function BuildFakeState()
    -- The main window shows the newest 5 rows: keep those opponents unique,
    -- then draw with replacement for the scrollback.
    local opponents = PickOpponents(5)
    local history = {}
    local sessionScore, sessionWins, sessionLosses = 0, 0, 0
    for i = 1, FAKE_ROWS do
        local won    = math.random() < 0.6
        local amount = FAKE_AMOUNTS[math.random(#FAKE_AMOUNTS)]
        local opponent = opponents[i] or FAKE_OPPONENTS[math.random(#FAKE_OPPONENTS)]
        history[i] = { won = won, amount = amount, opponent = opponent }
        sessionScore = sessionScore + (won and amount or -amount)
        if won then
            sessionWins = sessionWins + 1
        else
            sessionLosses = sessionLosses + 1
        end
    end
    local extraWins   = math.random(8, 20)
    local extraLosses = math.random(6, 16)
    local extraScore  = (extraWins - extraLosses) * 25000 + math.random(2, 8) * 25000
    return {
        sessionScore  = sessionScore,
        sessionWins   = sessionWins,
        sessionLosses = sessionLosses,
        overallScore  = sessionScore + extraScore,
        overallWins   = sessionWins + extraWins,
        overallLosses = sessionLosses + extraLosses,
        seq           = nil,
        autoRoll      = false,
        history       = history,
    }
end

-- Labels set once at CreateUI time carry the client locale; swap them to enUS
-- while the mode is on and restore the originals verbatim afterwards.
local function ApplyStaticTexts()
    savedTexts = {
        sessTitle    = ui.sessBoxTitle:GetText(),
        overallTitle = ui.overallBoxTitle:GetText(),
        colAmount    = ui.colAmount:GetText(),
        colOpponent  = ui.colOpponent:GetText(),
        histEmpty    = ui.histEmpty:GetText(),
        abort        = ui.abortBtn.label:GetText(),
        start        = ui.startBtn.label:GetText(),
        input        = ui.input:GetText(),
        histTitle    = histWin.titleText:GetText(),
        histColAmt   = histWin.colAmount:GetText(),
        histColOpp   = histWin.colOpponent:GetText(),
        histEmptyWin = histWin.empty:GetText(),
    }
    ui.sessBoxTitle:SetText("|cff9988CC" .. enUS.BOX_SESSION .. "|r")
    ui.overallBoxTitle:SetText("|cff9988CC" .. enUS.BOX_OVERALL .. "|r")
    ui.colAmount:SetText(enUS.COL_AMOUNT)
    ui.colOpponent:SetText(enUS.COL_OPPONENT)
    ui.histEmpty:SetText(enUS.HISTORY_EMPTY)
    ui.abortBtn.label:SetText(enUS.ABORT_BTN)
    ui.startBtn.label:SetText(enUS.START_ROLL_BTN)
    histWin.titleText:SetText(enUS.HISTORY_WIN_TITLE)
    histWin.colAmount:SetText(enUS.COL_AMOUNT)
    histWin.colOpponent:SetText(enUS.COL_OPPONENT)
    histWin.empty:SetText(enUS.HISTORY_EMPTY)
    -- Reformat the input with the enUS separator; the digits stay identical,
    -- so its numeric value (the only thing ever persisted) is unchanged.
    local raw = (ui.input:GetText():gsub("[^%d]", ""))
    local formatted = raw:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if formatted:sub(1, 1) == "," then formatted = formatted:sub(2) end
    ui.input:SetText(formatted)
end

local function RestoreStaticTexts()
    if not savedTexts then return end
    ui.sessBoxTitle:SetText(savedTexts.sessTitle)
    ui.overallBoxTitle:SetText(savedTexts.overallTitle)
    ui.colAmount:SetText(savedTexts.colAmount)
    ui.colOpponent:SetText(savedTexts.colOpponent)
    ui.histEmpty:SetText(savedTexts.histEmpty)
    ui.abortBtn.label:SetText(savedTexts.abort)
    ui.startBtn.label:SetText(savedTexts.start)
    ui.input:SetText(savedTexts.input)
    histWin.titleText:SetText(savedTexts.histTitle)
    histWin.colAmount:SetText(savedTexts.histColAmt)
    histWin.colOpponent:SetText(savedTexts.histColOpp)
    histWin.empty:SetText(savedTexts.histEmptyWin)
    savedTexts = nil
end

local histWasShown = false

local function SetScreenshotMode(on)
    if on == active then return end
    active = on
    if on then
        addon.dev = { L = enUS, sep = ",", state = BuildFakeState() }
        ApplyStaticTexts()
        ui:Show()
        histWasShown = histWin:IsShown()
        histWin:Show()
    else
        addon.dev = nil
        RestoreStaticTexts()
        if not histWasShown then histWin:Hide() end
    end
    addon.UpdateUI()
    print("|cffFFFF00[KR]|r Screenshot mode "
        .. (on and "|cff00FF00on|r — display data is fake, live data untouched." or "|cffFF3333off|r"))
end

addon.devCommands = addon.devCommands or {}
addon.devCommands.screenshot = function()
    SetScreenshotMode(not active)
end
