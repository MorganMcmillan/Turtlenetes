# Milestone 1: a swarm quarry

## Done means

4 turtles with GPS finish a 16×16 quarry through a server reboot and a turtle reboot, every drop ends up in a chest, and you never touch a turtle after placing them.

## Status

Everything except the quarry Behaviour (`src/quarry.lua`) is written and passes `luajit tests/milestone1.lua` against a fake turtle. **Nothing has run in Minecraft yet.**

## Setup

1. **Computers:** one server computer with a modem, and turtles with a pickaxe and a modem (ender modems for any real distance). Copy every file in `src/` to each of them.
2. **Bay:** pick a spot and place four different concrete blocks under, behind, left of and right of it. Leave the front and top open. The default colours are in `config.lua`; "left" and "right" are as seen by a turtle looking out of the front.
3. **Chests:** an output chest and a fuel chest, each with the block above it left free.
4. **Config:** on the server, edit `config.lua`: the Bay's coordinates and the direction its front faces, the two chests, and `travelY`.
5. Reboot the server, then type `quarry x1 y1 z1 x2 y2 z2 4`.
6. Place 4 turtles in the Bay, one at a time, each with a few coal. Each leaves once it has checked the Bay. `status` shows their progress.

GPS is optional. Without it, coordinates only need to agree with each other, with x increasing east and z increasing south.

## Rules to know

- A turtle only digs inside its Slice. Everywhere else it moves through air, so the space from the Volume, Bay and chests up to `travelY`, and everything at `travelY`, must be clear. In practice: quarry from the surface down.
- Peripherals (chests, computers, turtles) and names matching `protected` are left in place and reported.
- A turtle that reports itself lost: put it back in the Bay and it carries on with its Slice.
- Without GPS, only move a turtle by putting it in the Bay. Placed anywhere else, it believes it is where it was before and could dig outside its Volume.
- `cancel` does not stop turtles that are already working.
- **No security.** Anyone in modem range can control the turtles. Use test worlds only.

## Writing the Behaviour

The contract is at the top of `src/quarry.lua`.
