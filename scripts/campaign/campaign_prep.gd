class_name CampaignPrep
extends RefCounted
## Shared campaign setup. The survival HUDs are hidden in the campaign (HudGate), so silent hunger/thirst
## starvation would be an invisible death — we top up health and stop the drains. We also refill ammo so a
## focused fight never stalls on an empty bag. Touches only public autoload surface; safe no-ops if missing.

static func apply() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var root := tree.root
	var ss := root.get_node_or_null("SurvivalStats")
	if ss:
		if "max_health" in ss: ss.health = ss.max_health
		if "max_hunger" in ss and "hunger" in ss: ss.hunger = ss.max_hunger
		if "hunger_drain" in ss: ss.hunger_drain = 0.0
		if "_alive" in ss: ss._alive = true
	var th := root.get_node_or_null("Thirst")
	if th and "drain" in th:
		th.drain = 0.0
	var inv := root.get_node_or_null("Inventory")
	if inv and inv.has_method("add"):
		inv.add(&"ammo_9mm", 600)
	var ammo := root.get_node_or_null("Ammo")
	if ammo and "magazine" in ammo and ammo.has_method("capacity"):
		ammo.magazine = ammo.capacity()
		if ammo.has_signal("changed"):
			ammo.changed.emit()
