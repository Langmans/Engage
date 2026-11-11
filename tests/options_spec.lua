-- The options (Core\Options.lua) and the slash command (Core\Commands.lua).

---The options table as AceConfig gets it.
local function options()
    return LibStub("AceConfigRegistry-3.0"):GetOptionsTable("Engage", "dialog", "test-1")
end

---An option's node and the info table AceConfig would hand its get and set.
local function find(path)
    local root = options()
    local node, info = root, { options = root }
    for i, key in ipairs(path) do
        node = node.args[key]
        info[i] = key
    end
    info.option = node
    return node, info
end

---A logged-in client with key 5 on an instant attack.
---@return table
local function attacking()
    return NewClient():login():bind("ACTIONBUTTON5", "5"):place(5, "spell", SPELLS.judgement.id)
end

describe("the options", function()
    it("are pages in the game's settings: the addon's, then Profiles", function()
        local client = NewClient():login()
        assert.are.same({ "Engage", "Profiles" }, client.pageNames)
        assert.are.same({}, client.errors)
    end)

    it("switch the addon on and off, and the keys follow at once", function()
        local client = attacking()
        local node, info = find({ "general", "enabled" })
        assert.is_true(node.get(info))
        node.set(info, false)
        client:advance(0)
        assert.is_false(client.Addon.db.profile.enabled)
        assert.is_nil(client:pressed("5"))
        node.set(info, true)
        client:advance(0)
        assert.is_table(client:pressed("5"))
    end)

    it("say which keys it takes over and which it leaves alone", function()
        NewClient():login()
        local desc = find({ "general", "desc" })
        assert.is_string(desc.name)
        assert.is_string(find({ "general", "rules" }).name)
    end)

    it("follow a profile change", function()
        local client = attacking()
        client.Addon.db.profile.enabled = false
        client.Addon.db:SetProfile("Other")
        client:advance(0)
        assert.is_true(client.Addon.db.profile.enabled)
        assert.is_table(client:pressed("5"))
    end)

    it("open in a window of their own with the options command, and close with it again", function()
        local client = NewClient():login()
        client:slash("options")
        local dialog = LibStub("AceConfigDialog-3.0")
        local frame = dialog.OpenFrames.Engage.frame
        assert.are.same({ 420, 300 }, frame.resizeBounds)
        client:slash("config")
        client:nextFrame()
        assert.is_nil(dialog.OpenFrames.Engage)
        assert.are.same({ 400, 200 }, frame.resizeBounds, "AceGUI's shared frame gets its own bounds back")
        client:slash("options"):slash("options"):nextFrame()
        assert.are.equal(1, #frame.hooks.OnHide, "hooked once")
    end)
end)

describe("the slash command", function()
    it("lists its commands for anything it does not know", function()
        local client = NewClient():login()
        client:slash("")
        assert.is_true(client:printedContains("/engage on"))
        assert.is_true(client:printedContains("/engage off"))
        client.printed = {}
        client:slash("nonsense")
        assert.is_true(client:printedContains("/engage options"))
    end)

    it("says what it switched", function()
        local client = attacking()
        client:slash("OFF")
        assert.is_true(client:printedContains(client.Addon.L.SWITCHED_OFF))
        client:slash("on")
        assert.is_true(client:printedContains(client.Addon.L.SWITCHED_ON))
    end)

    it("waits for the end of combat to change the keys", function()
        local client = attacking():combat(true)
        client:slash("off")
        assert.is_table(client:pressed("5"), "unchanged in combat")
        client:combat(false)
        assert.is_nil(client:pressed("5"))
    end)
end)
