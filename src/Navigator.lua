--- Moves a turtle and keeps track of where it is, so that it can carry on after a reboot.
--- It only ever digs inside its slice. All other travel is through open air at `travelY`.
---@class Navigator: class
---@field state table persisted fields: x, y, z, orientation, pending
---@field save fun()
---@field slice Volume
---@field config table
---@field report fun(status: string, message?: string)
local Navigator = require("class"):extend("Navigator")

local floor, random = math.floor, math.random

local RIGHT_TURN = {
    North = "East",
    East = "South",
    South = "West",
    West = "North"
}

local LEFT_TURN = {
    North = "West",
    West = "South",
    South = "East",
    East = "North"
}

local OFFSET = {
    North = { 0, 0, -1 },
    East = { 1, 0, 0 },
    South = { 0, 0, 1 },
    West = { -1, 0, 0 },
    Up = { 0, 1, 0 },
    Down = { 0, -1, 0 }
}

local DIRECTIONS = { "North", "East", "South", "West", "Up", "Down" }

local VERTICAL_MOVE = { Up = "up", Down = "down" }

--- The turtle functions and peripheral side belonging to each kind of move
local SIDES = {
    forward = { inspect = "inspect", dig = "dig", name = "front" },
    up = { inspect = "inspectUp", dig = "digUp", name = "top" },
    down = { inspect = "inspectDown", dig = "digDown", name = "bottom" }
}

local function locate()
    local x, y, z = gps.locate(2)
    if x then return floor(x + 0.5), floor(y + 0.5), floor(z + 0.5) end
end

function Navigator:init(state, save, slice, config, report)
    self.state = state
    self.save = save
    self.slice = slice
    self.config = config
    self.report = report
end

---@param direction string
---@return { x: integer, y: integer, z: integer } position next to the turtle
function Navigator:moved(direction)
    local offset = OFFSET[direction]
    return { x = self.state.x + offset[1], y = self.state.y + offset[2], z = self.state.z + offset[3] }
end

function Navigator:turn(method, turns)
    self.state.pending = { turn = true }
    self.save()
    turtle[method]()
    self.state.orientation = turns[self.state.orientation]
    self.state.pending = nil
    self.save()
end

function Navigator:face(orientation)
    if self.state.orientation == orientation then return end
    if LEFT_TURN[self.state.orientation] == orientation then
        self:turn("turnLeft", LEFT_TURN)
        return
    end
    while self.state.orientation ~= orientation do
        self:turn("turnRight", RIGHT_TURN)
    end
end

---Moves without digging. The intent is saved first so `recover` can tell whether it happened.
---@param move "forward" | "up" | "down"
---@return boolean success, string? reason
function Navigator:move(move)
    local state = self.state
    local target = self:moved(move == "up" and "Up" or move == "down" and "Down" or state.orientation)
    state.pending = { fuel = turtle.getFuelLevel(), x = target.x, y = target.y, z = target.z }
    self.save()
    local ok, reason = turtle[move]()
    if ok then
        state.x, state.y, state.z = target.x, target.y, target.z
    end
    state.pending = nil
    self.save()
    return ok, reason
end

function Navigator:isProtected(side, name)
    -- Turtles, computers and chests are all peripherals
    if peripheral.isPresent(side) then return true end
    for _, pattern in ipairs(self.config.protected) do
        if name:find(pattern) then return true end
    end
    return false
end

---Digs the block in front, above or below, if it is allowed to
---@param move "forward" | "up" | "down"
---@return boolean success, string? reason
function Navigator:dig(move)
    local side = SIDES[move]
    local found, block = turtle[side.inspect]()
    if not found then return true end
    if block.name:find("^computercraft:turtle") then return false, "occupied" end
    local direction = move == "up" and "Up" or move == "down" and "Down" or self.state.orientation
    if not self.slice:contains(self:moved(direction)) then return false, "outside" end
    if self:isProtected(side.name, block.name) then return false, "protected" end
    local ok, reason = turtle[side.dig]()
    -- Liquids are inspectable but cannot be dug, and do not need to be
    if not ok and reason ~= "Nothing to dig here" then return false, reason end
    return true
end

---Moves one block, digging through if necessary
---@param direction string
---@return boolean success, string? reason
function Navigator:step(direction)
    local move = VERTICAL_MOVE[direction]
    if not move then
        self:face(direction)
        move = "forward"
    end
    for _ = 1, 16 do -- Sand and gravel fall back into place
        local ok, reason = self:move(move)
        if ok then return true end
        if reason ~= "Movement obstructed" then return false, reason end
        -- No block means a mob or a player is in the way
        if not turtle[SIDES[move].inspect]() then break end
        local dug, digReason = self:dig(move)
        if not dug then return false, digReason end
    end
    return false, "occupied"
end

---Moves one block in any free direction without digging, to get out of another turtle's way
function Navigator:sidestep()
    local first = random(#DIRECTIONS)
    for i = 0, #DIRECTIONS - 1 do
        local direction = DIRECTIONS[(first + i - 1) % #DIRECTIONS + 1]
        local move = VERTICAL_MOVE[direction]
        if not move then
            self:face(direction)
            move = "forward"
        end
        if self:move(move) then return end
    end
end

function Navigator:nextDirection(target)
    local state = self.state
    local insideSlice = self.slice:contains(state) and self.slice:contains(target)
    if not insideSlice and (state.x ~= target.x or state.z ~= target.z) then
        local travelY = self.config.travelY
        if state.y ~= travelY then return state.y < travelY and "Up" or "Down" end
    end
    if state.x ~= target.x then return state.x < target.x and "East" or "West" end
    if state.z ~= target.z then return state.z < target.z and "South" or "North" end
    return state.y < target.y and "Up" or "Down"
end

function Navigator:moveTo(target)
    local state = self.state
    local waits = 0
    while state.x ~= target.x or state.y ~= target.y or state.z ~= target.z do
        local ok, reason = self:step(self:nextDirection(target))
        if not ok then
            if reason ~= "occupied" then return false, reason end
            waits = waits + 1
            if waits % 20 == 0 then self.report("blocked", "Something is in my way") end
            sleep(random() * 2) -- Random, so that two turtles do not retry in lockstep
            if waits % 3 == 0 then self:sidestep() end
        end
    end
    return true
end

---Moves to a position, going over the top of the slice if the direct way cannot be dug
---@param target { x: integer, y: integer, z: integer }
---@return boolean success, string? reason
function Navigator:travel(target)
    local ok, reason = self:moveTo(target)
    if ok or not (self.slice:contains(self.state) and self.slice:contains(target)) then
        return ok, reason
    end
    local top = self.slice:top()
    ok, reason = self:moveTo({ x = self.state.x, y = top, z = self.state.z })
    if ok then ok, reason = self:moveTo({ x = target.x, y = top, z = target.z }) end
    if ok then ok, reason = self:moveTo(target) end
    return ok, reason
end

---Checks whether the turtle is in the Bay, and if so turns it to face out of it
---@param bay table
---@return boolean
function Navigator:enterBay(bay)
    local found, below = turtle.inspectDown()
    if not found or below.name ~= bay.blocks.below then return false end
    local sides = {}
    for i = 1, 4 do
        local blocked, block = turtle.inspect()
        sides[i] = blocked and block.name or false
        turtle.turnRight()
    end
    for i = 1, 4 do
        if not sides[i]
            and sides[i % 4 + 1] == bay.blocks.right
            and sides[(i + 1) % 4 + 1] == bay.blocks.back
            and sides[(i + 2) % 4 + 1] == bay.blocks.left
        then
            for _ = 1, i - 1 do turtle.turnRight() end
            local state = self.state
            state.x, state.y, state.z, state.orientation = bay.x, bay.y, bay.z, bay.facing
            state.pending = nil
            self.save()
            return true
        end
    end
    return false
end

---Finds the orientation by moving one block and asking GPS what changed
---@return boolean success
function Navigator:findOrientation()
    for _ = 1, 8 do
        for _ = 1, 4 do
            local x, _, z = locate()
            if x and turtle.forward() then
                local newX, _, newZ = locate()
                turtle.back()
                if not newX then return false end
                self.state.orientation = newX > x and "East" or newX < x and "West"
                    or newZ > z and "South" or "North"
                self.state.x, self.state.y, self.state.z = locate()
                return self.state.x ~= nil
            end
            turtle.turnRight()
        end
        -- Walled in on every side, so try a layer higher
        local above = { x = self.state.x, y = self.state.y + 1, z = self.state.z }
        if self.slice:contains(above) then
            local found, block = turtle.inspectUp()
            if found and not self:isProtected("top", block.name) then turtle.digUp() end
        end
        if not turtle.up() then return false end
        self.state.x, self.state.y, self.state.z = locate()
    end
    return false
end

---Works out where the turtle is after a restart away from the Bay
---@return boolean success
function Navigator:recover()
    local state = self.state
    local pending = state.pending
    local x, y, z = locate()
    if x then
        state.x, state.y, state.z = x, y, z
        if not state.orientation or (pending and pending.turn) then
            state.pending = { turn = true }
            self.save()
            if not self:findOrientation() then return false end
        end
    elseif not state.x then
        return false
    elseif pending then
        -- Without GPS, only fuel use shows whether a move happened, and turns use none
        if pending.turn or pending.fuel == "unlimited" then return false end
        if turtle.getFuelLevel() < pending.fuel then
            state.x, state.y, state.z = pending.x, pending.y, pending.z
        end
    end
    state.pending = nil
    self.save()
    return true
end

return Navigator
