-- jobs.lua: how the server splits a job and tracks who is doing what

local Volume = require("Volume")

local jobs = {}

---@param config table
---@param from { x: integer, y: integer, z: integer }
---@param to { x: integer, y: integer, z: integer }
---@param count integer number of turtles
---@param id number
---@return table | false job, string? reason
function jobs.quarry(config, from, to, count, id)
    local volume = Volume:fromCorners(from, to)
    local longest = math.max(volume.length, volume.width)
    if count % 1 ~= 0 or count < 1 or count > longest then
        return false, "This volume can be split between 1 and " .. longest .. " turtles."
    end
    if config.travelY <= volume:top() then
        return false, "travelY must be above the volume."
    end
    for _, name in ipairs({ "bay", "outputChest", "fuelChest" }) do
        if volume:contains(config[name]) then
            return false, "The volume contains the " .. name .. "."
        end
        if config.travelY <= config[name].y + 1 then
            return false, "travelY must be well above the " .. name .. "."
        end
    end
    return { id = id, slices = volume:split(count), turtles = {} }
end

---Gives a turtle its slice. A turtle that joins again gets the same one.
---@return table reply
function jobs.join(job, turtleId, config)
    if not job then return { type = "wait" } end
    local turtle = job.turtles[turtleId]
    if not turtle then
        local taken = 0
        for _ in pairs(job.turtles) do taken = taken + 1 end
        if taken >= #job.slices then return { type = "wait" } end
        turtle = { slice = taken + 1, status = "joined" }
        job.turtles[turtleId] = turtle
    end
    return { type = "job", job = { id = job.id, slice = job.slices[turtle.slice], config = config } }
end

function jobs.progress(job, turtleId, message)
    local turtle = job and message.job == job.id and job.turtles[turtleId]
    if not turtle then return end
    for _, field in ipairs({ "status", "message", "step", "total", "x", "y", "z", "fuel" }) do
        turtle[field] = message[field]
    end
end

---@return boolean
function jobs.isFinished(job)
    local done = 0
    for _, turtle in pairs(job.turtles) do
        if turtle.status == "done" then done = done + 1 end
    end
    return done == #job.slices
end

---@return string[] lines
function jobs.status(job)
    if not job then return { "No job." } end
    local lines, joined = {}, 0
    for id, turtle in pairs(job.turtles) do
        joined = joined + 1
        lines[#lines + 1] = string.format("#%d %s %d/%d fuel %s at %s,%s,%s %s",
            id, turtle.status, turtle.step or 0, turtle.total or 0, tostring(turtle.fuel or "?"),
            tostring(turtle.x or "?"), tostring(turtle.y or "?"), tostring(turtle.z or "?"),
            turtle.message or "")
    end
    if joined < #job.slices then
        lines[#lines + 1] = "Waiting for " .. (#job.slices - joined) .. " more turtles."
    end
    return lines
end

return jobs
