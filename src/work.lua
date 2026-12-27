-- work.lua: how a turtle carries out its slice

local Volume = require("Volume")
local Navigator = require("Navigator")

local abs, max, min = math.abs, math.max, math.min

local work = {}

--- Reasons that mean a place can never be reached, so it is skipped
local UNREACHABLE = {
    ["protected"] = true,
    ["Cannot break unbreakable block"] = true,
    ["Cannot break protected block"] = true
}

local BLOCKED = {
    ["outside"] = "A block outside of my slice is in the way",
    ["protected"] = "A protected block is in the way"
}

local function distance(from, to, travelY)
    return abs(from.y - travelY) + abs(from.x - to.x) + abs(from.z - to.z) + abs(to.y - travelY)
end

local function above(position)
    return { x = position.x, y = position.y + 1, z = position.z }
end

local function emptySlot()
    local first, count = nil, 0
    for i = 1, 16 do
        if turtle.getItemCount(i) == 0 then
            first = first or i
            count = count + 1
        end
    end
    return first, count
end

local function refuelFromInventory()
    for i = 1, 16 do
        if turtle.getItemCount(i) > 0 then
            turtle.select(i)
            turtle.refuel()
        end
    end
end

---Goes to a place, waiting out anything temporary
---@param skippable? boolean give up on places that can never be reached
---@return boolean success, string? reason
local function reach(navigator, target, skippable)
    while true do
        local ok, reason = navigator:travel(target)
        if ok then return true end
        if skippable and UNREACHABLE[reason] then return false, reason end
        navigator.report("blocked", BLOCKED[reason] or reason)
        if reason == "Out of fuel" then
            refuelFromInventory()
        else
            navigator:sidestep()
        end
        sleep(5)
    end
end

local function waitForChest(navigator)
    while not peripheral.hasType("bottom", "inventory") do
        navigator.report("waiting", "There is no chest below me")
        sleep(5)
    end
end

local function unload(navigator)
    reach(navigator, above(navigator.config.outputChest))
    waitForChest(navigator)
    for i = 1, 16 do
        while turtle.getItemCount(i) > 0 do
            turtle.select(i)
            if not turtle.dropDown() then
                navigator.report("waiting", "The output chest is full")
                sleep(5)
            end
        end
    end
    turtle.select(1)
end

local function refuel(navigator, target)
    if turtle.getFuelLevel() == "unlimited" or turtle.getFuelLevel() >= target then return end
    reach(navigator, above(navigator.config.fuelChest))
    waitForChest(navigator)
    while turtle.getFuelLevel() < target do
        local slot = emptySlot()
        if slot then turtle.select(slot) end
        if not slot or not turtle.suckDown(8) then
            navigator.report("waiting", "I need fuel in the fuel chest")
            sleep(5)
        elseif not turtle.refuel() then
            navigator.report("waiting", "The fuel chest holds something that is not fuel")
            sleep(5)
        end
    end
    turtle.select(1)
end

---Empties and refuels the turtle if it is running short of room or fuel
local function resupply(navigator)
    local config, state = navigator.config, navigator.state
    local travelY = config.travelY
    local toStation = distance(state, above(config.outputChest), travelY)
        + distance(config.outputChest, config.fuelChest, travelY)
    local fuel = turtle.getFuelLevel()
    local _, free = emptySlot()
    if free < 3 or (fuel ~= "unlimited" and fuel < toStation + 100) then
        unload(navigator)
        refuel(navigator, min(max(config.fuelTarget, 3 * toStation), turtle.getFuelLimit()))
    end
end

local function digIfAsked(navigator, move)
    local ok, reason = navigator:dig(move)
    if not ok and reason ~= "occupied" then
        navigator.report("skipped", "Left a block: " .. reason)
    end
end

---Establishes where the turtle is, using the Bay, its saved state or GPS
local function findPosition(navigator)
    return navigator:enterBay(navigator.config.bay) or navigator:recover()
end

---Carries out the job in `state`, continuing from the last finished step
---@param state table
---@param save fun()
---@param report fun(status: string, message?: string)
---@return boolean finished
function work.run(state, save, report)
    local behaviour = require("quarry")
    local config = state.job.config
    local slice = Volume:create(state.job.slice)
    local navigator = Navigator:new(state, save, slice, config, report)

    local total = 0
    for _ in behaviour(slice) do total = total + 1 end
    state.total = total

    if not findPosition(navigator) then
        report("lost", "Put me back in the Bay")
        return false
    end

    while turtle.getFuelLevel() == 0 do
        refuelFromInventory()
        if turtle.getFuelLevel() == 0 then
            report("waiting", "Put some fuel in my inventory")
            sleep(5)
        end
    end

    local nextStep = behaviour(slice)
    for _ = 1, state.step do nextStep() end

    for step in nextStep do
        if not slice:contains(step) then
            error("The Behaviour asked for a place outside of the slice.")
        end
        resupply(navigator)

        local ok, reason = reach(navigator, step, true)
        if ok then
            if step.up then digIfAsked(navigator, "up") end
            if step.down then digIfAsked(navigator, "down") end
        else
            report("skipped", "Could not reach a place: " .. reason)
        end

        state.step = state.step + 1
        save()
        report("working")
    end

    unload(navigator)
    -- Wait out of everyone's way, in the top corner of the slice
    reach(navigator, { x = slice.x, y = slice:top(), z = slice.z }, true)
    state.done = true
    save()
    report("done")
    return true
end

return work
