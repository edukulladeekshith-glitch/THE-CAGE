extends PanelContainer

@onready var amount_label: Label = $HBox/AmountLabel


func _ready() -> void:
	GameState.credits_changed.connect(_on_credits_changed)
	_on_credits_changed(GameState.credits)


func _on_credits_changed(new_balance: int) -> void:
	if amount_label:
		amount_label.text = "%d COINS" % new_balance
