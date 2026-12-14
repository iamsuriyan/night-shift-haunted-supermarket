extends Node
## Global signal hub. Systems emit here; rules, audio and UI listen here.
## Keeps gameplay systems decoupled so nights can be authored as data.

signal interacted(target: Node)
signal item_scanned(item_id: String, customer: Node, scan_count: int)
signal item_bagged(item_id: String, customer: Node, scanned: bool)
signal sale_completed(customer: Node, total: int, change_error: int)
signal customer_entered(customer: Node)
signal customer_left(customer: Node)
signal door_opened(door_id: StringName)
signal door_closed(door_id: StringName)
signal monitor_flicker_started
signal monitor_flicker_ended
signal rule_warning(rule_id: String)
signal rule_violated(rule_id: String)
signal flashlight_toggled(on: bool)
signal show_message(text_key: String)
