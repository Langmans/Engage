-- The target options (Core\Keys.lua, Core\Options.lua): before the auto-attack starts, a key taken
-- over can let go of a dead or a friendly target and target the nearest enemy when there is none.
-- All off by default; only keys on an instant attack get them, every other key is left alone.

---A logged-in client, key 5 on an instant attack and key 6 on a heal, with the options given.
---@param options table<string, boolean>? profile settings
---@return table
local function client56(options)
    local client = NewClient():login()
    for key, value in pairs(options or {}) do
        client.Addon.db.profile[key] = value
    end
    client:bind("ACTIONBUTTON5", "5"):bind("ACTIONBUTTON6", "6")
    return client:place(5, "spell", SPELLS.judgement.id):place(6, "spell", SPELLS.holyLight.id)
end

---The macro of key 5's button.
---@param client table
---@return string
local function macro5(client)
    return client:pressed("5"):GetAttribute("macrotext")
end

describe("the target options", function()
    it("are off at first: only the auto-attack and the click", function()
        local client = client56()
        assert.is_false(client.Addon.db.profile.clearDead)
        assert.is_false(client.Addon.db.profile.clearHelp)
        assert.is_false(client.Addon.db.profile.targetEnemy)
        assert.are.equal("/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1", macro5(client))
    end)

    it("put the target lines first, in one /cleartarget, as a macro would", function()
        local client = client56({ clearDead = true, clearHelp = true, targetEnemy = true })
        assert.are.equal(
            "/cleartarget [help][dead]\n/targetenemy [noexists]\n/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1",
            macro5(client)
        )
    end)

    it("each add only their own condition", function()
        assert.are.equal(
            "/cleartarget [dead]\n/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1",
            macro5(client56({ clearDead = true }))
        )
        assert.are.equal(
            "/cleartarget [help]\n/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1",
            macro5(client56({ clearHelp = true }))
        )
        assert.are.equal(
            "/targetenemy [noexists]\n/startattack [harm,nodead]\n/click ActionButton5 LeftButton 1",
            macro5(client56({ targetEnemy = true }))
        )
    end)

    it("change the keys at once when switched in the options", function()
        local client = client56()
        local options = LibStub("AceConfigRegistry-3.0"):GetOptionsTable("Engage", "dialog", "test-1")
        local target = options.args.general.args.target.args
        for _, key in ipairs({ "clearDead", "clearHelp", "targetEnemy" }) do
            local info = { "general", "target", key }
            assert.is_false(target[key].get(info), key)
            target[key].set(info, true)
            assert.is_true(client.Addon.db.profile[key], key)
        end
        client:advance(0)
        assert.is_truthy(macro5(client):find("/cleartarget [help][dead]", 1, true))
    end)

    it("show the macro a key taken over runs, as the options make it", function()
        local client = client56()
        local options = LibStub("AceConfigRegistry-3.0"):GetOptionsTable("Engage", "dialog", "test-1")
        local preview = options.args.general.args.target.args.preview
        assert.are.equal("/startattack [harm,nodead]\n/click <button> LeftButton 1", preview.name())
        client.Addon.db.profile.clearDead = true
        client.Addon.db.profile.targetEnemy = true
        client.cvars.ActionButtonUseKeyDown = false
        assert.are.equal(
            "/cleartarget [dead]\n/targetenemy [noexists]\n/startattack [harm,nodead]\n/click <button> LeftButton",
            preview.name()
        )
    end)
end)

describe("pressing an instant attack", function()
    it("on a dead target: off, nothing changes and no attack", function()
        local client = client56()
        client.target = "deadEnemy"
        client:press("5")
        assert.are.equal("deadEnemy", client.target)
        assert.is_false(client.attacking)
    end)

    it("on a dead target: lets go of it, targets the next enemy and attacks it", function()
        local client = client56({ clearDead = true, targetEnemy = true })
        client.target = "deadEnemy"
        client:press("5")
        assert.are.equal("enemy", client.target)
        assert.is_true(client.attacking)
        assert.are.same({ "enemy" }, client.castAt, "the spell goes to the new target")
    end)

    it("on a friend: lets go of them, targets the next enemy and attacks it", function()
        local client = client56({ clearHelp = true, targetEnemy = true })
        client.target = "friend"
        client:press("5")
        assert.are.equal("enemy", client.target)
        assert.is_true(client.attacking)
    end)

    it("with nothing targeted: targets the next enemy", function()
        local client = client56({ targetEnemy = true })
        client.target = nil
        client:press("5")
        assert.are.equal("enemy", client.target)
        assert.is_true(client.attacking)
    end)

    it("keeps a live enemy targeted", function()
        local client = client56({ clearDead = true, clearHelp = true, targetEnemy = true })
        client:press("5")
        assert.are.equal("enemy", client.target)
        assert.is_true(client.attacking)
    end)

    it("leaves a heal's key alone: a friend stays targeted", function()
        local client = client56({ clearDead = true, clearHelp = true, targetEnemy = true })
        client.target = "friend"
        client:press("6")
        assert.are.equal("friend", client.target)
        assert.are.same({ { slot = 6, keyPress = true } }, client.used)
    end)
end)
