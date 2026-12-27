# Code style

Taken from the pre-restart code (commit `da79a87`). New code follows it.

## Layout and naming

- 4 spaces, double quotes.
- Class files are `PascalCase.lua` (`Volume.lua`); other modules and programs are `camelCase.lua` (`rectangle.lua`).
- `camelCase` for variables, functions and fields. `PascalCase` for classes. `UPPER_SNAKE` for constant tables (`LEFT_TURN`).
- A past participle returns a new value (`movedForwards`); a verb changes the object (`moveForward`).

## Modules and classes

- One module per file, returned at the end.
- Classes come from `class.lua`: `local Volume = require("class"):extend("Volume")`, set up in `init`, built with `new`, or `create` to adopt a plain table.
- Call a parent with `ClassName.super.init(self, ...)`. Some old code used `self.super.init`, which recurses forever two levels down.
- Simple data modules are a plain table of functions (`local rectangle = {}`).
- Group methods that satisfy an interface under `-- Impl InterfaceName`.

## Idioms

- Lookup tables over `if` chains.
- Guard early: `if not state then return false, "reason" end`.
- Report expected failures as `false, "reason"`. `error` with a full sentence for mistakes.
- Defaults with `or`: `self.height = height or length`.
- Localise library functions used repeatedly: `local floor = math.floor`.
- Generate families of similar functions with a helper (`defineCommandUpDown "dig"`).

## Comments

- LuaCATS annotations: `---@class Name: class`, `---@field`, `---@param`, `---@return`.
- A `---` line saying what each class and public function is for.
- Comments give the reason when a choice is not obvious ("Note: I'm not using a class because ...").

## Tests

- In `tests/`, using `xtest.lua`: `x.run{ "What should happen", function() ... end }`.
