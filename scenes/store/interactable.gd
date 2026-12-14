class_name Interactable
extends StaticBody3D
## Generic tap-to-use object. Emits a message key and an optional callback.

signal used(by: Player)

@export var message_key := ""
@export var label_key := "" ## shown under the reticle when looked at


func interact(by: Player) -> void:
	if message_key != "":
		EventBus.show_message.emit(message_key)
	used.emit(by)
