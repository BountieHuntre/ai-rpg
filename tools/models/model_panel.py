"""The AI RPG panel for a character or creature model in Blender (the 3D
view's sidebar, N, "AI RPG" tab): its shape numbers as sliders, Rebuild
(builds it again in this window from the build scripts with the sliders'
numbers and exports its .glb for the game), Save Numbers (writes them to the
script's JSON: races.json, species.json, birds.json) and Reset.

Opened by the game's `editmodel <name>` (the Developer tab's Edit Model in
Blender), or by hand:
  blender tools/models/human/orc.blend --python tools/models/model_panel.py -- orc

The build scripts are read again on each Rebuild, so changes to them count
without restarting Blender. Each export starts Godot importing the new .glb in
the background; a running game shows it after Reload Game.
"""
import importlib
import json
import os
import re
import sys
import time

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
# Godot's console build, run after each export to import the new .glb, so the
# game (Reload Game) shows it without the Godot editor being focused first.
GODOT = r"D:\Godot_v4.6\Godot_v4.6-stable_win64_console.exe"
sys.path.insert(0, os.path.join(HERE, "human"))
sys.path.insert(0, os.path.join(HERE, "beasts"))
import build_human as bh  # noqa: E402
import build_beasts as bb  # noqa: E402

PREFIX = "shape_"
# Slider ranges, by how a number is used: scales about 1, sizes in yards.
RANGES = {"default": (0.1, 3.0)}


def _reload():
	"""The build scripts as they are on disk now."""
	global bh, bb
	bh = importlib.reload(bh)
	bb = importlib.reload(bb)


def model_name():
	return bpy.context.scene.get("ai_rpg_model", "")


def table_of(name):
	"""(the JSON file, its table) holding a model's numbers, or (None, None)."""
	if name in bh.RACES:
		return os.path.join(HERE, "human", "races.json"), bh.RACES
	if name in bb.SPECIES:
		return os.path.join(HERE, "beasts", "species.json"), bb.SPECIES
	if name in bb.BIRDS:
		return os.path.join(HERE, "beasts", "birds.json"), bb.BIRDS
	return None, None


def is_race(name):
	return name in bh.RACES


def _numbers(entry):
	"""An entry's numbers as flat (name, value) pairs: a pair of numbers
	(a bird's neck) becomes name_0 and name_1."""
	out = []
	for key, value in entry.items():
		if isinstance(value, bool) or key == "note":
			continue
		if isinstance(value, (int, float)):
			out.append((key, float(value)))
		elif isinstance(value, list) and value and all(isinstance(v, (int, float)) and not isinstance(v, bool) for v in value):
			for i, v in enumerate(value):
				out.append(("%s_%d" % (key, i), float(v)))
	return out


def load_sliders(name, entry=None):
	"""Puts a model's numbers on the scene as sliders: from its JSON, or from
	`entry` (the numbers a Rebuild used, so a build that resets the scene
	keeps them)."""
	scene = bpy.context.scene
	for key in list(scene.keys()):
		if key.startswith(PREFIX):
			del scene[key]
	_, table = table_of(name)
	if table is None:
		return
	for key, value in _numbers(entry if entry is not None else table[name]):
		prop = PREFIX + key
		scene[prop] = value
		low, high = RANGES["default"]
		scene.id_properties_ui(prop).update(min=0.0, max=10.0, soft_min=min(low, value), soft_max=max(high, value), step=1, precision=3)


def shape_from_sliders(name):
	"""The model's entry with the sliders' numbers in it."""
	_, table = table_of(name)
	entry = json.loads(json.dumps(table[name]))
	scene = bpy.context.scene
	for key, value in list(entry.items()):
		if isinstance(value, bool) or key == "note":
			continue
		if isinstance(value, (int, float)) and PREFIX + key in scene:
			entry[key] = float(scene[PREFIX + key])
		elif isinstance(value, list):
			for i in range(len(value)):
				prop = "%s%s_%d" % (PREFIX, key, i)
				if prop in scene:
					value[i] = float(scene[prop])
	return entry


def dump_table(table):
	"""JSON as the tables are written: tabs, short lists on one line."""
	text = json.dumps(table, indent="\t")
	return re.sub(r"\[\s+([^\[\]{}]*?)\s+\]", lambda m: "[" + re.sub(r"\s*\n\s*", " ", m.group(1)) + "]", text) + "\n"


def import_in_godot():
	"""Starts Godot importing the exported models in the background (a few
	seconds); a running game shows them after Reload Game."""
	import subprocess
	if bpy.app.background or not os.path.exists(GODOT):
		return
	subprocess.Popen([GODOT, "--headless", "--path", ROOT, "--import"], stdout=subprocess.DEVNULL,
					 stderr=subprocess.DEVNULL, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))


def build(name, shape=None):
	_reload()
	if is_race(name):
		bh.build_one(name, shape)
	else:
		bb.build_one(name, shape)
	if not bpy.app.background:
		show_gear(False)
		import_in_godot()


class AIRPG_OT_rebuild(bpy.types.Operator):
	"""Build the model again with the sliders' numbers and export it for the game"""
	bl_idname = "ai_rpg.rebuild"
	bl_label = "Rebuild and Export"

	def execute(self, context):
		name = model_name()
		started = time.time()
		_, table = table_of(name)
		shape = shape_from_sliders(name) if table is not None else None
		# A hand-made model's meshes here are the ones being shaped: kept
		# first, so the rebuild loads them rather than the last saved ones.
		if is_hand_made(name):
			if context.object and context.object.mode != "OBJECT":
				bpy.ops.object.mode_set(mode="OBJECT")
			bh.save_meshes(bh.hand_file(name), body_meshes())
		build(name, shape)
		context.scene["ai_rpg_model"] = name
		if shape is not None:
			load_sliders(name, shape)
		self.report({"INFO"}, "Rebuilt %s in %.1f s (Save Numbers keeps them)" % (name, time.time() - started))
		return {"FINISHED"}


class AIRPG_OT_save_numbers(bpy.types.Operator):
	"""Write the sliders' numbers to the build script's JSON, so every build uses them"""
	bl_idname = "ai_rpg.save_numbers"
	bl_label = "Save Numbers"

	def execute(self, context):
		name = model_name()
		path, table = table_of(name)
		if table is None:
			self.report({"WARNING"}, "%s has no numbers of its own" % name)
			return {"CANCELLED"}
		with open(path, encoding="utf-8") as f:
			on_disk = json.load(f)
		on_disk[name] = shape_from_sliders(name)
		with open(path, "w", encoding="utf-8", newline="\n") as f:
			f.write(dump_table(on_disk))
		_reload()
		self.report({"INFO"}, "Saved %s's numbers to %s" % (name, os.path.basename(path)))
		return {"FINISHED"}


class AIRPG_OT_reset_numbers(bpy.types.Operator):
	"""Put the sliders back to the numbers saved in the JSON"""
	bl_idname = "ai_rpg.reset_numbers"
	bl_label = "Reset"

	def execute(self, context):
		_reload()
		load_sliders(model_name())
		return {"FINISHED"}


# ---------------------------------------------------------------- hand-made

def is_hand_made(name):
	return name in bh.hand_made()


def body_meshes():
	"""The scene's mesh objects that are the model's own (not shared gear)."""
	return [o for o in bpy.context.scene.objects if o.type == "MESH" and not bh.is_gear(o.name)]


def armature():
	return next((o for o in bpy.context.scene.objects if o.type == "ARMATURE"), None)


class AIRPG_OT_make_hand_made(bpy.types.Operator):
	"""Shape this model by hand from now on: its meshes are kept in art/models/<name>.blend and builds load them onto the rig instead of building them"""
	bl_idname = "ai_rpg.make_hand_made"
	bl_label = "Make Hand-made"

	def execute(self, context):
		name = model_name()
		bh.save_meshes(bh.hand_file(name), body_meshes())
		bh.set_hand_made(name, True)
		self.report({"INFO"}, "%s is hand-made: art/models/%s.blend. Edit the meshes here, then Save Mesh." % (name, name))
		return {"FINISHED"}


class AIRPG_OT_save_mesh(bpy.types.Operator):
	"""Keep the meshes as they are now in art/models/<name>.blend and export the model for the game"""
	bl_idname = "ai_rpg.save_mesh"
	bl_label = "Save Mesh and Export"

	def execute(self, context):
		name = model_name()
		if context.object and context.object.mode != "OBJECT":
			bpy.ops.object.mode_set(mode="OBJECT")
		problems = check_problems()
		bh.save_meshes(bh.hand_file(name), body_meshes())
		bh.export(name, os.path.join(HERE, "human" if is_race(name) else "beasts"))
		import_in_godot()
		context.scene["ai_rpg_model"] = name
		if problems:
			self.report({"WARNING"}, "Saved, with %d problem(s): Check lists them" % len(problems))
		else:
			self.report({"INFO"}, "Saved and exported %s" % name)
		return {"FINISHED"}


class AIRPG_OT_back_to_built(bpy.types.Operator):
	"""Build this model from code again (its art/models file is kept, and Make Hand-made takes it back up)"""
	bl_idname = "ai_rpg.back_to_built"
	bl_label = "Back to Built"

	def execute(self, context):
		name = model_name()
		bh.set_hand_made(name, False)
		build(name)
		context.scene["ai_rpg_model"] = name
		load_sliders(name)
		self.report({"INFO"}, "%s is built from code again" % name)
		return {"FINISHED"}


def _slot_items(_self, _context):
	return [(str(i), slot, "Colour slot %d" % i) for i, slot in enumerate(bh.SLOT_NAMES)]


class AIRPG_OT_paint_slot(bpy.types.Operator):
	"""Give the selected faces a colour slot (what the game colours them by: skin, chest, blade...) and a shade"""
	bl_idname = "ai_rpg.paint_slot"
	bl_label = "Paint Slot"
	bl_options = {"REGISTER", "UNDO"}

	slot: bpy.props.EnumProperty(name="Slot", items=_slot_items)
	shade: bpy.props.FloatProperty(name="Shade", default=0.5, min=0.0, max=1.0,
		description="Brightness: 0.5 is the slot's colour, lower darker, higher lighter")

	def execute(self, context):
		import bmesh
		u = (int(self.slot) + 0.5) / bh.SLOT_COUNT
		count = 0
		for obj in context.objects_in_mode or []:
			if obj.type != "MESH":
				continue
			bm = bmesh.from_edit_mesh(obj.data)
			layer = bm.loops.layers.uv.get("UVMap") or bm.loops.layers.uv.new("UVMap")
			for face in bm.faces:
				if face.select:
					for loop in face.loops:
						loop[layer].uv = (u, self.shade)
					count += 1
			bmesh.update_edit_mesh(obj.data)
		self.report({"INFO"}, "%d faces painted %s" % (count, bh.SLOT_NAMES[int(self.slot)]))
		return {"FINISHED"}


class AIRPG_OT_pattern_uvs(bpy.types.Operator):
	"""Lay the material pattern (weave, mail, planks...) over the selected faces in yards, projected along each face's own axis"""
	bl_idname = "ai_rpg.pattern_uvs"
	bl_label = "Pattern UVs"
	bl_options = {"REGISTER", "UNDO"}

	def execute(self, context):
		import bmesh
		for obj in context.objects_in_mode or []:
			if obj.type != "MESH":
				continue
			bm = bmesh.from_edit_mesh(obj.data)
			layer = bm.loops.layers.uv.get("UVPattern") or bm.loops.layers.uv.new("UVPattern")
			for face in bm.faces:
				if not face.select:
					continue
				n = face.normal
				axis = max(range(3), key=lambda i: abs(n[i]))
				a, b = [i for i in range(3) if i != axis]
				for loop in face.loops:
					co = loop.vert.co
					loop[layer].uv = (co[a], co[b])
			bmesh.update_edit_mesh(obj.data)
		return {"FINISHED"}


def _bone_items(_self, context):
	arm = armature()
	if not arm:
		return [("", "No armature", "")]
	return [(b.name, b.name, "") for b in arm.data.bones]


class AIRPG_OT_weight_to_bone(bpy.types.Operator):
	"""Put the selected vertices wholly on one bone (every part moves rigidly with its bone)"""
	bl_idname = "ai_rpg.weight_to_bone"
	bl_label = "Weight to Bone"
	bl_options = {"REGISTER", "UNDO"}

	bone: bpy.props.EnumProperty(name="Bone", items=_bone_items)

	def execute(self, context):
		obj = context.object
		if not obj or obj.type != "MESH":
			return {"CANCELLED"}
		bpy.ops.object.mode_set(mode="OBJECT")
		chosen = [v.index for v in obj.data.vertices if v.select]
		for group in obj.vertex_groups:
			group.remove(chosen)
		group = obj.vertex_groups.get(self.bone) or obj.vertex_groups.new(name=self.bone)
		group.add(chosen, 1.0, "REPLACE")
		bpy.ops.object.mode_set(mode="EDIT")
		self.report({"INFO"}, "%d vertices on %s" % (len(chosen), self.bone))
		return {"FINISHED"}

	def invoke(self, context, event):
		return context.window_manager.invoke_props_dialog(self)


# Names the game shows and hides parts by (HumanoidModel): a hand-made part
# named otherwise is never shown.
PART_PREFIXES = ("Body", "Head", "Ears", "Hair", "Beard", "Mane", "Feature", "Marks", "Species_")


def check_problems():
	"""What would go wrong in the game with the model's own meshes."""
	import bmesh
	problems = []
	arm = armature()
	bones = {b.name for b in arm.data.bones} if arm else set()
	for obj in body_meshes():
		if is_race(model_name()) and not obj.name.startswith(PART_PREFIXES):
			problems.append("%s: not a part name the game knows (%s...)" % (obj.name, ", ".join(PART_PREFIXES)))
		mesh = obj.data
		names = {g.index: g.name for g in obj.vertex_groups}
		loose = [v.index for v in mesh.vertices if not any(g.weight > 0 and names.get(g.group) in bones for g in v.groups)]
		if loose:
			problems.append("%s: %d vertices on no bone (Weight to Bone)" % (obj.name, len(loose)))
		uv = mesh.uv_layers.get("UVMap")
		if not uv:
			problems.append("%s: no UVMap (Paint Slot)" % obj.name)
		else:
			bad = sum(1 for d in uv.data if not 0 <= int(d.uv[0] * bh.SLOT_COUNT) < len(bh.SLOT_NAMES))
			if bad:
				problems.append("%s: %d face corners outside the colour slots (Paint Slot)" % (obj.name, bad))
		if not mesh.uv_layers.get("UVPattern"):
			problems.append("%s: no UVPattern (Pattern UVs)" % obj.name)
		bm = bmesh.new()
		bm.from_mesh(mesh)
		open_edges = sum(1 for e in bm.edges if len(e.link_faces) != 2)
		bm.free()
		if open_edges:
			problems.append("%s: not one closed solid (%d open or shared edges)" % (obj.name, open_edges))
	return problems


class AIRPG_OT_check(bpy.types.Operator):
	"""Check the model's meshes: names the game knows, every vertex on a bone, colour slots, pattern UVs, closed solids"""
	bl_idname = "ai_rpg.check"
	bl_label = "Check"

	def execute(self, context):
		problems = check_problems()
		context.scene["ai_rpg_problems"] = "\n".join(problems)
		if problems:
			for line in problems:
				print("Check:", line)
			self.report({"WARNING"}, "%d problem(s) (listed in the panel)" % len(problems))
		else:
			self.report({"INFO"}, "No problems")
		return {"FINISHED"}


def slot_colors():
	"""A colour per slot for the viewport preview, spread round the wheel."""
	import colorsys
	out = []
	for i in range(bh.SLOT_COUNT):
		r, g, b = colorsys.hsv_to_rgb((i * 0.381966) % 1.0, 0.65, 0.9)
		out.append((r, g, b, 1.0))
	return out


class AIRPG_OT_show_slots(bpy.types.Operator):
	"""Colour the model by its slots in the viewport (Material Preview), or back to plain"""
	bl_idname = "ai_rpg.show_slots"
	bl_label = "Show Slots"

	def execute(self, context):
		material = bpy.data.materials.get("Character")
		if not material:
			return {"CANCELLED"}
		material.use_nodes = True
		tree = material.node_tree
		showing = "SlotRamp" in tree.nodes
		tree.nodes.clear()
		out = tree.nodes.new("ShaderNodeOutputMaterial")
		shader = tree.nodes.new("ShaderNodeBsdfDiffuse")
		tree.links.new(shader.outputs[0], out.inputs[0])
		if not showing:
			uv = tree.nodes.new("ShaderNodeUVMap")
			uv.uv_map = "UVMap"
			split = tree.nodes.new("ShaderNodeSeparateXYZ")
			ramp = tree.nodes.new("ShaderNodeValToRGB")
			ramp.name = "SlotRamp"
			ramp.color_ramp.interpolation = "CONSTANT"
			colors = slot_colors()
			elements = ramp.color_ramp.elements
			elements[0].position = 0.0
			elements[0].color = colors[0]
			elements[1].position = 1.0 / bh.SLOT_COUNT
			elements[1].color = colors[1]
			for i in range(2, bh.SLOT_COUNT):
				e = elements.new(i / bh.SLOT_COUNT)
				e.color = colors[i]
			tree.links.new(uv.outputs[0], split.inputs[0])
			tree.links.new(split.outputs[0], ramp.inputs[0])
			tree.links.new(ramp.outputs[0], shader.inputs[0])
		return {"FINISHED"}


def selected_gear():
	return [o for o in bpy.context.selected_objects if o.type == "MESH" and bh.is_gear(o.name)]


class AIRPG_OT_save_gear(bpy.types.Operator):
	"""Keep the selected gear parts (Main_..., Shield_..., Helm_...) as hand-made: art/models/gear/<Part>.blend, worn by every race in its proportions. Shape gear on the Human"""
	bl_idname = "ai_rpg.save_gear"
	bl_label = "Save Selected Gear"

	@classmethod
	def poll(cls, context):
		return model_name() == "human"

	def execute(self, context):
		if context.object and context.object.mode != "OBJECT":
			bpy.ops.object.mode_set(mode="OBJECT")
		parts = selected_gear()
		if not parts:
			self.report({"WARNING"}, "Select gear parts (Main_..., Off_..., Shield_..., Ranged_..., Helm_..., Shoulders_..., Cloak)")
			return {"CANCELLED"}
		for obj in parts:
			bh.save_meshes(bh.gear_file(obj.name), [obj])
		bh.export("human", os.path.join(HERE, "human"))
		import_in_godot()
		self.report({"INFO"}, "Saved %s; rebuild the other races to put it on them" % ", ".join(o.name for o in parts))
		return {"FINISHED"}


class AIRPG_OT_gear_back_to_built(bpy.types.Operator):
	"""Build the selected gear parts from code again (their hand-made files are removed)"""
	bl_idname = "ai_rpg.gear_back_to_built"
	bl_label = "Selected Gear Back to Built"

	@classmethod
	def poll(cls, context):
		return model_name() == "human"

	def execute(self, context):
		names = [o.name for o in selected_gear()]
		for name in names:
			path = bh.gear_file(name)
			if os.path.exists(path):
				os.remove(path)
		build("human")
		context.scene["ai_rpg_model"] = "human"
		load_sliders("human")
		self.report({"INFO"}, "%s built from code again" % ", ".join(names))
		return {"FINISHED"}


class AIRPG_OT_rebuild_races(bpy.types.Operator):
	"""Rebuild and export every race and humanoid creature (after changing gear); takes a few minutes"""
	bl_idname = "ai_rpg.rebuild_races"
	bl_label = "Rebuild All Races"

	def execute(self, context):
		name = model_name()
		started = time.time()
		_reload()
		for race in bh.RACES:
			bh.build_one(race)
		# Back to the model this window is for.
		build(name)
		context.scene["ai_rpg_model"] = name
		load_sliders(name)
		self.report({"INFO"}, "Rebuilt %d races in %.0f s" % (len(bh.RACES), time.time() - started))
		return {"FINISHED"}


class AIRPG_PT_model(bpy.types.Panel):
	bl_label = "Model"
	bl_space_type = "VIEW_3D"
	bl_region_type = "UI"
	bl_category = "AI RPG"

	def draw(self, context):
		layout = self.layout
		scene = context.scene
		name = model_name()
		layout.label(text=name or "No model")
		if not name:
			return
		_, table = table_of(name)
		if table is not None:
			note = table[name].get("note", "")
			if note:
				box = layout.box()
				for line in _wrap(note, 40):
					box.label(text=line)
			col = layout.column(align=True)
			for key in sorted(k for k in scene.keys() if k.startswith(PREFIX)):
				col.prop(scene, '["%s"]' % key, text=key[len(PREFIX):].replace("_", " ").title())
			row = layout.row(align=True)
			row.operator("ai_rpg.save_numbers")
			row.operator("ai_rpg.reset_numbers")
		else:
			layout.label(text="No shape numbers (built on the wolf's).")
		layout.operator("ai_rpg.rebuild", icon="FILE_REFRESH")
		layout.operator("ai_rpg.toggle_gear", text="Hide Gear" if scene.get("ai_rpg_gear_shown", False) else "Show Gear",
						icon="HIDE_OFF" if scene.get("ai_rpg_gear_shown", False) else "HIDE_ON")

		layout.separator()
		box = layout.box()
		if is_hand_made(name):
			box.label(text="Hand-made: art/models/%s.blend" % name, icon="SCULPTMODE_HLT")
			if table is not None:
				box.label(text="Sliders move the bones only.", icon="INFO")
			box.operator("ai_rpg.save_mesh", icon="FILE_TICK")
			col = box.column(align=True)
			col.operator("ai_rpg.paint_slot", icon="BRUSH_DATA")
			col.operator("ai_rpg.pattern_uvs", icon="UV")
			col.operator("ai_rpg.weight_to_bone", icon="BONE_DATA")
			row = box.row(align=True)
			row.operator("ai_rpg.show_slots", icon="COLOR")
			row.operator("ai_rpg.check", icon="CHECKMARK")
			problems = scene.get("ai_rpg_problems", "")
			for line in problems.split("\n")[:8] if problems else []:
				box.label(text=line, icon="ERROR")
			box.operator("ai_rpg.back_to_built", icon="LOOP_BACK")
		else:
			box.label(text="Built from code.")
			box.operator("ai_rpg.make_hand_made", icon="SCULPTMODE_HLT")

		if is_race(name):
			box = layout.box()
			box.label(text="Gear (shaped on the Human)")
			hand = bh.hand_gear_names()
			if hand:
				box.label(text="Hand-made: " + ", ".join(hand))
			box.operator("ai_rpg.save_gear", icon="FILE_TICK")
			box.operator("ai_rpg.gear_back_to_built", icon="LOOP_BACK")
			box.operator("ai_rpg.rebuild_races", icon="FILE_REFRESH")


def _wrap(text, width):
	lines, line = [], ""
	for word in text.split():
		if len(line) + len(word) + 1 > width and line:
			lines.append(line)
			line = word
		else:
			line = (line + " " + word).strip()
	if line:
		lines.append(line)
	return lines


def show_gear(on):
	"""Shows or hides the shared gear in the viewport (exports keep it all),
	so the model's own body is what's in view."""
	for obj in bpy.context.scene.objects:
		if obj.type == "MESH" and bh.is_gear(obj.name):
			obj.hide_set(not on)
	bpy.context.scene["ai_rpg_gear_shown"] = on


class AIRPG_OT_toggle_gear(bpy.types.Operator):
	"""Show or hide the weapons, shields, helms, shoulders and cloak in the viewport"""
	bl_idname = "ai_rpg.toggle_gear"
	bl_label = "Show Gear"

	def execute(self, context):
		show_gear(not context.scene.get("ai_rpg_gear_shown", False))
		return {"FINISHED"}


CLASSES = (AIRPG_OT_toggle_gear, AIRPG_OT_rebuild, AIRPG_OT_save_numbers, AIRPG_OT_reset_numbers, AIRPG_OT_make_hand_made, AIRPG_OT_save_mesh,
		   AIRPG_OT_back_to_built, AIRPG_OT_paint_slot, AIRPG_OT_pattern_uvs, AIRPG_OT_weight_to_bone, AIRPG_OT_check,
		   AIRPG_OT_show_slots, AIRPG_OT_save_gear, AIRPG_OT_gear_back_to_built, AIRPG_OT_rebuild_races, AIRPG_PT_model)


def register():
	for cls in CLASSES:
		try:
			bpy.utils.unregister_class(cls)
		except RuntimeError:
			pass
		bpy.utils.register_class(cls)


def _start():
	"""Which model this is (after `--`, else the open file's name); builds it
	when there's no file for it yet, and loads its sliders."""
	args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	name = args[0] if args else os.path.splitext(os.path.basename(bpy.data.filepath))[0]
	bpy.context.scene["ai_rpg_model"] = name
	if not bpy.data.filepath and (is_race(name) or name in bb.all_species()):
		build(name)
		bpy.context.scene["ai_rpg_model"] = name
	load_sliders(name)
	show_gear(False)
	return None


register()
# After the file has loaded (the timer runs once the window is up).
bpy.app.timers.register(_start, first_interval=0.1)
