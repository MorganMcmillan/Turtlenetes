-- fakeCc.lua: just enough of CC:Tweaked and a Minecraft world to run turtles outside the game

local jobs = require("jobs")

local fake = {}

local OFFSET = { North = { 0, 0, -1 }, East = { 1, 0, 0 }, South = { 0, 0, 1 }, West = { -1, 0, 0 } }
local RIGHT = { North = "East", East = "South", South = "West", West = "North" }
local LEFT = { North = "West", West = "South", South = "East", East = "North" }
local BACK = { North = "South", East = "West", South = "North", West = "East" }

local world, current

local function key(x, y, z)
    return x .. "," .. y .. "," .. z
end

local function target(side)
    local x, y, z = current.x, current.y, current.z
    if side == "top" then return x, y + 1, z end
    if side == "bottom" then return x, y - 1, z end
    local offset = OFFSET[side == "back" and BACK[current.orientation] or current.orientation]
    return x + offset[1], y, z + offset[3]
end

local function blockAt(x, y, z)
    for _, other in pairs(world.turtles) do
        if other.placed and other.x == x and other.y == y and other.z == z then
            return "computercraft:turtle_normal"
        end
    end
    return world.blocks[key(x, y, z)]
end

--- Counts turtle actions, simulating a reboot around the chosen one, and lets other turtles run
local function action(apply)
    current.actions = current.actions + 1
    local reboot = current.actions == current.rebootAt
    if reboot and not current.rebootAfter then error("REBOOT", 0) end
    local ok, reason = apply()
    if reboot then error("REBOOT", 0) end
    if fake.concurrent then coroutine.yield() end
    return ok, reason
end

local function move(side)
    return action(function()
        if current.fuel < 1 then return false, "Out of fuel" end
        local x, y, z = target(side)
        if blockAt(x, y, z) then return false, "Movement obstructed" end
        current.x, current.y, current.z = x, y, z
        current.fuel = current.fuel - 1
        return true
    end)
end

local function turn(turns)
    return action(function()
        current.orientation = turns[current.orientation]
        return true
    end)
end

local function give(name)
    for i = current.selected, current.selected + 15 do
        local slot = (i - 1) % 16 + 1
        local item = current.inventory[slot]
        if not item then
            current.inventory[slot] = { name = name, count = 1 }
            return
        elseif item.name == name and item.count < world.stackSize then
            item.count = item.count + 1
            return
        end
    end
    world.lost = world.lost + 1
end

local function dig(side)
    return action(function()
        local x, y, z = target(side)
        local name = blockAt(x, y, z)
        if not name then return false, "Nothing to dig here" end
        if name == "minecraft:bedrock" then return false, "Cannot break unbreakable block" end
        if name ~= "minecraft:stone" then world.dugOther[#world.dugOther + 1] = name end
        world.blocks[key(x, y, z)] = nil
        give(name)
        return true
    end)
end

local function inspect(side)
    local name = blockAt(target(side))
    if not name then return false, "No block to inspect" end
    return true, { name = name }
end

local turtleApi = {
    forward = function() return move("front") end,
    back = function() return move("back") end,
    up = function() return move("top") end,
    down = function() return move("bottom") end,
    turnLeft = function() return turn(LEFT) end,
    turnRight = function() return turn(RIGHT) end,
    dig = function() return dig("front") end,
    digUp = function() return dig("top") end,
    digDown = function() return dig("bottom") end,
    inspect = function() return inspect("front") end,
    inspectUp = function() return inspect("top") end,
    inspectDown = function() return inspect("bottom") end,
    select = function(slot) current.selected = slot end,
    getItemCount = function(slot) local item = current.inventory[slot] return item and item.count or 0 end,
    getFuelLevel = function() return current.fuel end,
    getFuelLimit = function() return 20000 end,
    refuel = function()
        local item = current.inventory[current.selected]
        if not item or item.name ~= "minecraft:coal" then return false end
        world.refuels = world.refuels + 1
        current.fuel = current.fuel + 80 * item.count
        current.inventory[current.selected] = nil
        return true
    end,
    dropDown = function()
        return action(function()
            local item = current.inventory[current.selected]
            if not item then return false end
            if blockAt(target("bottom")) ~= "minecraft:chest" then
                world.lost = world.lost + item.count
            else
                world.unloads = world.unloads + 1
                world.stored[item.name] = (world.stored[item.name] or 0) + item.count
            end
            current.inventory[current.selected] = nil
            return true
        end)
    end,
    suckDown = function(count)
        return action(function()
            current.inventory[current.selected] = { name = "minecraft:coal", count = count }
            return true
        end)
    end
}

local function serialize(value)
    if type(value) ~= "table" then
        return type(value) == "string" and string.format("%q", value) or tostring(value)
    end
    local parts = {}
    for k, v in pairs(value) do
        parts[#parts + 1] = "[" .. serialize(k) .. "]=" .. serialize(v)
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function unserialize(text)
    return assert(loadstring("return " .. text))()
end

local function copy(value)
    return unserialize(serialize(value))
end

local SERVER = 99

---Creates a world of stone with a Bay, two chests and open air above y = 9
---@return table world
function fake.world(config, volume)
    world = { blocks = {}, turtles = {}, stored = {}, dugOther = {}, lost = 0, gps = true, stackSize = 64, unloads = 0, refuels = 0 }
    for x = volume.x - 1, volume.x + volume.length do
        for y = volume.y - 1, volume:top() do
            for z = volume.z - 1, volume.z + volume.width do
                world.blocks[key(x, y, z)] = "minecraft:stone"
            end
        end
    end
    local bay = config.bay
    local function set(dx, dy, dz, name) world.blocks[key(bay.x + dx, bay.y + dy, bay.z + dz)] = name end
    set(0, -1, 0, bay.blocks.below)
    set(0, 0, 1, bay.blocks.back)
    set(-1, 0, 0, bay.blocks.left)
    set(1, 0, 0, bay.blocks.right)
    for _, chest in ipairs({ config.outputChest, config.fuelChest }) do
        world.blocks[key(chest.x, chest.y, chest.z)] = "minecraft:chest"
    end
    world.config = config
    return world
end

---@return table turtle placed in the Bay with a little fuel
function fake.turtle(id, config)
    local bay = config.bay
    local placed = {
        id = id, x = bay.x, y = bay.y, z = bay.z, orientation = "East",
        fuel = 200, inventory = {}, selected = 1, files = {}, actions = 0, placed = true, inbox = {}
    }
    world.turtles[id] = placed
    return placed
end

function fake.blockAt(x, y, z)
    return world.blocks[key(x, y, z)]
end

---Makes a turtle the one that the fake APIs act on
function fake.use(turtle)
    current = turtle
end

function fake.install()
    turtle = turtleApi
    sleep = function() if fake.concurrent then coroutine.yield() end end
    os.getComputerID = function() return current.id end
    os.getComputerLabel = function() return current.label end
    os.setComputerLabel = function(label) current.label = label end
    gps = { locate = function() if world.gps then return current.x, current.y, current.z end end }
    peripheral = {
        find = function() return {} end,
        getName = function() return "left" end,
        isPresent = function(side)
            local name = blockAt(target(side))
            return name ~= nil and (name == "minecraft:chest" or name:find("^computercraft:") ~= nil)
        end,
        hasType = function(side) return blockAt(target(side)) == "minecraft:chest" end
    }
    textutils = { serialize = serialize, unserialize = unserialize }
    fs = {
        exists = function(path) return current.files[path] ~= nil end,
        delete = function(path) current.files[path] = nil end,
        move = function(from, to) current.files[to], current.files[from] = current.files[from], nil end,
        open = function(path, mode)
            return {
                readAll = function() return current.files[path] end,
                write = function(text) current.files[path] = text end,
                close = function() end
            }
        end
    }
    rednet = {
        open = function() end,
        lookup = function() return SERVER end,
        send = function(_, message)
            if message.type == "join" then
                current.inbox[#current.inbox + 1] = copy(jobs.join(world.job, current.id, world.config))
            else
                jobs.progress(world.job, current.id, copy(message))
            end
            return true
        end,
        receive = function()
            local message = table.remove(current.inbox, 1)
            if message then return SERVER, message end
        end
    }
end

return fake
