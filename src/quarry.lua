-- quarry.lua: the quarry Behaviour. This file is yours to write.
--
-- Given a turtle's slice (a `Volume`), return an iterator of the places to visit, in order:
--
--     { x = 1, y = 2, z = 3, up = true, down = true }
--
-- The turtle gets to each place, digging as it goes, then digs the block above if `up` is set
-- and the block below if `down` is set. Moving, fuel, unloading and resuming are handled for you.
--
-- The iterator must:
--   * give the same places in the same order every time, or a rebooted turtle loses its place
--   * end
--   * only give places inside the slice

---@class Step
---@field x integer
---@field y integer
---@field z integer
---@field up? boolean
---@field down? boolean

---@param slice Volume
---@return fun(): Step | nil
return function(slice)
    error("The quarry Behaviour is not written yet. See quarry.lua.")
end
