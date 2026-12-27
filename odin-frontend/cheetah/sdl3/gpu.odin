package cheetah_sdl3

import "core:fmt"
import "core:mem"
import "core:os"
import sdl "vendor:sdl3"

// Little over SDL's own: textures, pipelines, and many sprites at once. What is made here can be freed at any time, as SDL waits
// until the card is done with it.

Texture :: struct { handle: ^sdl.GPUTexture, size: [2]i32 }

// A part of a texture, drawn once: as shaders/quad.hlsl has it
Quad :: struct {
	source: [4]i32, // Its place in the texture's pixels: x, y, width, height
	middle: [2]f32, // Where it's drawn, in the target's pixels
	scale:  [2]f32, // Negative mirrors it
	turn:   f32,
	color:  Color, // Multiplied with the texture's, with its alpha multiplied in: `faded`
}
#assert(size_of(Quad) == 40)

// Of what's written anew each frame. The card may still read the last one's: SDL takes others in turn
Stream :: struct { buffer: ^sdl.GPUBuffer, staging: ^sdl.GPUTransferBuffer, room: int }

// Alpha is for colors with theirs multiplied in, as `load_texture` has them: one with an alpha of 0 adds to what's there. Add is
// light, as strong as its alpha says
Blend :: enum { Opaque, Alpha, Add }

// A color that covers so much of its own alpha, as Quad wants it
faded :: proc(c: Color, alpha: f32) -> Color {
	a := f32(c.a) * clamp(alpha, 0, 1) / 255
	return {u8(f32(c.r) * a + 0.5), u8(f32(c.g) * a + 0.5), u8(f32(c.b) * a + 0.5), u8(a * 255 + 0.5)}
}

make_texture :: proc(g: ^Gpu, size: [2]i32, pixels: []Color) -> (t: Texture, ok: bool) {
	assert(len(pixels) == int(size.x * size.y))
	t = {sdl.CreateGPUTexture(g.device, {type = .D2, format = .R8G8B8A8_UNORM, usage = {.SAMPLER}, width = u32(size.x), height = u32(size.y), layer_count_or_depth = 1, num_levels = 1}), size}
	if t.handle == nil do return {}, failed("a texture can't be made")
	defer if !ok do free_texture(g, &t)
	bytes := len(pixels) * size_of(Color)
	staging := sdl.CreateGPUTransferBuffer(g.device, {usage = .UPLOAD, size = u32(bytes)})
	if staging == nil do return t, failed("a texture can't be filled")
	defer sdl.ReleaseGPUTransferBuffer(g.device, staging)
	to := sdl.MapGPUTransferBuffer(g.device, staging, false)
	if to == nil do return t, failed("a texture can't be filled")
	mem.copy_non_overlapping(to, raw_data(pixels), bytes)
	sdl.UnmapGPUTransferBuffer(g.device, staging)
	commands := sdl.AcquireGPUCommandBuffer(g.device) // Of its own, so that it can be made at any time
	copying := sdl.BeginGPUCopyPass(commands)
	sdl.UploadToGPUTexture(copying, {transfer_buffer = staging}, {texture = t.handle, w = u32(size.x), h = u32(size.y), d = 1}, false)
	sdl.EndGPUCopyPass(copying)
	return t, sdl.SubmitGPUCommandBuffer(commands) || failed("a texture can't be filled")
}

// From a png: `sdl3.load_texture(g, app.asset(a, "atlas.png"))`
load_texture :: proc(g: ^Gpu, path: cstring) -> (t: Texture, ok: bool) {
	raw := sdl.LoadPNG(path)
	if raw == nil do return {}, failed("a picture can't be read")
	defer sdl.DestroySurface(raw)
	s := sdl.ConvertSurface(raw, .RGBA32)
	if s == nil do return {}, failed("a picture can't be read")
	defer sdl.DestroySurface(s)
	if !sdl.PremultiplySurfaceAlpha(s, false) || s.pitch != s.w * 4 do return {}, failed("a picture can't be read")
	return make_texture(g, {s.w, s.h}, ([^]Color)(s.pixels)[:s.w * s.h])
}

free_texture :: proc(g: ^Gpu, t: ^Texture) { sdl.ReleaseGPUTexture(g.device, t.handle); t^ = {} }

// A texture to draw into and to read from, made anew when its size is another. `color`: the one it's always cleared with
fit :: proc(g: ^Gpu, t: ^Texture, size: [2]i32, color: Color) {
	if t.handle != nil && t.size == size do return
	free_texture(g, t)
	props := sdl.CreateProperties() // Direct3D is faster if it knows the color from the start
	defer sdl.DestroyProperties(props)
	c := float_color(color)
	sdl.SetFloatProperty(props, sdl.PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_R_FLOAT, c.r)
	sdl.SetFloatProperty(props, sdl.PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_G_FLOAT, c.g)
	sdl.SetFloatProperty(props, sdl.PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_B_FLOAT, c.b)
	sdl.SetFloatProperty(props, sdl.PROP_GPU_TEXTURE_CREATE_D3D12_CLEAR_A_FLOAT, c.a)
	t^ = {sdl.CreateGPUTexture(g.device, {type = .D2, format = g.format, usage = {.SAMPLER, .COLOR_TARGET}, width = u32(size.x), height = u32(size.y), layer_count_or_depth = 1, num_levels = 1, props = props}), size}
	if t.handle == nil do failed("a texture to draw into can't be made")
}

@(private)
float_color :: proc(c: Color) -> sdl.FColor { return {f32(c.r) / 255, f32(c.g) / 255, f32(c.b) / 255, f32(c.a) / 255} }

// The two files of a shader that `python odin-frontend/tools/shaders.py` made, by the path without their endings
load_pipeline :: proc(g: ^Gpu, path: cstring, blend: Blend, textures := 1, quads := false) -> (pipeline: ^sdl.GPUGraphicsPipeline, ok: bool) {
	ending := "dxil" if g.shaders == {.DXIL} else "spv"
	code: [2][]u8
	for stage, i in ([2]string{"vertex", "fragment"}) {
		file := fmt.tprintf("%s.%s.%s", path, stage, ending)
		data, err := os.read_entire_file(file, context.temp_allocator)
		if err != nil { fmt.eprintfln("cheetah: %s can't be read: %v", file, err); return }
		code[i] = data
	}
	return make_pipeline(g, code[0], code[1], blend, textures, quads)
}

// `quads`: it's given a Stream of them. Each stage has a uniform buffer, and the fragment shader as many textures
make_pipeline :: proc(g: ^Gpu, vertex, fragment: []u8, blend: Blend, textures := 1, quads := false) -> (pipeline: ^sdl.GPUGraphicsPipeline, ok: bool) {
	v := sdl.CreateGPUShader(g.device, {code = raw_data(vertex), code_size = len(vertex), entrypoint = "Vertex", format = g.shaders, stage = .VERTEX, num_uniform_buffers = 1})
	if v == nil do return nil, failed("a vertex shader isn't right")
	defer sdl.ReleaseGPUShader(g.device, v)
	f := sdl.CreateGPUShader(g.device, {code = raw_data(fragment), code_size = len(fragment), entrypoint = "Fragment", format = g.shaders, stage = .FRAGMENT, num_uniform_buffers = 1, num_samplers = u32(textures)})
	if f == nil do return nil, failed("a fragment shader isn't right")
	defer sdl.ReleaseGPUShader(g.device, f)
	fields := [?]sdl.GPUVertexAttribute {
		{0, 0, .INT4, u32(offset_of(Quad, source))},
		{1, 0, .FLOAT2, u32(offset_of(Quad, middle))},
		{2, 0, .FLOAT2, u32(offset_of(Quad, scale))},
		{3, 0, .FLOAT, u32(offset_of(Quad, turn))},
		{4, 0, .UBYTE4_NORM, u32(offset_of(Quad, color))},
	}
	buffer := sdl.GPUVertexBufferDescription{pitch = size_of(Quad), input_rate = .INSTANCE}
	from, to := sdl.GPUBlendFactor.ONE, sdl.GPUBlendFactor.ZERO
	switch blend { case .Opaque: case .Alpha: to = .ONE_MINUS_SRC_ALPHA; case .Add: from, to = .SRC_ALPHA, .ONE }
	target := sdl.GPUColorTargetDescription{format = g.format, blend_state = {
		enable_blend = blend != .Opaque, color_blend_op = .ADD, alpha_blend_op = .ADD,
		src_color_blendfactor = from, dst_color_blendfactor = to, src_alpha_blendfactor = .ONE, dst_alpha_blendfactor = to,
	}}
	info := sdl.GPUGraphicsPipelineCreateInfo {
		vertex_shader = v, fragment_shader = f, primitive_type = .TRIANGLESTRIP if quads else .TRIANGLELIST,
		target_info = {color_target_descriptions = &target, num_color_targets = 1},
	}
	if quads do info.vertex_input_state = {&buffer, 1, raw_data(&fields), len(fields)}
	pipeline = sdl.CreateGPUGraphicsPipeline(g.device, info)
	return pipeline, pipeline != nil || failed("a pipeline can't be made")
}

// The frame's sprites, one list after the other, before a pass begins. Once a frame for each Stream
upload :: proc(g: ^Gpu, s: ^Stream, lists: ..[]Quad) {
	count := 0
	for list in lists do count += len(list)
	if count == 0 do return
	if count > s.room {
		free_stream(g, s)
		s.room = max(1024, count * 2)
		s.staging = sdl.CreateGPUTransferBuffer(g.device, {usage = .UPLOAD, size = u32(s.room * size_of(Quad))})
		s.buffer = sdl.CreateGPUBuffer(g.device, {usage = {.VERTEX}, size = u32(s.room * size_of(Quad))})
	}
	to := ([^]Quad)(sdl.MapGPUTransferBuffer(g.device, s.staging, true))
	if to == nil || s.buffer == nil { failed("the sprites have no room"); free_stream(g, s); return }
	at := 0
	for list in lists { copy(to[at:count], list); at += len(list) }
	sdl.UnmapGPUTransferBuffer(g.device, s.staging)
	copying := sdl.BeginGPUCopyPass(g.commands)
	sdl.UploadToGPUBuffer(copying, {transfer_buffer = s.staging}, {buffer = s.buffer, size = u32(count * size_of(Quad))}, true)
	sdl.EndGPUCopyPass(copying)
}

free_stream :: proc(g: ^Gpu, s: ^Stream) {
	sdl.ReleaseGPUTransferBuffer(g.device, s.staging)
	sdl.ReleaseGPUBuffer(g.device, s.buffer)
	s^ = {}
}

// Drawing into one target, until sdl.EndGPURenderPass. Without a color to clear it with, what is there stays
begin :: proc(g: ^Gpu, into: Texture, color: Maybe(Color) = nil) -> ^sdl.GPURenderPass {
	c, clears := color.?
	info := sdl.GPUColorTargetInfo {
		texture = into.handle, load_op = .CLEAR if clears else .LOAD, store_op = .STORE, clear_color = float_color(c),
		cycle = clears && into.handle != g.target.handle, // Another is taken while the last frame is still drawn into it
	}
	return sdl.BeginGPURenderPass(g.commands, &info, 1, nil)
}

// So many of a stream's quads, whose places are pixels of a target of this size
draw :: proc(g: ^Gpu, pass: ^sdl.GPURenderPass, pipeline: ^sdl.GPUGraphicsPipeline, s: Stream, t: Texture, size: [2]i32, first, count: int, smooth := false) {
	if count == 0 || s.buffer == nil do return
	sizes := [2][2]f32{{f32(size.x), f32(size.y)}, {f32(t.size.x), f32(t.size.y)}}
	sdl.BindGPUGraphicsPipeline(pass, pipeline)
	bind(g, pass, t, 0, smooth)
	buffer := sdl.GPUBufferBinding{buffer = s.buffer}
	sdl.BindGPUVertexBuffers(pass, 0, &buffer, 1)
	sdl.PushGPUVertexUniformData(g.commands, 0, &sizes, size_of(sizes))
	sdl.DrawGPUPrimitives(pass, 4, u32(count), 0, u32(first))
}

// A texture for the fragment shader, in this one of its registers
bind :: proc(g: ^Gpu, pass: ^sdl.GPURenderPass, t: Texture, slot := 0, smooth := false) {
	binding := sdl.GPUTextureSamplerBinding{t.handle, g.smooth if smooth else g.sharp}
	sdl.BindGPUFragmentSamplers(pass, u32(slot), &binding, 1)
}
