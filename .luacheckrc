-- Luacheck configuration for the Keep Rollin WoW addon.
-- WoW runs a modified Lua 5.1. Lint from the addon folder with:  luacheck .
-- (luacheck itself runs on its own bundled Lua; this only tells it how to read
-- the source — it does not need Lua 5.1 installed.)

std = "lua51"
max_line_length = false

-- The implicit `self` in WoW widget script handlers (OnEnter/OnClick/...) is
-- frequently unused; that's idiomatic, not a smell.
ignore = { "212/self" }

-- Globals the addon itself creates and owns (writable).
globals = {
    "KeepRollinDB",         -- SavedVariables table
    "SlashCmdList",
    "SLASH_KEEPROLLIN1", "SLASH_KEEPROLLIN2",
    "SLASH_KEEPROLLIN3", "SLASH_KEEPROLLIN4",
}

-- WoW API surface used by the addon (read-only). Anything NOT listed here that
-- looks like a global will still be flagged — so a typo in a new API name is
-- caught, while these known calls stay quiet.
read_globals = {
    "CreateFrame", "GameTooltip", "GetCursorPosition", "GetLocale",
    "GetNumGroupMembers", "IsInGroup", "IsInRaid", "Minimap", "RandomRoll",
    "strtrim", "ToggleDropDownMenu", "UIDropDownMenu_AddButton",
    "UIDropDownMenu_CreateInfo", "UIDropDownMenu_Initialize", "UIParent",
    "UnitName",
}
