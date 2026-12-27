-- store.lua: tables saved to disk in a way that survives a reboot mid-write

local store = {}

---@param path string
---@return table | nil
function store.load(path)
    -- A reboot between deleting the old file and renaming the new one leaves only the new one
    local found = fs.exists(path) and path or path .. ".tmp"
    if not fs.exists(found) then return end
    local file = fs.open(found, "r")
    local value = textutils.unserialize(file.readAll())
    file.close()
    return value
end

---@param path string
---@param value table
function store.save(path, value)
    local file = fs.open(path .. ".tmp", "w")
    file.write(textutils.serialize(value))
    file.close()
    fs.delete(path)
    fs.move(path .. ".tmp", path)
end

return store
