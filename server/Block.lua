--- Represents a minecraft block in the world.
--- Blocks are contained within `Chunks`.
---@class Block: Object3D, Serializable
---@field displayName string
---@field chunk Chunk the containing chunk
---@field index integer the index of this block in the chunk's block array
---@field serializationTag integer block subclass's serialization tag
---@field subclasses Block[] the list of block subclasses
local Block = require("Object3D"):extend("Block")
Block.subclasses = {}

local types = require("SerClass").types

Block.schema = {
    super = Block.super,
    { "displayName", types.string }
}

function Block:init(x, y, z, name)
    Block.super.init(self, x, y, z)
    self.displayName = name
end

---Attempts to move this block up
---@return boolean whether the move was successful
function Block:moveUp()
    local moved = self:movedUp()
    if not self.chunk:getBlockRelative(moved.x, moved.y, moved.z) then
        self:setPosition(moved)
        self.chunk[self.index] = false
        self.chunk:addBlock(self)
        return true
    end
    return false
end

--- Attempts to move this block down
--- @return boolean success
function Block:moveDown()
    local moved = self:movedDown()
    if not self.chunk:getBlockRelative(moved.x, moved.y, moved.z) then
        self:setPosition(moved)
        self.chunk[self.index] = false
        self.chunk:addBlock(self)
        return true
    end
    return false
end

local byte, char, pack, sub = string.byte, string.char, string.pack, string.sub

--- Converts this block to binary
--- @return string binary
function Block:toBinary()
    return char(self.serializationTag) .. pack("<s4", self.displayName)
end

--- (Static) retrieves the block's class and name from a binary palette record
--- @param binary string
--- @return Block class, string name
function Block:fromBinary(binary)
    local tag = byte(binary)
    return self.subclasses[tag] or self, sub(binary, 2)
end

return Block
