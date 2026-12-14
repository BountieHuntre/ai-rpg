class_name NameDepthEffect
extends CompositorEffect
## Gives the name labels (Nameplates, drawn in a view of their own at full
## window resolution) the game view's depth, so the world covers them as it
## would anything in it. Two work together: the game camera's notes its view's
## depth picture once everything solid is drawn, and the labels' camera's, whose
## source it is, copies that into the labels' view before they're drawn.

const COPY := preload("res://shaders/name_depth.glsl")

## The game camera's effect, on the labels' camera's; null on the game camera's.
var source: NameDepthEffect
## The camera's near and far, and how many yards further off the world is put,
## so a unit's own head doesn't cut into its name.
var params := PackedFloat32Array([0.05, 1000.0, 0.0, 0.0])

## The game view's depth picture, as last drawn.
var _depth: RID
var _device: RenderingDevice
var _shader: RID
var _sampler: RID
var _pipelines := {}


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_SKY
	access_resolved_depth = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _device:
		# The pipelines go with their shader.
		for rid: RID in [_shader, _sampler]:
			if rid.is_valid():
				_device.free_rid(rid)


func _pipeline(frame: RID) -> RID:
	var format := _device.framebuffer_get_format(frame)
	if not _pipelines.has(format):
		var depth := RDPipelineDepthStencilState.new()
		depth.enable_depth_test = true
		depth.enable_depth_write = true
		depth.depth_compare_operator = RenderingDevice.COMPARE_OP_ALWAYS
		_pipelines[format] = _device.render_pipeline_create(_shader, format, RenderingDevice.INVALID_ID, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES,
			RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(), depth, RDPipelineColorBlendState.new())
	return _pipelines[format]


func _render_callback(_type: int, render_data: RenderData) -> void:
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	if source == null:
		_depth = buffers.get_depth_layer(0)
		return
	if _device == null:
		_device = RenderingServer.get_rendering_device()
		_shader = _device.shader_create_from_spirv(COPY.get_spirv())
		_sampler = _device.sampler_create(RDSamplerState.new())
	# Gone for a frame when the game view's size changes.
	if not source._depth.is_valid() or not _device.texture_is_valid(source._depth):
		return
	var frame := FramebufferCacheRD.get_cache_multipass([buffers.get_depth_layer(0)], [], 1)
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	uniform.binding = 0
	uniform.add_id(_sampler)
	uniform.add_id(source._depth)
	var bytes := params.to_byte_array()
	var list := _device.draw_list_begin(frame)
	_device.draw_list_bind_render_pipeline(list, _pipeline(frame))
	_device.draw_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 0, [uniform]), 0)
	_device.draw_list_set_push_constant(list, bytes, bytes.size())
	_device.draw_list_draw(list, false, 1, 3)
	_device.draw_list_end()
