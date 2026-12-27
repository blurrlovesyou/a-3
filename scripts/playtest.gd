class_name Playtest
# toggle for playtesting: set SKIP_INTRO to true and the game skips:
#   - the black screen, camera wake-up and monologue (opening.gd)
#    - the login screen, notification and chat (the event manager doesn't start)
# and the trojan.zip + readme icons are already on the desktop
# remember to set it back to false before handing in the game!

const SKIP_INTRO := false

# skipping minigames while playtesting (set both to false before handing in the game!):
#   ENABLE_SKIP_KEY: press SKIP_KEY (F10) while at the computer and the current minigame counts as won
#   AUTO_SKIP_MINIGAMES: every minigame started from the desktop (dino, captcha, clippy...) is won immediately
const ENABLE_SKIP_KEY := true
const SKIP_KEY := KEY_F10
const AUTO_SKIP_MINIGAMES := false
