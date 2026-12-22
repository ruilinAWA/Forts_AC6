-- Only high-frequency flight artwork is in this sprite. Movies, menus
-- and radio sequences use their own controls.
dofile(path.."/scripts/flight_sprites.lua")
-- Normal is the control default. Address even the plain fill through
-- an explicit state when reusing a slot for a line or progress bar.
local states={Normal={Frames={{texture=path.."/media/solid.png"}}}}
AC6FlightSprites(function(state,file)
    states[state]={Frames={{texture=path.."/media/"..file..".png"}}}
end)
table.insert(Sprites,{Name=AC6FlightSpriteName,States=states})
