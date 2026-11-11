local addonName, ns = ...

-- The options, in the game's own AddOns settings and in a window of their own (`options` of the
-- slash command): the general page, then Profiles.

---@type Addon
local Addon = ns
local L = Addon.L

-- The entries of AceDBOptions' own Profiles page. AceDBOptions hands every addon the same args
-- table, and other addons write into it, so only these are copied (as BattleCry does).
local PROFILE_OPTIONS = {
    "desc",
    "descreset",
    "reset",
    "current",
    "choosedesc",
    "new",
    "choose",
    "copydesc",
    "copyfrom",
    "deldesc",
    "delete",
}

-- The options' own window: the size it opens at and the least it can be dragged to. AceGUI's
-- frames are shared between addons, so its own least size comes back when the window closes.
local WINDOW_WIDTH, WINDOW_HEIGHT = 480, 380
local MIN_WIDTH, MIN_HEIGHT = 420, 300
local ACEGUI_MIN_WIDTH, ACEGUI_MIN_HEIGHT = 400, 200

-- The AceGUI frames the window has been on, each hooked once.
---@type table<Frame, true>
local hookedFrames = {}

---Gives a frame the window closed on back AceGUI's own least size.
---@param frame Frame
local function ResetBounds(frame)
    frame:SetResizeBounds(ACEGUI_MIN_WIDTH, ACEGUI_MIN_HEIGHT)
end

---The current profile's settings, typed (the editor's own AceDB type knows only a plain table).
---@return AddonProfile
local function Profile()
    return Addon.db.profile --[[@as AddonProfile]]
end

---A tick box bound to the profile field of its own key; a change works the keys out again.
---@param name string
---@param order number
---@return table
local function Toggle(name, order)
    return {
        type = "toggle",
        name = name,
        order = order,
        width = "full",
        ---@param info table AceConfig's info; its last entry is the option's key
        ---@return boolean
        get = function(info)
            return Profile()[info[#info]] --[[@as boolean]]
        end,
        ---@param info table
        ---@param value boolean
        set = function(info, value)
            Profile()[info[#info]] = value
            Addon:KeysChanged()
        end,
    }
end

---The box of the target options, with the macro they make for a key taken over.
---@return table
local function TargetOptions()
    return {
        type = "group",
        inline = true,
        name = L.TARGET,
        order = 4,
        args = {
            clearDead = Toggle(L.CLEAR_DEAD, 1),
            clearHelp = Toggle(L.CLEAR_HELP, 2),
            targetEnemy = Toggle(L.TARGET_ENEMY, 3),
            previewDesc = { type = "description", name = L.PREVIEW, order = 4 },
            preview = {
                type = "description",
                order = 5,
                fontSize = "medium",
                ---@return string
                name = function()
                    local macro = Addon.Macro(Profile(), GetCVarBool("ActionButtonUseKeyDown") == true)
                    return macro:format(L.PREVIEW_BUTTON)
                end,
            },
        },
    }
end

---The Profiles page: AceDBOptions' group with a copy of only its own entries.
---@return table
local function ProfileOptions()
    local shared = LibStub("AceDBOptions-3.0"):GetOptionsTable(Addon.db)
    -- GetOptionsTable always sets args.
    local sharedArgs = shared.args --[[@as table<string, AceConfig.OptionsTable>]]
    ---@type table<string, AceConfig.OptionsTable>
    local args = {}
    for _, key in ipairs(PROFILE_OPTIONS) do
        args[key] = sharedArgs[key]
    end
    return { type = "group", name = shared.name, desc = shared.desc, handler = shared.handler, order = 100, args = args }
end

---@return table
function Addon:GetOptionsTable()
    return {
        type = "group",
        name = addonName,
        childGroups = "tab",
        args = {
            general = {
                type = "group",
                name = L.GENERAL,
                order = 1,
                args = {
                    desc = { type = "description", name = L.GENERAL_DESC, order = 1, fontSize = "medium" },
                    enabled = Toggle(L.ENABLED, 2),
                    rules = { type = "description", name = L.RULES, order = 3 },
                    target = TargetOptions(),
                    -- Only in a copy straight from the repository (Core\Dev.lua).
                    dev = Addon.DevOptions and Addon:DevOptions() or nil,
                },
            },
            profiles = ProfileOptions(),
        },
    }
end

function Addon:SetupOptions()
    LibStub("AceConfig-3.0"):RegisterOptionsTable(addonName, function()
        return self:GetOptionsTable()
    end)
    local dialog = LibStub("AceConfigDialog-3.0")
    dialog:SetDefaultSize(addonName, WINDOW_WIDTH, WINDOW_HEIGHT)
    dialog:AddToBlizOptions(addonName, addonName, nil, "general")
    dialog:AddToBlizOptions(addonName, self:GetOptionsTable().args.profiles.name, addonName, "profiles")
end

---Opens the options in their own window, which can be moved and resized, or closes it when open.
function Addon:OpenOptions()
    local dialog = LibStub("AceConfigDialog-3.0")
    if dialog.OpenFrames[addonName] then
        dialog:Close(addonName)
        return
    end
    dialog:Open(addonName)
    local frame = dialog.OpenFrames[addonName].frame --[[@as Frame]]
    frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT)
    if not hookedFrames[frame] then
        hookedFrames[frame] = true
        frame:HookScript("OnHide", ResetBounds)
    end
end
