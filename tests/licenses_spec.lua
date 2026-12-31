-- Every library that ships is named with its license in Licenses/README.md.

local sh = require("tests.sh")

describe("Licenses/README.md", function()
    local text = sh.read("Licenses/README.md")

    it("names every library of .pkgmeta", function()
        for _, external in ipairs(require("tests.libs").readExternals(sh.read(".pkgmeta"))) do
            local name = external.dir:match("([^/]+)$")
            assert.is_truthy(text:find(name, 1, true), name)
        end
    end)

    it("links only to files that are there", function()
        for file in text:gmatch("%]%(([^:)]+)%)") do
            assert.is_truthy(sh.read("Licenses/" .. file), file)
        end
    end)
end)
