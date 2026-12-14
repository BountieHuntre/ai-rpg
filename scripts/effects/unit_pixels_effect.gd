class_name UnitPixelsEffect
extends CompositorEffect
## The drawing half of UnitPixels: spreads the single screen pixels units were
## drawn by over their blocks into pictures of its own
## (shaders/unit_pixels_gather.glsl), then lays those over the game view with
## their depth (unit_pixels_lay.glsl) and their outlines over that
## (unit_pixels_outline.glsl).

const GATHER := preload("res://shaders/unit_pixels_gather.glsl")
const LAY := preload("res://shaders/unit_pixels_lay.glsl")
const OUTLINE := preload("res://shaders/unit_pixels_outline.glsl")
## Floats a unit takes in the buffer.
const UNIT_FLOATS := 8
## Each unit number's grid comes first in the buffer: four floats each.
const NUMBERS := 128
const OWN := &"unit_pixels"

## Each unit's grid and rectangle (UnitPixels._place).
var units := PackedFloat32Array()
## Each number's grid, NUMBERS of them.
var grids := PackedFloat32Array()
## The camera's near and far, and the lines' strength and step.
var lines := PackedFloat32Array([0.05, 1000.0, 0.0, 0.1])
## The outline's width, strength, softness and shade.
var outline := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

var _device: RenderingDevice
var _gather: RID
var _lay: RID
var _outline: RID
var _sampler: RID
var _buffer: RID
var _pipelines := {}


func _init() -> void:
	# After the sky, so the outline lies over it, and before anything see-through.
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_SKY
	needs_normal_roughness = true
	access_resolved_color = true
	access_resolved_depth = true
	enabled = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _device:
		# The pipelines go with their shaders.
		for rid: RID in [_gather, _lay, _outline, _sampler, _buffer]:
			if rid.is_valid():
				_device.free_rid(rid)


func _make() -> void:
	_device = RenderingServer.get_rendering_device()
	_gather = _device.shader_create_from_spirv(GATHER.get_spirv())
	_lay = _device.shader_create_from_spirv(LAY.get_spirv())
	_outline = _device.shader_create_from_spirv(OUTLINE.get_spirv())
	_sampler = _device.sampler_create(RDSamplerState.new())
	_buffer = _device.storage_buffer_create((NUMBERS * 4 + UnitPixels.MOST * UNIT_FLOATS) * 4)


func _pipeline(shader: RID, frame: RID, blended: bool) -> RID:
	var format := _device.framebuffer_get_format(frame)
	var key := [shader, format]
	if _pipelines.has(key):
		return _pipelines[key]
	var depth := RDPipelineDepthStencilState.new()
	depth.enable_depth_test = true
	depth.enable_depth_write = true
	# Nearer is greater in Godot's depth.
	depth.depth_compare_operator = RenderingDevice.COMPARE_OP_GREATER_OR_EQUAL
	var blend := RDPipelineColorBlendState.new()
	var color := RDPipelineColorBlendStateAttachment.new()
	if blended:
		color.enable_blend = true
		color.src_color_blend_factor = RenderingDevice.BLEND_FACTOR_SRC_ALPHA
		color.dst_color_blend_factor = RenderingDevice.BLEND_FACTOR_ONE_MINUS_SRC_ALPHA
		color.src_alpha_blend_factor = RenderingDevice.BLEND_FACTOR_ZERO
		color.dst_alpha_blend_factor = RenderingDevice.BLEND_FACTOR_ONE
	blend.attachments = [color, RDPipelineColorBlendStateAttachment.new()]
	_pipelines[key] = _device.render_pipeline_create(shader, format, RenderingDevice.INVALID_ID, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES,
		RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(), depth, blend)
	return _pipelines[key]


func _picture(binding: int, texture: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	uniform.binding = binding
	uniform.add_id(_sampler)
	uniform.add_id(texture)
	return uniform


func _render_callback(_type: int, render_data: RenderData) -> void:
	var count := mini(units.size() / UNIT_FLOATS, UnitPixels.MOST)
	if count == 0:
		return
	if _device == null:
		_make()
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null or not buffers.has_texture(&"forward_clustered", &"normal_roughness"):
		return
	var size := buffers.get_internal_size()
	var scene_color := buffers.get_color_layer(0)
	var scene_depth := buffers.get_depth_layer(0)
	var scene_normal := buffers.get_texture(&"forward_clustered", &"normal_roughness")
	if not buffers.has_texture(OWN, &"color"):
		buffers.create_texture(OWN, &"color", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
		buffers.create_texture(OWN, &"cover", RenderingDevice.DATA_FORMAT_R32G32_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
		buffers.create_texture(OWN, &"depth", RenderingDevice.DATA_FORMAT_D32_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var own_color := buffers.get_texture(OWN, &"color")
	var own_depth := buffers.get_texture(OWN, &"depth")
	var own_cover := buffers.get_texture(OWN, &"cover")
	var data := grids.duplicate()
	data.resize(NUMBERS * 4)
	data.append_array(units.slice(0, count * UNIT_FLOATS))
	var bytes := data.to_byte_array()
	_device.buffer_update(_buffer, 0, bytes.size(), bytes)

	var list_uniform := RDUniform.new()
	list_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	list_uniform.binding = 3
	list_uniform.add_id(_buffer)
	var frame := FramebufferCacheRD.get_cache_multipass([own_color, own_cover, own_depth], [], 1)
	var uniforms := UniformSetCacheRD.get_cache(_gather, 0, [_picture(0, scene_color), _picture(1, scene_depth), _picture(2, scene_normal), list_uniform])
	var list := _device.draw_list_begin(frame, RenderingDevice.DRAW_CLEAR_ALL, [Color(0, 0, 0, 0), Color(0, 0, 0, 0)], 0.0)
	var param_bytes := PackedFloat32Array([size.x, size.y, lines[0], 0.0]).to_byte_array()
	_device.draw_list_bind_render_pipeline(list, _pipeline(_gather, frame, false))
	_device.draw_list_bind_uniform_set(list, uniforms, 0)
	_device.draw_list_set_push_constant(list, param_bytes, param_bytes.size())
	_device.draw_list_draw(list, false, count, 6)
	_device.draw_list_end()

	frame = FramebufferCacheRD.get_cache_multipass([scene_color, scene_normal, scene_depth], [], 1)
	uniforms = UniformSetCacheRD.get_cache(_lay, 0, [_picture(0, own_color), _picture(1, own_depth), _picture(2, own_cover), list_uniform])
	param_bytes = (PackedFloat32Array([size.x, size.y]) + lines + PackedFloat32Array([0.0, 0.0])).to_byte_array()
	list = _device.draw_list_begin(frame)
	_device.draw_list_bind_render_pipeline(list, _pipeline(_lay, frame, true))
	_device.draw_list_bind_uniform_set(list, uniforms, 0)
	_device.draw_list_set_push_constant(list, param_bytes, param_bytes.size())
	_device.draw_list_draw(list, false, 1, 3)
	if outline[0] > 0.0 and outline[1] > 0.0:
		param_bytes = (PackedFloat32Array([size.x, size.y]) + outline + PackedFloat32Array([0.0, 0.0])).to_byte_array()
		_device.draw_list_bind_render_pipeline(list, _pipeline(_outline, frame, true))
		_device.draw_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_outline, 0, [_picture(1, own_depth), _picture(2, own_cover), list_uniform]), 0)
		_device.draw_list_set_push_constant(list, param_bytes, param_bytes.size())
		_device.draw_list_draw(list, false, count, 6)
	_device.draw_list_end()
