-- Screenshots for development (Core\Dev.lua): only in a copy straight from the repository, never
-- in a release (the packager comments it out), off until switched on. The first time each kind of
-- moment from tasks\01-todo\01-ingame.md happens, a grey chat line says which, then one screenshot.

---A development copy, logged in, with the screenshots switched on and key 5 on an instant attack.
---@return table
local function shooting()
    local client = NewClient({ dev = true }):login()
    local dev = client.Addon:DevOptions().args
    assert.is_false(dev.on.get(), "off until switched on")
    dev.on.set(nil, true)
    return client:bind("ACTIONBUTTON5", "5"):place(5, "spell", SPELLS.judgement.id)
end

describe("development screenshots", function()
    it("take one the first time a key starts the auto-attack, after saying which", function()
        local client = shooting()
        local wrapper = client:pressed("5")
        wrapper.hooks.OnClick[1](wrapper, "LeftButton", true)
        assert.is_true(client:printedContains("|cff888888[Engage dev] key: auto-attack started|r"))
        assert.are.equal(0, client.screenshots, "not before the game shows it")
        client:advance(0.5)
        assert.are.equal(1, client.screenshots)
    end)

    it("hook each of the addon's buttons once", function()
        local client = shooting()
        local wrapper = client:pressed("5")
        client:place(5, "spell", SPELLS.holyStrike.id)
        assert.are.equal(1, #wrapper.hooks.OnClick)
    end)

    it("take each kind once, kept across sessions, until forgotten", function()
        local client = shooting()
        local wrapper = client:pressed("5")
        local function press()
            for _, hook in ipairs(wrapper.hooks.OnClick) do
                hook(wrapper, "LeftButton", true)
            end
            client:advance(3)
        end
        press()
        press()
        assert.are.equal(1, client.screenshots, "the same kind again")
        assert.is_true(client.Addon.db.global.dev.shots["key: auto-attack started"])
        client.Addon:DevOptions().args.forget.func()
        press()
        assert.are.equal(2, client.screenshots)
    end)

    it("take at most one every two seconds; a kind skipped comes again later", function()
        local client = shooting()
        local wrapper = client:pressed("5")
        wrapper.hooks.OnClick[1](wrapper, "LeftButton", true)
        client:advance(0.5)
        client:slash("options")
        assert.are.equal(1, client.screenshots)
        assert.is_nil(client.Addon.db.global.dev.shots["options window"], "too soon, not marked")
        client:slash("options"):nextFrame():advance(3)
        client:slash("options"):advance(0.5)
        assert.are.equal(2, client.screenshots)
        assert.is_true(client.Addon.db.global.dev.shots["options window"])
    end)

    it("take none while switched off", function()
        local client = NewClient({ dev = true }):login():bind("ACTIONBUTTON5", "5")
        client:place(5, "spell", SPELLS.judgement.id)
        local wrapper = client:pressed("5")
        wrapper.hooks.OnClick[1](wrapper, "LeftButton", true)
        client:advance(3)
        assert.are.equal(0, client.screenshots)
        assert.is_false(client:printedContains("dev]"))
        assert.is_table(client.Addon:GetOptionsTable().args.general.args.dev, "its switch is in the options")
    end)

    it("are not there in a release", function()
        local client = NewClient():login():bind("ACTIONBUTTON5", "5"):place(5, "spell", SPELLS.judgement.id)
        assert.are.same({}, client:pressed("5").hooks)
        assert.is_nil(client.Addon.DevOptions)
        assert.is_nil(client.Addon:GetOptionsTable().args.general.args.dev)
    end)
end)
