local _, ns = ...

-- The log for _DebugLog (/dl): what happens out of sight, in a tab under the addon's name. Without
-- that addon nothing is logged.

---@type Addon
local Addon = ns

---A line in the log. _DebugLog reads a word with a "~" after it as the line's category, and WARN~
---as a colour.
---@param category string
---@param text string
---@param problem string? why it came to nothing
function Addon.Log(category, text, problem)
    if not DLAPI then return end
    local start = problem and "WARN~" .. category .. "~" .. problem .. ": " or category .. "~"
    -- A single | would start a colour code, and a ~ end a flag.
    DLAPI.DebugLog(Addon.NAME, "%s", start .. text:gsub("|", "||"):gsub("~", "≈"))
end
