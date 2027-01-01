class_name Playtest
# ALL the testing switches live here. nothing else in the game reads keys for testing.
#
# BEFORE HANDING IN: set HAND_IN := true. that one line turns every switch below off.
#
# dev keys while playtesting (only work when HAND_IN is false):
#   F10  skip the current minigame (counts as won)
#   F6   start daniel's 3d ending instantly
#   F7   play sami's ending report ntsantly

const HAND_IN := false

# start at the desktop as if everything before the wire game is done (intro, chat, clippy, ip found)
const TEST_BEFORE_WIRE := false
const SKIP_INTRO := false

const DEV_KEYS := not HAND_IN
const ENABLE_SKIP_KEY := DEV_KEYS
const SKIP_KEY := KEY_F10
const END_KEY := KEY_F6
const REPORT_KEY := KEY_F7

# every minigame started from the desktop is won immediately
const AUTO_SKIP_MINIGAMES := false and not HAND_IN
