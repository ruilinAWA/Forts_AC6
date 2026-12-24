-- Development reads the original media tree. The release builder substitutes
-- the local map mod name or its actual Workshop ID in the two entry points.
local mapPackage = "3861990452"
local main=path.."/media/"
local maps=main
if mapPackage then
    local root=path:gsub("\\","/"):gsub("/+$","")
    local parent=root:match("^(.*[/])[^/]+$") or (root=="." and "../" or "mods/")
    local folder=root:match("%d+$") and mapPackage or "AC6_map"
    maps=parent..folder.."/media/"
end

-- Logical names are extensionless. Keep localized overlays, audio, HUD,
-- hangar, aircraft, weapons and radio in the main mod.
function AC6Media(name)
    if name:find("^bay/") or name:find("^vapor/") or name=="menu/chart"
        or name:find("^menu/m0[123]/[^/]+$") then
        return maps..name
    end
    return main..name
end
