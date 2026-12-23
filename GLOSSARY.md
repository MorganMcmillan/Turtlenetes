# Turtlenetes

Coordinates many ComputerCraft turtles working together on one large job.

## Language

**Server**:
The computer that splits work between **Turtles** and tracks their progress.

**Turtle**:
A worker that carries out its **Slice** by itself and reports progress to the **Server**.
_Avoid_: Thin client, virtual turtle, client

**Quarry**:
A job in which **Turtles** dig out an entire **Volume**.

**Volume**:
The box-shaped region of the world that a job covers.
_Avoid_: Box, area, project

**Slice**:
The part of a **Volume** assigned to one **Turtle**.
_Avoid_: Sub-box, subvolume

**Behaviour**:
The order of places a **Turtle** visits in its **Slice**, and what it does at each. A **Quarry** is one Behaviour.
_Avoid_: Script, routine

**Bay**:
A known placement location, marked out by blocks, where a **Turtle** can confirm its position without GPS.
_Avoid_: Dock, home, placement location
