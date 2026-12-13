-- The log for _DebugLog (Debug.lua), on a stand-in for that addon's DLAPI.

describe("the debug log", function()
    local lines
    before_each(function()
        lines = {}
        _G.DLAPI = {
            DebugLog = function(tab, format, ...)
                lines[#lines + 1] = tab .. ": " .. format:format(...)
            end,
        }
    end)
    after_each(function()
        _G.DLAPI = nil
    end)

    it("has each button it makes and how many keys go to them, when that changes", function()
        local client = NewClient():login():bind("ACTIONBUTTON5", "5"):place(5, "spell", SPELLS.judgement.id)
        client:pressed("5")
        client:fire("SPELLS_CHANGED"):advance(0)
        local made, keys = 0, 0
        for _, line in ipairs(lines) do
            if line == "Engage: keys~button for ActionButton5" then made = made + 1 end
            if line == "Engage: keys~1 taken over" then keys = keys + 1 end
        end
        assert.are.same({ 1, 1 }, { made, keys })
    end)

    it("says when the keys wait for the end of a fight", function()
        local client = NewClient():login()
        client:combat(true)
        client:fire("SPELLS_CHANGED"):advance(0)
        assert.are.equal("Engage: WARN~keys~in combat: wait for its end", lines[#lines])
    end)

    it("keeps a | from colouring the line, a ~ from ending a flag, and a % as it is", function()
        local log = NewClient():login().Addon.Log
        lines = {}
        log("skin", "a | b ~8 100%")
        assert.are.same({ "Engage: skin~a || b ≈8 100%" }, lines)
    end)
end)
