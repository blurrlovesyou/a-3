class_name MessageLogs
extends RefCounted
# the old chats in the messaging app (just worldbuilding, you can't reply to them) 
# edit the text below to change w/ format:
#
#   @chat name | status under the name | #colour       starts a new chat
#   @day 02/03/2027                                    a new day (draws a line)
#   21:14 | them | text                                something THEY said
#   21:15 | you | text                                 something YOU said
#    | sys | text                                      a grey system line (leave the time empty)
#
# the first chat in the list is also the first in the app (the live chat with KnightOTheDark is always on top)

const TEXT := """
@chat Daisy | account no longer exists | #8fc1ff
@day 02/03/2027
21:14 | them | did you see the news today?
21:15 | you | no, what happened?
21:15 | them | they closed the last public forums. all of them.
21:16 | them | the world's getting scarier by the day.
21:18 | you | it's just a rule change, it'll blow over
21:18 | them | maybe.
@day 19/10/2028
08:02 | them | half of my replies are bots now. i can't tell who's real anymore.
08:03 | them | sometimes i check if you're real too. sorry.
08:05 | you | haha. still me, promise
@day 03/06/2029
23:41 | them | i don't know how much longer we can keep texting like this.
23:41 | them | they flag everything now.
23:44 | you | then we'll find another way
23:50 | them | promise to come find me if i disappear
23:52 | you | i promise
@day 14/11/2029
19:30 | you | daisy?
19:33 | you | are you there?
@day 02/02/2030
12:10 | you | it's been months. please just say something
 | sys | Daisy's account no longer exists.

@chat Lucas | last seen 30/08/2028 | #ffd27f
@day 11/01/2027
17:20 | them | my whole team got replaced by a chatbot
17:21 | them | and the chatbot's first customer is also a chatbot
17:22 | you | what
17:22 | them | idk how much longer before they replace me too
@day 25/05/2027
20:05 | them | tried to book a doctor online, spent 40 minutes arguing with an automated bot thing
20:06 | you | did it argue back
20:06 | them | yes
@day 12/04/2028
12:31 | them | they say humans are slowing the net down now, new rules next month
12:33 | you | slowing it down?? we ARE the net
12:34 | them | not according to them
@day 30/08/2028
22:13 | them | all the old sites are all empty, w same comments everywhere
22:14 | them | nobody's posting, nobody's even reading
22:14 | them | im getting so sick of all this slop
22:20 | you | we're still here
22:21 | them | for now

@chat Sam | last seen ??? | #a67fdb
@day 02/03/2027 
23:51 | them | i'm scared
23:51 | them | sophia got fired today
23:52 | them | i don't know how we'll be able to pay our bills
23:56 | you | i can't even pay for heating anymore
@day 16/08/2028
05:31 | them | i can hear them
05:32 | them | they're in our building
05:32 | them | i'm scared
08:43 | you | what happened???
08:47 | you | sam???
10:32 | you | sam r u ok??
@day 02/09/2028 
07:13 | you | sam pls answer
@day 02/01/2029 
09:00 | them | Hey there! Feeling lonely? Try talking to one of our personalised chatbots!
09:00 | them | You'll never be lonely again! 
09:03 | you | sam where were you????
09:04 | you | i've been trying to reach you for months 
09:05 | you | are you with sophia??
@day 03/01/2029
10:00 | them | Hey there! Feeling lonely? Try talking to one of our personalised chatbots!
10:00 | them | You'll never be lonely again!
12:23 | you | why r u talking like this
12:24 | you | please stop you're freaking me out
@day 04/01/2029 
11:00 | them | Hey there! Feeling lonely? Try talking to one of our personalised chatbots!
11:00 | them | You'll never be lonely again!
21:51 | you | please 
21:52 | you | not you as well
@day 05/01/2029
12:00 | them | Hey there! Feeling lonely? Try talking to one of our personalised chatbots!
12:00 | them | You'll never be lonely again!
 | sys | You blocked Sam. They can no longer message you.

@chat HeatingHelper | unknown number | #ff9f5a
@day 08/11/2030
03:12 | them | Hey there! Tired of having no heating? We can help!
03:12 | them | Text me "heating" to get started.
09:40 | you | who is this
09:40 | you | i didn't ask for this
@day 09/11/2030
03:12 | them | Hey there! Tired of having no heating? We can help!
03:12 | them | Text me "heating" to get started.
11:02 | you | stop texting me
@day 10/11/2030
03:12 | them | Hey there! Tired of having no heating? We can help!
03:12 | them | Text me "heating" to get started.
11:15 | you | ?
@day 12/11/2030
03:12 | them | Hey there! Tired of having no heating? We can help!
03:12 | them | Text me "heating" to get started.
 | sys | You blocked HeatingHelper. They can no longer message you.

@chat WellnessBuddy | online | #9be39b
@day 14/02/2031
07:00 | them | Good morning! It's a beautiful day to be productive.
07:00 | them | Remember to hydrate!
07:30 | you | i never signed up for this
@day 15/02/2031
07:00 | them | Good morning! It's a beautiful day to be productive.
07:00 | them | Remember to hydrate!
@day 03/09/2032
07:00 | them | Good morning! It's a beautiful day to be productive.
07:00 | them | Remember to hydrate! Remember to hydrate! Remember to
@day 15/01/2034
07:00 | them | Good morning! It's a beautiful day to be
07:00 | them | Good morning! Good morning! Good

@chat Parcel Service | unknown number | #c9a0ff
@day 21/06/2029
14:02 | them | Your parcel could not be delivered. Reply YES to reschedule.
14:20 | you | i'm not expecting a parcel
14:20 | you | ...yes?
14:20 | them | Thank you! Your parcel is on its way.
@day 22/06/2029
14:02 | them | Your parcel could not be delivered. Reply YES to reschedule.
@day 23/06/2029
14:02 | them | Your parcel could not be delivered. Reply YES to reschedule.
@day 15/01/2034
14:02 | them | Your parcel could not be delivered. Reply YES to reschedule.
"""

const DEFAULT_COLOR := Color(0.6, 0.75, 0.9)


# turns the text above into: [ {name, status, color, lines: [ {kind, time, text} ]} ]
# kind is "day", "them", "you" or "sys"
static func parse(text: String = TEXT) -> Array:
	var chats: Array = []
	var current: Dictionary = {}
	for raw in text.split("\n"):
		var line: String = raw.strip_edges(false, true)       # keep a leading space (empty time)
		if line.strip_edges() == "":
			continue

		if line.begins_with("@chat"):
			var parts := line.substr(5).split("|")
			current = {
				"name": parts[0].strip_edges(),
				"status": parts[1].strip_edges() if parts.size() > 1 else "",
				"color": Color.html(parts[2].strip_edges()) if parts.size() > 2 and Color.html_is_valid(parts[2].strip_edges()) else DEFAULT_COLOR,
				"lines": [],
			}
			chats.append(current)
		elif current.is_empty():
			continue
		elif line.begins_with("@day"):
			current["lines"].append({"kind": "day", "time": "", "text": line.substr(4).strip_edges()})
		else:
			var parts := line.split("|", true, 2)
			if parts.size() < 3:
				push_warning("MessageLogs: can't read this line: " + line)
				continue
			var who := parts[1].strip_edges()
			if who != "them" and who != "you" and who != "sys":
				push_warning("MessageLogs: 'them', 'you' or 'sys' expected, got '%s'" % who)
				continue
			current["lines"].append({"kind": who, "time": parts[0].strip_edges(), "text": parts[2].strip_edges()})
	return chats
