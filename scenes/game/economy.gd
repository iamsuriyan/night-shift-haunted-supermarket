class_name Economy
extends RefCounted
## Money is always integer cents. Formatting and currency conversion live here.


static func fmt(cents: int) -> String:
	var sign := "-" if cents < 0 else ""
	cents = absi(cents)
	return "%s$%d.%02d" % [sign, cents / 100, cents % 100]
