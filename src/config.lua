-- config.lua: only the server's copy matters, apart from serverName, which turtles also read

return {
    serverName = "t8s",

    -- Where turtles are placed. `facing` is the direction of the open front.
    bay = {
        x = 0, y = 64, z = 0,
        facing = "North",
        blocks = {
            back = "minecraft:red_concrete",
            left = "minecraft:blue_concrete",
            right = "minecraft:green_concrete",
            below = "minecraft:yellow_concrete"
        }
    },

    -- Turtles stand on top of these, so leave the block above each one free
    outputChest = { x = 2, y = 64, z = 0 },
    fuelChest = { x = 4, y = 64, z = 0 },

    -- Height turtles travel at. Must be open air, above the volume, the Bay and the chests.
    travelY = 90,

    -- How full to fill the tank when refuelling
    fuelTarget = 5000,

    -- Lua patterns of blocks that are never dug. Anything that is a peripheral is also left alone.
    protected = { "^computercraft:", "spawner" }
}
