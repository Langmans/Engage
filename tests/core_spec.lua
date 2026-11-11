-- The core (Core\Addon.lua): loading, the saved data, the fixed value sets.

describe("the core", function()
    it("loads without errors and keeps its data in its saved variables", function()
        local client = NewClient():login()
        assert.are.same({}, client.errors)
        assert.is_table(Saved())
        assert.is_true(client.Addon.db.profile.enabled)
    end)

    it("loads with ElvUI's bars too", function()
        local client = NewClient({ elvui = true }):login()
        assert.are.same({}, client.errors)
    end)

    it("speaks English in another client language until translations fill in", function()
        local client = NewClient({ locale = "deDE" }):login()
        assert.are.same({}, client.errors)
        assert.is_string(client.Addon.L.GENERAL_DESC)
    end)

    it("names its fixed value sets with the game's own IDs and binding commands", function()
        local addon = NewClient():login().Addon
        assert.are.equal(6603, addon.spells.autoAttack)
        assert.are.equal(75, addon.spells.autoShot)
        assert.are.equal(#BLIZZARD_BARS, #addon.BLIZZARD_BARS)
        for i, bar in ipairs(BLIZZARD_BARS) do
            assert.are.equal(bar.command, addon.BLIZZARD_BARS[i].command)
            assert.are.equal(bar.button, addon.BLIZZARD_BARS[i].button)
        end
    end)
end)
