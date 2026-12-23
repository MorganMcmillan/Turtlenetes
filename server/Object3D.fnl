(import-macros {: meth : fset} :class-macros)

(local {: class} (require :class))
(local {: types} (require :SerClass))

--- An object that exists in 3D space.
---@class Object3D: class, Serializable, Drawable3D
---@field x integer
---@field y integer
---@field z integer
---@field color? integer
local Object3D = require("class"):extend("Object3D")

(class {
       :schema [[:x types.i32]
                [:y types.i32]
                [:z types.i32]]
       :init (meth [$x $y $z])
       :xyz (meth [] (values $x $y $z))
       :set-xyz (meth [$x $y $z])
       :set-position (meth [other]
                           (fset $x other.x)
                           (fset $y other.y)
                           (fset $z other.z))
       :draw (meth [buffer]
                   (buffer:draw-cube $x $y $z (call-on (+ 1) $x $y $z) (or $color colors.lightBlue)))
       :moved-forwards (meth [direction]
                             ())
       })

---Create a new Object3D moved in the direction
---@param direction string
---@return Object3D
function Object3D:movedForwards(direction)
    local x, z = self.x, self.z
    if direction == "North" then
        z = z - 1
    elseif direction == "East" then
        x = x + 1
    elseif direction == "South" then
        z = z + 1
    elseif direction == "West" then
        x = x - 1
    else
        error("Invalid direction " .. direction .. ".")
    end
    return Object3D:new(x, self.y, z)
end

local OPPOSITE_DIRECTION = {
    North = "South",
    East = "West",
    South = "North",
    West = "East"
}

---Create a new Object3D moved in the opposite direction
---@param direction string
---@return Object3D
function Object3D:movedBackwards(direction)
    return self:movedForwards(OPPOSITE_DIRECTION[direction])
end

---Create a new Object3D moved upwards
---@return Object3D
function Object3D:movedUp()
    return Object3D:new(self.x, self.y + 1, self.z)
end

---Create a new Object3D moved downwards
---@return Object3D
function Object3D:movedDown()
    return Object3D:new(self.x, self.y - 1, self.z)
end

return Object3D
