# Turtles run their own slice instead of being thin clients

The original design had the server send every move and dig to turtles that held no state. We decided the server only assigns each turtle a slice; the turtle carries it out itself, saves its own progress and reports back. This keeps turtles working through lag and server restarts, lets each one resume after its own reboot, and uses far less network traffic.
