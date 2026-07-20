; Turtle helper functions
; These are put into the turtle library because that's where the functions called over rednet live

(fn turtle.findItem [item-name]
  (for [i 1 16]
    (if (-?> i
             (turtle.getItemDetail)
             (. :name)
             (= item-name))
        (lua "return i")))
  (values false (.. "Item not found: " item-name)))

(fn turtle.selectItem [item-name]
  (-> item-name
      (turtle.findItem)
      (assert)
      (turtle.select)))

(fn turtle.getInventory []
  (fcollect [i 1 16]
    (turtle.getItemDetail i)))

; Prompt utilities

(fn prompt [message]
  (write message)
  (read))

(fn promptInt [message]
  (write message)
  (var int-input (tonumber (read)))
  (while (not int-input)
    (write "\nInput must be a number. Please try again: ")
    (set int-input (tonumber (read))))
  int-input)

; Parse arguments
; Args: server password [x y z]
; If any args are missing, prompt for them

(local serverName (or (. arg 1) (prompt "Enter server name: ")))
(local password (or (. arg 2) (prompt "Enter password: ")))
(local x (or (tonumber (. arg 3)) (promptInt "Enter x: ")))
(local y (or (tonumber (. arg 4)) (promptInt "Enter y: ")))
(local z (or (tonumber (. arg 5)) (promptInt "Enter z: ")))

; Find first available modem
(local modem (peripheral.find :modem))
(when (not modem)
    (error "Modem not found. Please ensure that a modem is attached before running this program."))

(rednet.open (peripheral.getName modem))

; Connect to the server
(local server (rednet.lookup "t8s" serverName))

(when (= server nil)
    (error(.. "Server " serverName " not found. Check if your server is up and has the correct name.")))

; Convenience function for sending data to the server
(fn send [message]
  (rednet.send server message "t8s"))

; Convenience function for receiving data from the server
; Ensures that the sender is the server
(fn receive []
    (var (sender message) (rednet.receive "t8s"))
    (while (not= sender server)
        (set (sender message) (rednet.receive "t8s")))
    message)

; Log in to the server
(send password)
(local message (receive))

(when (not= message "Password accepted")
    (error "Password denied. Check the server for the password."))

; Loop and receive commands from the server
(while true
    (local (_ _ message) (os.pullEvent "rednet_message"))
    (print (unpack message))
    (local method-name (. message 1))
    (case (. turtle method-name)
        method (send [(pcall method (unpack message 2))])
        ; Note: pcall in lua acts like try-catch, returning false as its first return value if the function errors
        _ (send [false (.. "Method " method-name "not found.")])))
