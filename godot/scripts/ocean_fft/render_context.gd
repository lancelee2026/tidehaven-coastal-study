class_name OceanRenderingContext extends Object
## Adapted from GodotOceanWaves (Copyright (c) 2024 Ethan Truong, MIT License).
## Pinned commit: a171446f8174348895aaafc426576c26261058b9.
## Lightweight wrapper around RenderingDevice with deterministic LIFO RID cleanup.

class DeletionQueue:
	var queue: Array[RID] = []

	func push(rid: RID) -> RID:
		queue.push_back(rid)
		return rid

	func flush(device: RenderingDevice) -> void:
		if device == null:
			queue.clear()
			return
		for i in range(queue.size() - 1, -1, -1):
			if not queue[i].is_valid():
				continue
			device.free_rid(queue[i])
		queue.clear()

	func free_rid(device: RenderingDevice, rid: RID) -> void:
		var rid_idx := queue.find(rid)
		if rid_idx != -1:
			device.free_rid(queue.pop_at(rid_idx))

class Descriptor:
	var rid: RID
	var type: RenderingDevice.UniformType

	func _init(rid_: RID, type_: RenderingDevice.UniformType) -> void:
		rid = rid_
		type = type_

var device: RenderingDevice
var deletion_queue := DeletionQueue.new()
var shader_cache: Dictionary = {}
var needs_sync := false

static func create(rd: RenderingDevice = null) -> OceanRenderingContext:
	var context := OceanRenderingContext.new()
	context.device = RenderingServer.create_local_rendering_device() if rd == null else rd
	return context

func dispose() -> void:
	deletion_queue.flush(device)
	shader_cache.clear()
	if device != null and device != RenderingServer.get_rendering_device():
		device.free()
	device = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		dispose()

func submit() -> void:
	device.submit()
	needs_sync = true

func sync() -> void:
	device.sync()
	needs_sync = false

func compute_list_begin() -> int:
	return device.compute_list_begin()

func compute_list_end() -> void:
	device.compute_list_end()

func compute_list_add_barrier(compute_list: int) -> void:
	device.compute_list_add_barrier(compute_list)

func load_shader(path: String) -> RID:
	if not shader_cache.has(path):
		var shader_file := load(path)
		if shader_file == null:
			push_error("OceanRenderingContext: failed to load compute shader: %s" % path)
			return RID()
		var shader_spirv: RDShaderSPIRV = shader_file.get_spirv()
		shader_cache[path] = deletion_queue.push(device.shader_create_from_spirv(shader_spirv))
	return shader_cache[path]

func create_storage_buffer(size: int, data: PackedByteArray = [], usage: int = 0) -> Descriptor:
	if size > len(data):
		var padding := PackedByteArray()
		padding.resize(size - len(data))
		data += padding
	return Descriptor.new(deletion_queue.push(device.storage_buffer_create(max(size, len(data)), data, usage)), RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER)

func create_texture(dimensions: Vector2i, format: RenderingDevice.DataFormat, usage: int = 0x18B, num_layers: int = 1, view: RDTextureView = RDTextureView.new(), data: PackedByteArray = []) -> Descriptor:
	var texture_format := RDTextureFormat.new()
	texture_format.array_layers = max(1, num_layers)
	texture_format.format = format
	texture_format.width = dimensions.x
	texture_format.height = dimensions.y
	texture_format.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	texture_format.usage_bits = usage
	return Descriptor.new(deletion_queue.push(device.texture_create(texture_format, view, data)), RenderingDevice.UNIFORM_TYPE_IMAGE)

func create_descriptor_set(descriptors: Array[Descriptor], shader: RID, descriptor_set_index: int = 0) -> RID:
	var uniforms: Array[RDUniform] = []
	for i in range(len(descriptors)):
		var uniform := RDUniform.new()
		uniform.uniform_type = descriptors[i].type
		uniform.binding = i
		uniform.add_id(descriptors[i].rid)
		uniforms.push_back(uniform)
	return deletion_queue.push(device.uniform_set_create(uniforms, shader, descriptor_set_index))

func create_pipeline(block_dimensions: Array, descriptor_sets: Array, shader: RID) -> Callable:
	var pipeline := deletion_queue.push(device.compute_pipeline_create(shader))
	return func(context: OceanRenderingContext, compute_list: int, push_constant: PackedByteArray = []) -> void:
		var rd := context.device
		rd.compute_list_bind_compute_pipeline(compute_list, pipeline)
		if not push_constant.is_empty():
			rd.compute_list_set_push_constant(compute_list, push_constant, push_constant.size())
		for i in range(len(descriptor_sets)):
			rd.compute_list_bind_uniform_set(compute_list, descriptor_sets[i], i)
		rd.compute_list_dispatch(compute_list, block_dimensions[0], block_dimensions[1], block_dimensions[2])

static func create_push_constant(data: Array) -> PackedByteArray:
	var packed_size := len(data) * 4
	var padding := ceili(packed_size / 16.0) * 16 - packed_size
	var packed_data := PackedByteArray()
	packed_data.resize(packed_size + (padding if padding > 0 else 0))
	packed_data.fill(0)
	for i in range(len(data)):
		match typeof(data[i]):
			TYPE_INT, TYPE_BOOL:
				packed_data.encode_s32(i * 4, int(data[i]))
			TYPE_FLOAT:
				packed_data.encode_float(i * 4, float(data[i]))
	return packed_data
