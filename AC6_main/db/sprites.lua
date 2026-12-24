-- Only high-frequency flight artwork is in this sprite. Movies, menus
-- and radio sequences use their own controls.
dofile(path.."/scripts/map_assets.lua")
dofile(path.."/scripts/flight_sprites.lua")
-- Normal is the control default. Address even the plain fill through
-- an explicit state when reusing a slot for a line or progress bar.
local states={Normal={Frames={{texture=path.."/media/solid.png"}}}}
-- Each frequently changed terrain mask has its own default state. Forts
-- can bind the registered name directly without a second state change.
table.insert(Sprites,{Name=AC6FlightSpriteName,States=states})
AC6FlightSprites(function(state,file,name)
    local texture=AC6Media(file)..".png"
    if state then states[state]={Frames={{texture=texture}}} end
    if name then
        table.insert(Sprites,{Name=name,States={Normal={Frames={{texture=texture}}}}})
    end
end)
