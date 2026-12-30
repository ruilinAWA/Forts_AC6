-- Development reads the original media tree. The release builder inserts
-- the same Workshop ID here and in mod.lua's Include list.
local mapPackage = "3861990452"
local main=path.."/media/"
local maps=main
if mapPackage then
    local root=path:gsub("\\","/"):gsub("/+$","")
    -- Forts resolves textures relative to data/, including in db/sprites.lua.
    -- A Workshop main already has the right parent. A local main does not.
    local workshop=root:match("^(.*[/]410900)/[^/]+$")
    if not workshop then
        local apps=root:match("^(.*)/common/[^/]+/data/mods/[^/]+$")
        -- Offline tools with path="." run two levels below data/.
        apps=apps or (root=="." and "../../../../.." or "../../..")
        workshop=apps.."/workshop/content/410900"
    end
    maps=workshop.."/"..mapPackage.."/media/"
end

-- Logical names are extensionless. Keep localized overlays, audio, HUD,
-- hangar, aircraft, weapons and radio in the main mod.
function AC6Media(name)
    if name:find("^bay/") or name:find("^vapor/") or name=="menu/chart"
        or name:find("^menu/m0[1234]/[^/]+$") then
        return maps..name
    end
    return main..name
end
