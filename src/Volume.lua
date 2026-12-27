--- A box of blocks. `x`, `y`, `z` is its lowest corner.
---@class Volume: class
---@field x integer
---@field y integer
---@field z integer
---@field length integer x-axis length
---@field height integer y-axis height
---@field width integer z-axis width
local Volume = require("class"):extend("Volume")

local abs, floor, min = math.abs, math.floor, math.min

function Volume:init(x, y, z, length, height, width)
    self.x = x
    self.y = y
    self.z = z
    self.length = length
    self.height = height or length
    self.width = width or length
end

---(Static) creates the volume spanning two opposite corners, both included
---@param a { x: integer, y: integer, z: integer }
---@param b { x: integer, y: integer, z: integer }
---@return Volume
function Volume:fromCorners(a, b)
    return self:new(
        min(a.x, b.x), min(a.y, b.y), min(a.z, b.z),
        abs(a.x - b.x) + 1, abs(a.y - b.y) + 1, abs(a.z - b.z) + 1)
end

---@return integer y of the highest layer
function Volume:top()
    return self.y + self.height - 1
end

---@param position { x: integer, y: integer, z: integer }
---@return boolean
function Volume:contains(position)
    return
        position.x >= self.x and position.x < self.x + self.length and
        position.y >= self.y and position.y < self.y + self.height and
        position.z >= self.z and position.z < self.z + self.width
end

---Cuts this volume into slices of near equal size along its longer horizontal side
---@param count integer
---@return Volume[]
function Volume:split(count)
    local alongX = self.length >= self.width
    local size = alongX and self.length or self.width
    local slices, offset = {}, 0
    for i = 1, count do
        local thickness = floor(size / count) + (i <= size % count and 1 or 0)
        if alongX then
            slices[i] = Volume:new(self.x + offset, self.y, self.z, thickness, self.height, self.width)
        else
            slices[i] = Volume:new(self.x, self.y, self.z + offset, self.length, self.height, thickness)
        end
        offset = offset + thickness
    end
    return slices
end

return Volume
