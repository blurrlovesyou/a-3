class_name InternetState
# shared yes/no: is the player connected to the internet?
# the connect window sets it, the internet explorer reads it.

static var connected := false
static var logged_in := false          # logged in to the company portal (the browser sets it after the captcha)
static var server_ip_found := false      # clippy gave the server ip
