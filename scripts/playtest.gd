class_name Playtest
# one switch for playtesting. set SKIP_INTRO to true and the game skips:
#   - the black screen, camera wake-up and monologue (opening.gd)
#   - the login screen, notification and chat (the event manager doesn't start)
# and the trojan.zip + readme icons are already on the desktop.
# remember to set it back to false before handing in the game!

const SKIP_INTRO := true
