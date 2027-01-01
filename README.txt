Terminal / Wire Quick Playtest Patch (A3)
------------------------------------
Based on user-uploaded a-3(2).zip, not on any later local edits.

Files:
 - scripts/playtest.gd: TEST_BEFORE_WIRE = true, simulates InternetState flags.
 - scripts/desktop.gd: minimally adds a _ready() initialization call and F9 toggle.

Before applying:
 - Create a Git branch or back up original scripts.
 - If teammates edited desktop.gd since a-3(2).zip, MERGE the new _ready()
   block and _input() function manually rather than replacing their file.

In Godot:
 - Set Desktop/TerminalWindow Visible = false in the Inspector.
 - Set Desktop/TerminalWindow Free On Close = false.
 - Press F9 to show/hide the Terminal while sitting at the PC.
 - Type 172.16.40.12 to launch Wire. Finish Wire, then test /kill.
 - If Terminal is visible above Wire, add get_node("../../../../").hide()
   immediately before event_manager.launch(wire_game) in terminal.gd, and
   bring it back in _on_wire_finished() using WindowLayers.raise(window).

When finished:
 - Set Playtest.TEST_BEFORE_WIRE = false.
 - This resets SKIP_INTRO automatically to false.
 - Also turn off any other debug bypass you enabled manually.

Warning: ZIP does NOT contain latest changes made in your local TerminalUI.
Do not overwrite your manually created 2dGame.tscn or terminal.gd.

How to finish the game (for players)
------------------------------------
- Hold right click to zoom in while sitting at the computer (Mac trackpad: two-finger click).
- After Clippy gives you the server IP, the terminal icon appears on the desktop.
- In the terminal type: connect <ip>   (starts the wire game)
- Finish the wire game to get into the primary server, then type: /kill
