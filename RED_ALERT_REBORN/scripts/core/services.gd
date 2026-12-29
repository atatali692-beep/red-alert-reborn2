class_name Services
extends RefCounted
## Safe runtime lookup for DataRegistry and GameManager autoload nodes.
## Eliminates bare autoload identifiers so scripts compile cleanly in both
## normal gameplay and `godot --headless -s` test execution.


static func data_registry(ctx: Node = null) -> Node:
	if ctx != null and ctx.is_inside_tree():
		var reg: Node = ctx.get_node_or_null("/root/DataRegistry")
		if reg != null:
			return reg
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("DataRegistry")
	return null


static func game_manager(ctx: Node = null) -> Node:
	if ctx != null and ctx.is_inside_tree():
		var gm: Node = ctx.get_node_or_null("/root/GameManager")
		if gm != null:
			return gm
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameManager")
	return null


static func player_faction(ctx: Node = null) -> String:
	var gm: Node = game_manager(ctx)
	if gm != null:
		return str(gm.get("player_faction"))
	return "aegis_alliance"


static func enemy_faction(ctx: Node = null) -> String:
	var gm: Node = game_manager(ctx)
	if gm != null:
		return str(gm.get("enemy_faction"))
	return "iron_pact"
