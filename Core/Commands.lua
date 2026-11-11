local _, ns = ...

-- The slash command, NAME in lower case (/engage): the first word picks a command, which gets the
-- rest of the line; anything else lists the commands.

---@type Addon
local Addon = ns
local L = Addon.L

---Command word -> what it does and its function; and the words in list order.
---@type table<string, AddonCommand>
local commands = {}
---@type string[]
local order = {}

---@param word string lower case
---@param help string
---@param run fun()
local function AddCommand(word, help, run)
    commands[word] = { help = help, run = run }
    order[#order + 1] = word
end

---Prints every command with what it does.
local function Usage()
    local slash = Addon.NAME:lower()
    for _, word in ipairs(order) do
        Addon:Print(("/%s %s - %s"):format(slash, word, commands[word].help))
    end
end

---Switches the addon on or off and says so.
---@param enabled boolean
local function Switch(enabled)
    Addon.db.profile.enabled = enabled
    Addon:Print(enabled and L.SWITCHED_ON or L.SWITCHED_OFF)
    Addon:KeysChanged()
end

AddCommand("options", L.HELP_OPTIONS, function()
    Addon:OpenOptions()
end)
AddCommand("on", L.HELP_ON, function()
    Switch(true)
end)
AddCommand("off", L.HELP_OFF, function()
    Switch(false)
end)
-- Left out of the list: the options' other name.
commands.config = commands.options

---@param line string
local function OnSlash(line)
    local word = strsplit(" ", strtrim(line), 2)
    local command = commands[word:lower()]
    if command then
        command.run()
    else
        Usage()
    end
end

function Addon:SetupCommands()
    self:RegisterChatCommand(self.NAME:lower(), OnSlash)
end
