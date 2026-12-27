-- worker.lua: the turtle program

local config = require("config")
local store = require("store")
local work = require("work")

local STATE_PATH = "t8s.state"

local modem = peripheral.find("modem")
if not modem then
    error("Modem not found. Please ensure that a modem is attached before running this program.")
end
rednet.open(peripheral.getName(modem))

-- A labelled turtle keeps its files when it is broken and placed again
if not os.getComputerLabel() then
    os.setComputerLabel("t8s-" .. os.getComputerID())
end

local state = store.load(STATE_PATH) or {}

local function save()
    store.save(STATE_PATH, state)
end

---Asks the server for a job. Keeps the saved one if the server cannot be reached.
local function join()
    state.serverId = rednet.lookup("t8s", config.serverName) or state.serverId
    if not state.serverId then return end
    rednet.send(state.serverId, { type = "join" }, "t8s")
    local sender, reply = rednet.receive("t8s", 5)
    if sender ~= state.serverId or type(reply) ~= "table" or reply.type ~= "job" then return end
    if not state.job or state.job.id ~= reply.job.id then
        state.step = 0
        state.done = false
    end
    state.job = reply.job
    save()
end

local lastStatus

local function report(status, message)
    if status ~= "working" and status .. tostring(message) ~= lastStatus then
        print(status, message or "")
    end
    lastStatus = status .. tostring(message)
    if not state.serverId then return end
    rednet.send(state.serverId, {
        type = "progress",
        job = state.job.id,
        status = status,
        message = message,
        step = state.step,
        total = state.total,
        x = state.x,
        y = state.y,
        z = state.z,
        fuel = turtle.getFuelLevel()
    }, "t8s")
end

-- A finished turtle only takes new work from the Bay, not wherever it happened to reboot
if state.done then
    local found, below = turtle.inspectDown()
    if not found or below.name ~= state.job.config.bay.blocks.below then
        print("Job finished. Put me in the Bay when there is a new one.")
        return
    end
end

join()
while not state.job do
    print("Waiting for a job from the server")
    sleep(5)
    join()
end

if state.done then
    print("Job finished. Put me in the Bay when there is a new one.")
    return
end

work.run(state, save, report)
