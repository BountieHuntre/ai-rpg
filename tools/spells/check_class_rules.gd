extends SceneTree
## Reports what each class of the game's own breaks of the class rules
## (ClassRules: something to train every 2 levels, ranks that get better, a
## usable start, tooltips, role tools by their levels, bots using every
## ability, affordable training). Exits 1 when anything does.
##   <console exe> --headless --path C:/ai-rpg -s res://tools/spells/check_class_rules.gd


func _initialize() -> void:
	await process_frame
	var rules = load("res://scripts/spells/class_rules.gd")
	var designs = load("res://scripts/spells/spell_designs.gd")
	var broken := 0
	for spec: Array in designs.CLASSES:
		var found: PackedStringArray = rules.problems(int(spec[0]))
		print("%s: %s" % [spec[2], "keeps every class rule" if found.is_empty() else "%d problems" % found.size()])
		for line in found:
			print("  " + line)
		broken += found.size()
	quit(1 if broken > 0 else 0)
