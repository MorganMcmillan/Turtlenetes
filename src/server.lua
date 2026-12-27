-- server.lua: the server program

local config = require("config")
local store = require("store")
local jobs = require("jobs")

local STATE_PATH = "t8s.server"

local modem = peripheral.find("modem")
if not modem then
    error("Modem not found. Please ensure that a modem is attached before running this program.")
end
rednet.open(peripheral.getName(modem))
rednet.host("t8s", config.serverName)

local state = store.load(STATE_PATH) or {}

local function save()
    store.save(STATE_PATH, state)
end

local function listen()
    while true do
        local sender, message = rednet.receive("t8s")
        if type(message) == "table" then
            if message.type == "join" then
                rednet.send(sender, jobs.join(state.job, sender, config), "t8s")
                save()
            elseif message.type == "progress" then
                jobs.progress(state.job, sender, message)
                save()
            end
        end
    end
end

local commands = {}

function commands.quarry(args)
    local numbers = {}
    for i = 1, 7 do
        local number = tonumber(args[i])
        if not number then
            print("Usage: quarry x1 y1 z1 x2 y2 z2 turtles")
            return
        end
        numbers[i] = math.floor(number)
    end
    if state.job and not jobs.isFinished(state.job) then
        print("A job is still running. Use cancel first.")
        return
    end
    local x1, y1, z1, x2, y2, z2, count = unpack(numbers)
    local job, reason = jobs.quarry(config,
        { x = x1, y = y1, z = z1 }, { x = x2, y = y2, z = z2 }, count, os.epoch("utc"))
    if not job then
        print(reason)
        return
    end
    state.job = job
    save()
    print("Now place " .. count .. " turtles in the Bay, one at a time.")
end

function commands.status()
    for _, line in ipairs(jobs.status(state.job)) do
        print(line)
    end
end

function commands.cancel()
    state.job = nil
    save()
    print("Cancelled. Turtles already working carry on until they are rebooted.")
end

function commands.help()
    print("quarry x1 y1 z1 x2 y2 z2 turtles")
    print("status")
    print("cancel")
end

local function console()
    print("Turtlenetes server. Type help for commands.")
    while true do
        write("> ")
        local words = {}
        for word in read():gmatch("%S+") do
            words[#words + 1] = word
        end
        local command = commands[table.remove(words, 1)] or commands.help
        command(words)
    end
end

parallel.waitForAny(listen, console)
