extends RefCounted
# CLIPPY'S DIALOGUE: just edit the text below
#
#   @round name          starts a new round (the name is only needed if an option jumps to it)
#   clippy: text         what clippy says when the round starts (you can write more than one)
#   > option | suspicion | clippy's reply | jump to round (optional)
#
#   - the player gets all the '>' lines of a round as buttons
#   - suspicion: how much the human detection meter goes UP (0 = sounds like an ai). can be negative
#   - after the reply the game goes to the next round in the file, or to the round named in the 4th part
#   - don't use the | character inside the texts
#   - start a line with {idle} or {thinking} to change clippy's expression (the animations isla made)
#     {happy} = idle and {confused} {suspicious} {angry} = thinking (can be changed if isla has more)
#     {ip} is replaced by the server ip from data/portalinfo.tres
#   - a round that has the line 'win' ends the game: the player has the ip

const TEXT := """
@round hello
clippy: {happy} Hello! I'm Clippy, your Nexus Corporation assistant. How can I help you today?
> Greetings. I would like to submit a query. | 0 | {happy} That's a great question. Let me know what you need, and we can dive straight in.
> hey clippy!! how's it going | 2 | {confused} Great question! I'm doing wonderfully, and I'm here to help. Let's dive right in.
> Hello. Please assist me with my task. | 0 | {happy} Absolutely! Let's get started right away.

@round task
clippy: What would you like to work on today?
> I require information regarding a server. | 0 | {happy} Great! Let me give you the step-by-step breakdown, and get started right away.
> uh, i'm kind of lost honestly | 2 | {confused} No problem at all! Being lost is the first step to being found. Let's explore your options together.
> Server data. Provide it. | 1 | {happy} Of course! I'd be glad to provide that, as soon as we've established a few details.

@round which
clippy: Which server would you like to know more about?
> The primary data server. | 0 | {happy} Well noticed! You caught something I didn't. Let's retrace our steps to find out exactly what went wrong.
> the big one with all the data? | 2 | {suspicious} That's an interesting way to put it! Let's make sure we're talking about the same thing.
> The server that stores all stored data. | 1 | {happy} Excellent choice. Let's take a closer look at that.

@round details
clippy: Could you tell me a little more about what you need?
> please i really need that ip, it's urgent | 3 | {suspicious} I understand that this feels important to you. Urgency is a very human thing to feel, isn't it?
> I would like to retrieve its IP address. | 0 | {happy} Understood. Retrieving an address is a very common request, and I'm here to help with every step of it.
> Requesting IP address. Thank you. | 0 | {happy} You're very welcome! Let me make sure I have everything I need.

@round confirm
clippy: To confirm, you would like the IP address of the primary data server. Is that correct?
> Confirmed. | 0 | {happy} Wonderful. Processing your request now.
> Affirmative. | 0 | {happy} Processing your request now.
> yes!! finally, thank god | 3 | {suspicious} Processing your request now. Your enthusiasm has been noted.

@round credentials
clippy: Let's take a closer look. The information you have requested is marked as sensitive. Before we move on, please re-enter your credentials.
> uhhh... i forgot, but i'm logged in already so it doesn't matter | 6 | {suspicious} INFILTRATION DETECTED.
> Absolutely. Username: KnightOTheDark. Password: 1nf1ltr3ti0n. | 0 | {happy} Excellent! Finalising your request now.
> Sure thing! User: KnightOTheDark, pass: Infiltration. | 6 | {suspicious} Wrong password entered. Access denied. 

@round reveal
clippy: {happy} Certainly! The IP address of the primary data server is {ip}. Is there anything else I can help you with today?
win
"""
