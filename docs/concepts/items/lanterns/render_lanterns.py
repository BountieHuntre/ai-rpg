"""Concept render: four lantern shapes for the Lanternbearer, built with the
game's prop builder (build_human.Prop), beside the orb, tome and stein."""
import math, sys, importlib.util
import bpy
from mathutils import Vector

spec = importlib.util.spec_from_file_location("bh", "C:/ai-rpg/tools/models/human/build_human.py")
bh = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bh)
Builder, Prop = bh.Builder, bh.Prop
OUT = sys.argv[sys.argv.index("--") + 1]

# Prop space: Y up out of the fist (the bail is in the hand), the lantern
# hanging below it.
def ring(p, y, r, slot, sides=10, thick=0.006):
	# a flat hoop round Y
	pts = []
	for k in range(sides):
		a = math.tau * k / sides
		pts.append(Vector((math.cos(a) * r, 0, math.sin(a) * r)))
	for k in range(sides):
		a, b = pts[k], pts[(k + 1) % sides]
		p.b.tube(p.g + a + Vector((0, y, 0)), p.g + b + Vector((0, y, 0)), thick, thick, p.bone, slot, sides=4)

def bail(p, y0, top, half, slot="trim"):
	# an arched handle from (y0, -half) over top to (y0, half)
	steps = 6
	prev = None
	for i in range(steps + 1):
		t = i / steps
		a = math.pi * t
		pt = p.g + Vector((0, y0 + (top - y0) * math.sin(a), -half * math.cos(a)))
		if prev is not None:
			p.b.tube(prev, pt, 0.007, 0.007, p.bone, slot, sides=4)
		prev = pt

def flame(p, y):
	p.ball(y, 0.018, "gem", long=1.6)

def tin(p):
	# A tin lantern on a short chain: a ring, two links, a cone cap, a glass
	# drum with four tin ribs, a base.
	ring(p, 0.0, 0.02, "trim", sides=8, thick=0.005)
	p.tube(-0.035, -0.015, 0.008, 0.008, "trim", sides=4)
	p.tube(-0.06, -0.04, 0.008, 0.008, "trim", sides=4)
	p.tube(-0.12, -0.065, 0.055, 0.012, "trim", sides=8)
	p.tube(-0.27, -0.12, 0.048, 0.048, "blade", sides=8)
	for k in range(4):
		a = math.tau * k / 4 + math.pi / 8
		d = Vector((math.cos(a), 0, math.sin(a))) * 0.05
		p.b.tube(p.at(-0.275) + d, p.at(-0.118) + d, 0.007, 0.007, p.bone, "trim", sides=4)
	p.tube(-0.295, -0.27, 0.06, 0.056, "trim", sides=8)
	flame(p, -0.2)

def shrine(p):
	# A caged shrine lamp: a square glass box in a gilt cage under a peaked
	# roof with a finial, on a stepped base, hung from a bail.
	bail(p, -0.07, 0.02, 0.05, "emblem")
	p.box(-0.085, 0, (0.03, 0.03, 0.03), "emblem")
	p.box(-0.115, 0, (0.13, 0.03, 0.13), "emblem", top=(0.35, 0.35))
	p.box(-0.21, 0, (0.08, 0.16, 0.08), "blade")
	for x in (-1, 1):
		for z in (-1, 1):
			p.box(-0.21, z * 0.045, (0.012, 0.18, 0.012), "emblem", x=x * 0.045)
	for y in (-0.15, -0.21, -0.27):
		p.box(y, 0, (0.1, 0.008, 0.1), "emblem")
	p.box(-0.305, 0, (0.12, 0.03, 0.12), "emblem")
	p.box(-0.33, 0, (0.08, 0.02, 0.08), "trim")
	flame(p, -0.21)

def horn(p):
	# A horned hand-lamp: a six-sided lantern of horn panes (amber) between
	# dark iron frames, a pierced dome with a ring on top.
	ring(p, 0.0, 0.022, "trim", sides=8)
	p.tube(-0.03, -0.012, 0.01, 0.01, "trim", sides=6)
	p.b.loft([(p.at(-0.03), 0.012, 0.012, p.bone), (p.at(-0.07), 0.045, 0.045, p.bone), (p.at(-0.1), 0.06, 0.06, p.bone)],
			 ["trim", "trim"], sides=6)
	p.tube(-0.25, -0.1, 0.052, 0.052, "blade", sides=6, shade=0.8)
	for k in range(6):
		a = math.tau * k / 6 + math.pi / 6
		d = Vector((math.cos(a), 0, math.sin(a))) * 0.056
		p.b.tube(p.at(-0.255) + d, p.at(-0.098) + d, 0.008, 0.008, p.bone, "trim", sides=4)
	p.tube(-0.18, -0.17, 0.058, 0.058, "trim", sides=6)
	p.tube(-0.28, -0.25, 0.064, 0.05, "trim", sides=6)
	p.tube(-0.3, -0.28, 0.03, 0.03, "trim", sides=6)
	flame(p, -0.19)

def storm(p):
	# A hooded storm lantern: a glass globe in a wire guard between a hood
	# with a chimney and a fuel tank, a wire bail over the top.
	bail(p, -0.07, 0.03, 0.065, "trim")
	p.tube(-0.075, -0.05, 0.018, 0.015, "trim", sides=6)
	p.b.loft([(p.at(-0.075), 0.02, 0.02, p.bone), (p.at(-0.095), 0.07, 0.07, p.bone), (p.at(-0.11), 0.07, 0.07, p.bone)],
			 ["handle", "handle"], sides=10)
	p.ball(-0.19, 0.075, "blade", sides=10, long=1.0)
	for k in range(4):
		a = math.tau * k / 4
		d = Vector((math.cos(a), 0, math.sin(a)))
		p.b.tube(p.at(-0.11) + d * 0.06, p.at(-0.19) + d * 0.082, 0.005, 0.005, p.bone, "trim", sides=4)
		p.b.tube(p.at(-0.19) + d * 0.082, p.at(-0.27) + d * 0.06, 0.005, 0.005, p.bone, "trim", sides=4)
	p.tube(-0.32, -0.27, 0.07, 0.072, "handle", sides=10)
	p.tube(-0.33, -0.32, 0.065, 0.065, "trim", sides=10)
	flame(p, -0.2)

COLORS = {
	"trim": (0.16, 0.16, 0.18), "emblem": (0.75, 0.55, 0.2), "handle": (0.25, 0.35, 0.3),
	"strap": (0.35, 0.22, 0.12), "blade": (1.0, 0.6, 0.18), "gem": (1.0, 0.85, 0.5), "glass_off": (0.4, 0.45, 0.6),
}
GLOW = {"blade": 1.6, "gem": 6.0}

def material(slot):
	m = bpy.data.materials.get("m_" + slot) or bpy.data.materials.new("m_" + slot)
	m.use_nodes = True
	bsdf = m.node_tree.nodes["Principled BSDF"]
	c = COLORS.get(slot, (0.5, 0.5, 0.5))
	bsdf.inputs["Base Color"].default_value = (*c, 1)
	bsdf.inputs["Roughness"].default_value = 0.6
	bsdf.inputs["Metallic"].default_value = 0.5 if slot in ("trim", "emblem") else 0.0
	if slot in GLOW:
		bsdf.inputs["Emission Color"].default_value = (*c, 1)
		bsdf.inputs["Emission Strength"].default_value = GLOW[slot]
	return m

def to_object(b, name, at, yaw=0.0, plain=False):
	slots = [bh.SLOT_NAMES[int(u * bh.SLOT_COUNT)] for u, v in b.face_uv]
	if plain:
		slots = ["glass_off" if s in ("blade", "gem") else s for s in slots]
	mesh = bpy.data.meshes.new(name)
	mesh.from_pydata([tuple(v) for v in b.verts], [], b.faces)
	used = sorted(set(slots))
	for s in used:
		mesh.materials.append(material(s))
	for poly, s in zip(mesh.polygons, slots):
		poly.material_index = used.index(s)
		poly.use_smooth = False
	ob = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(ob)
	# Prop Y (up) to Blender Z.
	ob.rotation_euler = (math.pi / 2, 0, math.pi / 2 + yaw)
	ob.location = at
	return ob

bh._clear_scene() if hasattr(bh, "_clear_scene") else None
for ob in list(bpy.data.objects):
	bpy.data.objects.remove(ob)
items = [("Tin lantern", tin), ("Shrine lamp", shrine), ("Horn lantern", horn), ("Storm lantern", storm)]
for row, yaw in enumerate((0.0, math.radians(40))):
	for i, (name, fn) in enumerate(items):
		b = Builder(name)
		fn(Prop(b, (0, 0, 0), "WeaponL"))
		to_object(b, name, (i * 0.34 - 0.5, 0, 0.82 - row * 0.5), yaw)
# The game's held props for scale, as built.
for i, kind in enumerate(["orb", "orb_tome", "orb_stein"]):
	b = bh.weapon("Off_" + kind, (0, 0, 0), "WeaponL", kind)
	ob = to_object(b, kind, (0.85, 0, 0.75 - i * 0.28), math.radians(20), plain=True)

scene = bpy.context.scene
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
	try:
		scene.render.engine = eng
		break
	except Exception:
		pass
scene.render.resolution_x, scene.render.resolution_y = 1600, 1000
world = bpy.data.worlds.new("w"); scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.03, 0.03, 0.04, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"; cam.data.ortho_scale = 1.75
cam.location = (0.12, -3, 0.43 + 3 * math.tan(math.radians(8))); cam.rotation_euler = (math.radians(82), 0, 0)
scene.collection.objects.link(cam); scene.camera = cam
# Glow by the compositor.
scene.use_nodes = True
nt = scene.node_tree
for n in list(nt.nodes):
	nt.nodes.remove(n)
rl = nt.nodes.new("CompositorNodeRLayers")
gl = nt.nodes.new("CompositorNodeGlare")
try:
	gl.glare_type = "FOG_GLOW"
except Exception:
	gl.glare_type = "BLOOM"
gl.threshold = 0.9
gl.size = 7
comp = nt.nodes.new("CompositorNodeComposite")
nt.links.new(rl.outputs["Image"], gl.inputs["Image"])
nt.links.new(gl.outputs["Image"], comp.inputs["Image"])
scene.view_settings.view_transform = "Standard"
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("WROTE", OUT)
