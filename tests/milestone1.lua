-- Run from the repository root: luajit tests/milestone1.lua

package.path = "src/?.lua;tests/?.lua;" .. package.path

local x = dofile("tests/xtest.lua")
local fake = require("fakeCc")
local jobs = require("jobs")
local Volume = require("Volume")

fake.install()
local realPrint = print

--- Runs the turtle program without its console output
local function quietly(run)
    print = function() end
    local results = { run() }
    print = realPrint
    return unpack(results)
end

--- A deliberately plain Behaviour: every block, one at a time, top layer first
package.loaded.quarry = function(slice)
    local places = {}
    for y = slice:top(), slice.y, -1 do
        for dx = 0, slice.length - 1 do
            for dz = 0, slice.width - 1 do
                places[#places + 1] = { x = slice.x + dx, y = y, z = slice.z + dz }
            end
        end
    end
    local i = 0
    return function()
        i = i + 1
        return places[i]
    end
end

local config = dofile("src/config.lua")
config.bay.y, config.outputChest.y, config.fuelChest.y = 10, 10, 10
config.travelY = 14

local VOLUME = Volume:new(2, 4, 4, 4, 3, 4)

local function setUp(count, volume)
    volume = volume or VOLUME
    local world = fake.world(config, volume)
    world.job = assert(jobs.quarry(config,
        volume, { x = volume.x + volume.length - 1, y = volume:top(), z = volume.z + volume.width - 1 }, count, 1))
    return world
end

local function boot()
    return quietly(function() return pcall(dofile, "src/worker.lua") end)
end

local function assertDug(world, volume, except)
    except = except or 0
    local left = 0
    for bx = volume.x, volume.x + volume.length - 1 do
        for by = volume.y, volume:top() do
            for bz = volume.z, volume.z + volume.width - 1 do
                if fake.blockAt(bx, by, bz) then left = left + 1 end
            end
        end
    end
    x.assertEq(left, except)
    x.assertEq(world.lost, 0)
    x.assertEq(#world.dugOther, 0)
    local stored = world.stored["minecraft:stone"] or 0
    x.assertEq(stored, volume.length * volume.height * volume.width - except)
end

--- A world where turtles must refuel and unload partway through the job
local function setUpScarce(gpsAvailable)
    local world = setUp(1)
    world.gps = gpsAvailable
    world.stackSize = 2
    local placed = fake.turtle(1, config)
    placed.fuel = 120
    return world, placed
end

x.run{
    "A volume is split into slices that cover it exactly",
    function()
        local slices = Volume:new(0, 0, 0, 10, 2, 3):split(4)
        local nextX = 0
        for _, slice in ipairs(slices) do
            x.assertEq(slice.x, nextX)
            nextX = nextX + slice.length
        end
        x.assertEq(nextX, 10)
    end,

    "The server refuses volumes that are unsafe to dig",
    function()
        x.assertEq(jobs.quarry(config, { x = 0, y = 0, z = 0 }, { x = 1, y = 20, z = 1 }, 1, 1), false)
        x.assertEq(jobs.quarry(config, { x = 0, y = 10, z = 0 }, { x = 4, y = 10, z = 4 }, 1, 1), false)
        x.assertEq(jobs.quarry(config, VOLUME, VOLUME, 2, 1), false)
    end,

    "One turtle digs out the volume and stores every drop",
    function()
        local world = setUp(1)
        fake.use(fake.turtle(1, config))
        assert(boot())
        assertDug(world, VOLUME)
        x.assertEq(jobs.isFinished(world.job), true)
    end,

    "A turtle refuels and unloads partway through when it needs to",
    function()
        local world, placed = setUpScarce(true)
        fake.use(placed)
        assert(boot())
        assertDug(world, VOLUME)
        assert(world.refuels > 0, "Never refuelled")
        assert(world.unloads > 16, "Never unloaded partway through")
    end,

    "A finished turtle that reboots away from the Bay ignores a new job",
    function()
        local world = setUp(1)
        local placed = fake.turtle(1, config)
        fake.use(placed)
        assert(boot())
        world.job = jobs.quarry(config, VOLUME, VOLUME, 1, 2)
        assert(boot())
        x.assertEq(next(world.job.turtles), nil)
    end,

    "Four turtles working at once finish without getting stuck",
    function()
        local volume = Volume:new(2, 4, 4, 8, 3, 8)
        for seed = 1, 20 do
            math.randomseed(seed)
            local world = setUp(4, volume)
            local running = {}
            fake.concurrent = true
            local placedCount, ticks = 0, 0
            while placedCount < 4 or #running > 0 do
                -- Place the next turtle once the Bay is free
                local bayFree = true
                for _, t in pairs(world.turtles) do
                    if t.x == config.bay.x and t.y == config.bay.y and t.z == config.bay.z then bayFree = false end
                end
                if bayFree and placedCount < 4 then
                    placedCount = placedCount + 1
                    running[#running + 1] = {
                        turtle = fake.turtle(placedCount, config),
                        thread = coroutine.create(assert(loadfile("src/worker.lua")))
                    }
                end
                for i = #running, 1, -1 do
                    fake.use(running[i].turtle)
                    quietly(function() assert(coroutine.resume(running[i].thread)) end)
                    if coroutine.status(running[i].thread) == "dead" then table.remove(running, i) end
                end
                ticks = ticks + 1
                assert(ticks < 100000, "Turtles are stuck with seed " .. seed)
            end
            fake.concurrent = false
            assertDug(world, volume)
        end
    end,

    "A turtle with GPS finishes however its reboot is timed",
    function()
        for _, after in ipairs({ false, true }) do
            local rebootAt = 1
            while true do
                local world, placed = setUpScarce(true)
                placed.rebootAt, placed.rebootAfter = rebootAt, after
                fake.use(placed)
                local ok, reason = boot()
                if ok then break end
                assert(reason == "REBOOT", reason)
                assert(boot())
                assert(placed.files["t8s.state"]:find('%["done"%]=true'), "Not done after reboot at " .. rebootAt)
                assertDug(world, VOLUME)
                rebootAt = rebootAt + 1
            end
        end
    end,

    "A turtle without GPS finishes or reports itself lost, and never digs outside",
    function()
        local rebootAt, lost = 1, 0
        while true do
            local world, placed = setUpScarce(false)
            placed.rebootAt, placed.rebootAfter = rebootAt, true
            fake.use(placed)
            local ok, reason = boot()
            if ok then break end
            assert(reason == "REBOOT", reason)
            assert(boot())
            x.assertEq(#world.dugOther, 0)
            if jobs.isFinished(world.job) then
                assertDug(world, VOLUME)
            else
                x.assertEq(world.job.turtles[1].status, "lost")
                lost = lost + 1
            end
            rebootAt = rebootAt + 1
        end
        realPrint("Reboot points without GPS: " .. rebootAt - 1 .. ", left lost: " .. lost)
        assert(lost < rebootAt / 3, lost .. " of " .. rebootAt .. " reboots left the turtle lost")
    end,

    "Protected blocks and bedrock are left in place",
    function()
        local world = setUp(1)
        world.blocks["3,5,5"] = "minecraft:spawner"
        world.blocks["4,4,6"] = "minecraft:bedrock"
        fake.use(fake.turtle(1, config))
        assert(boot())
        assertDug(world, VOLUME, 2)
        x.assertEq(world.blocks["3,5,5"], "minecraft:spawner")
    end,

    "The server program loads",
    function()
        assert(loadfile("src/server.lua"))
        assert(loadfile("src/startup.lua"))
    end
}
