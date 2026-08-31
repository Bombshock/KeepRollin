-- Dev-only test tooling: this file loads from the .toc on local checkouts but
-- is never shipped (see AGENTS.md).
--
--   /kr test <result> <max> [me|name] — injects a simulated roll through
--     addon.HandleRoll, the same entry point real system-chat rolls take, so
--     it affects live game state exactly like a real roll.
--   /kr debug — toggles echoing of raw system-chat lines (in-memory,
--     session-only) via the addon.devChatDebug hook.

local _, addon = ...

addon.devCommands = addon.devCommands or {}

-- "me" = your own roll, any other word = that player's roll (lets you
-- simulate two strangers), default "TestOpponent".
addon.devCommands.test = function(args)
    local resultStr, maxStr, who = (args or ""):match("^(%d+) (%d+)%s*(.*)")
    local result, maxVal = tonumber(resultStr), tonumber(maxStr)
    if not result or not maxVal then
        print("|cffFF3333[KR]|r Usage: /kr test <result> <max> [me|name]")
    else
        local simulatedName = (who == "me") and UnitName("player")
            or (who ~= "" and who)
            or "TestOpponent"
        print(string.format("|cffFFFF00[KR test]|r Injecting roll: %s rolled %d (%d-%d)",
            simulatedName, result, 1, maxVal))
        addon.HandleRoll(simulatedName, result, maxVal)
    end
end

local debugEcho = false

addon.devCommands.debug = function()
    debugEcho = not debugEcho
    print("Keep Rollin debug: " .. (debugEcho and "|cff00FF00on|r" or "|cffFF3333off|r"))
end

-- Called by the CHAT_MSG_SYSTEM handler in KeepRollin.lua for every line.
addon.devChatDebug = function(msg)
    if not debugEcho then return end
    local ok, str = pcall(tostring, msg)
    print("|cffFFFF00[KR debug]|r " .. (ok and str or "<secret>"))
end
