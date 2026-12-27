// The program's window with SDL3, whose GPU interface draws with Direct3D 12 or Vulkan: for a game with `"graphics": "sdl3"` in
// its cheetah.json. SDL's window, its events and each frame's command buffer are the program's. The view gets them with `of`, and
// draws with vendor:sdl3 as it likes, or with what gpu.odin has for sprites:
//
//	package view
//	import "cheetah:app"
//	import "cheetah:match"
//	import "cheetah:sdl3"
//	import game "game:sim"
//	import sdl "vendor:sdl3"
//
//	State :: struct { atlas: sdl3.Texture, sprites: sdl3.Stream, list: [dynamic]sdl3.Quad }
//
//	@(export) cheetah_view :: proc() -> app.View { return app.view(State, start, frame, stop) }
//
//	start :: proc(s: ^State, a: ^app.App) { s.atlas, _ = sdl3.load_texture(sdl3.of(a), app.asset(a, "atlas.png")) }
//	frame :: proc(s: ^State, a: ^app.App) {
//		g := sdl3.of(a)
//		clear(&s.list)
//		for row in match.rows(a.m, game.Player) do append(&s.list, sdl3.Quad{{0, 0, 16, 16}, row.at, 2, 0, 255})
//		sdl3.upload(g, &s.sprites, s.list[:]) // All of the frame's, before a pass begins
//		pass := sdl3.begin(g, g.target, sdl3.Color{17, 15, 26, 255})
//		sdl3.draw(g, pass, g.blend, s.sprites, s.atlas, g.target.size, 0, len(s.list))
//		sdl.EndGPURenderPass(pass)
//	}
//	stop :: proc(s: ^State, a: ^app.App) { sdl3.free_texture(sdl3.of(a), &s.atlas); sdl3.free_stream(sdl3.of(a), &s.sprites) }
package cheetah_sdl3 // A name that no other in the program has

import "core:fmt"
import "core:strings"
import "core:time"
import "cheetah:app"
import "cheetah:carry"
import "cheetah:match"
import sdl "vendor:sdl3"
import "vendor:stb/easy_font"

WINDOW :: app.Window {
	open = open, close = close, devices = devices, size = size, native = native, fullscreen = fullscreen,
	begin = begin_frame, finish = finish, save = save, show = show,
	rectangle = rectangle, text = text, text_width = text_width,
}

Color :: app.Color

Gpu :: struct {
	layout:        u64, // Of this struct, for `of`
	device:        ^sdl.GPUDevice,
	window:        ^sdl.Window, // None when it's --hidden
	commands:      ^sdl.GPUCommandBuffer, // This frame's
	target:        Texture, // What the view draws into: the window's picture, which can't be read, or a texture in its place
	format:        sdl.GPUTextureFormat, // Of all that's drawn into
	shaders:       sdl.GPUShaderFormat, // The one that the device takes: .DXIL or .SPIRV
	sharp, smooth: ^sdl.GPUSampler,
	blend, add:    ^sdl.GPUGraphicsPipeline, // For quads: over what's there, or as light on it
	white:         Texture, // One pixel
	audio:         sdl.AudioDeviceID, // 0 for no sound
}

// The program's, for its view
of :: proc(a: ^app.App) -> ^Gpu {
	@(static) known: ^Gpu
	g := (^Gpu)(a.native)
	if g == known do return g
	assert(g != nil, `the game's cheetah.json has to say "graphics": "sdl3"`)
	assert(g.layout == carry.hash(Gpu), "the view is of another version of cheetah:sdl3 than this program: end the program and build again")
	known = g
	return g
}

@(private)
Program :: struct {
	using gpu:    Gpu,
	held:         match.Input, // What is down now, and since the last frame
	pads:         sdl.JoystickID, // The gamepad's that is played with
	pad:          ^sdl.Gamepad,
	closing:      bool,
	full:         bool,
	pixels:       [2]f32,
	aside:        Texture, // What is drawn into when the window has no picture to give
	shown:        bool, // The frame is for the window
	drawn:        ^sdl.GPUFence, // The last frame that wasn't
	over:         [dynamic]Quad, // The program's own, over the view's
	over_stream:  Stream,
}
@(private) p: Program

@(private)
failed :: proc(what: string) -> bool { fmt.eprintfln("cheetah: %s: %s", what, sdl.GetError()); return false }

@(private)
open :: proc(o: app.Opening) -> bool {
	if !sdl.Init({.VIDEO, .GAMEPAD}) do return failed("SDL doesn't start")
	if !o.hidden {
		p.window = sdl.CreateWindow(strings.clone_to_cstring(o.title, context.temp_allocator), i32(o.size.x), i32(o.size.y), {.RESIZABLE})
		if p.window == nil do return failed("SDL has no window")
	}
	p.pixels = {f32(o.size.x), f32(o.size.y)}
	sdl.SetLogPriority(.GPU, .ERROR) // Else it warns of tools for developers that aren't there
	p.device = sdl.CreateGPUDevice({.DXIL, .SPIRV}, false, nil) // SDL_GPU_DRIVER=vulkan in the environment chooses
	if p.device == nil do return failed("SDL finds no graphics card that it can draw with")
	p.shaders = {.DXIL} if .DXIL in sdl.GetGPUShaderFormats(p.device) else {.SPIRV}
	p.format = .R8G8B8A8_UNORM
	if p.window != nil {
		if !sdl.ClaimWindowForGPUDevice(p.device, p.window) do return failed("the window can't be drawn into")
		mode := sdl.GPUPresentMode.VSYNC
		if o.fast do for other in ([]sdl.GPUPresentMode{.IMMEDIATE, .MAILBOX}) do if sdl.WindowSupportsGPUPresentMode(p.device, p.window, other) { mode = other; break }
		if !sdl.SetGPUSwapchainParameters(p.device, p.window, .SDR, mode) do return failed("the window can't be shown so")
		_ = sdl.SetGPUAllowedFramesInFlight(p.device, 1) // Rather than two: what is pressed is seen a frame earlier
		p.format = sdl.GetGPUSwapchainTextureFormat(p.device, p.window)
		_ = sdl.StartTextInput(p.window)
	}
	EDGE :: sdl.GPUSamplerAddressMode.CLAMP_TO_EDGE
	p.sharp = sdl.CreateGPUSampler(p.device, {min_filter = .NEAREST, mag_filter = .NEAREST, address_mode_u = EDGE, address_mode_v = EDGE, address_mode_w = EDGE})
	p.smooth = sdl.CreateGPUSampler(p.device, {min_filter = .LINEAR, mag_filter = .LINEAR, address_mode_u = EDGE, address_mode_v = EDGE, address_mode_w = EDGE})
	QUAD_VERTEX, QUAD_FRAGMENT := #load("shaders/quad.vertex.dxil"), #load("shaders/quad.fragment.dxil")
	if p.shaders == {.SPIRV} do QUAD_VERTEX, QUAD_FRAGMENT = #load("shaders/quad.vertex.spv"), #load("shaders/quad.fragment.spv")
	fine, fine2, fine3: bool
	p.blend, fine = make_pipeline(&p, QUAD_VERTEX, QUAD_FRAGMENT, .Alpha, quads = true)
	p.add, fine2 = make_pipeline(&p, QUAD_VERTEX, QUAD_FRAGMENT, .Add, quads = true)
	p.white, fine3 = make_texture(&p, 1, {255})
	if p.sharp == nil || p.smooth == nil || !fine || !fine2 || !fine3 do return failed("the graphics card doesn't take what every game needs")
	if !o.mute && sdl.InitSubSystem({.AUDIO}) do p.audio = sdl.OpenAudioDevice(sdl.AUDIO_DEVICE_DEFAULT_PLAYBACK, nil)
	if !o.mute && p.audio == 0 do failed("no sound")
	p.layout = carry.hash(Gpu)
	return true
}

@(private)
close :: proc() {
	_ = sdl.WaitForGPUIdle(p.device)
	if p.drawn != nil do sdl.ReleaseGPUFence(p.device, p.drawn)
	free_stream(&p, &p.over_stream)
	free_texture(&p, &p.aside)
	free_texture(&p, &p.white)
	for pipeline in ([]^sdl.GPUGraphicsPipeline{p.blend, p.add}) do sdl.ReleaseGPUGraphicsPipeline(p.device, pipeline)
	for sampler in ([]^sdl.GPUSampler{p.sharp, p.smooth}) do sdl.ReleaseGPUSampler(p.device, sampler)
	if p.window != nil do sdl.ReleaseWindowFromGPUDevice(p.device, p.window)
	sdl.DestroyGPUDevice(p.device)
	if p.audio != 0 do sdl.CloseAudioDevice(p.audio)
	if p.pad != nil do sdl.CloseGamepad(p.pad)
	if p.window != nil do sdl.DestroyWindow(p.window)
	sdl.Quit()
	delete(p.over)
}

@(private) size :: proc() -> [2]f32 { return p.pixels }
@(private) native :: proc() -> rawptr { return &p.gpu }

@(private)
fullscreen :: proc(on: bool) {
	if on == p.full || p.window == nil do return
	p.full = on
	sdl.SetWindowFullscreen(p.window, on)
}

// ----------------------------------------------------------------------------------------------------------------- a frame

@(private)
begin_frame :: proc(picture: bool) {
	p.commands = sdl.AcquireGPUCommandBuffer(p.device)
	p.shown = false
	if p.window != nil && !picture { // The window's can't be saved: a frame that is goes into a texture alone
		handle: ^sdl.GPUTexture
		w, h: u32
		if sdl.WaitAndAcquireGPUSwapchainTexture(p.commands, p.window, &handle, &w, &h) && handle != nil {
			p.shown = true
			p.target = {handle, {i32(w), i32(h)}}
			return
		}
	}
	fit(&p, &p.aside, {max(i32(p.pixels.x), 1), max(i32(p.pixels.y), 1)}, {0, 0, 0, 255})
	p.target = p.aside
}

@(private)
finish :: proc() {
	if len(p.over) == 0 do return
	upload(&p, &p.over_stream, p.over[:])
	pass := begin(&p, p.target)
	draw(&p, pass, p.blend, p.over_stream, p.white, p.target.size, 0, len(p.over))
	sdl.EndGPURenderPass(pass)
	clear(&p.over)
}

@(private)
save :: proc(path: string) -> bool {
	size := p.target.size
	bytes := u32(size.x * size.y * 4)
	staging := sdl.CreateGPUTransferBuffer(p.device, {usage = .DOWNLOAD, size = bytes})
	if staging == nil do return failed("the picture has no room")
	defer sdl.ReleaseGPUTransferBuffer(p.device, staging)
	copying := sdl.BeginGPUCopyPass(p.commands)
	sdl.DownloadFromGPUTexture(copying, {texture = p.target.handle, w = u32(size.x), h = u32(size.y), d = 1}, {transfer_buffer = staging})
	sdl.EndGPUCopyPass(copying)
	done := sdl.SubmitGPUCommandBufferAndAcquireFence(p.commands)
	p.commands = sdl.AcquireGPUCommandBuffer(p.device) // For another picture, or for `show`
	if done == nil do return failed("the picture wasn't drawn")
	defer sdl.ReleaseGPUFence(p.device, done)
	if !sdl.WaitForGPUFences(p.device, true, &done, 1) do return failed("the picture wasn't drawn")
	pixels := sdl.MapGPUTransferBuffer(p.device, staging, false)
	if pixels == nil do return failed("the picture can't be read")
	defer sdl.UnmapGPUTransferBuffer(p.device, staging)
	surface := sdl.CreateSurfaceFrom(size.x, size.y, sdl.GetPixelFormatFromGPUTextureFormat(p.format), pixels, size.x * 4)
	if surface == nil do return failed("the picture can't be read")
	defer sdl.DestroySurface(surface)
	flat := sdl.ConvertSurface(surface, .RGB24) // What is seen has nothing behind it
	if flat == nil do return failed("the picture can't be read")
	defer sdl.DestroySurface(flat)
	return sdl.SavePNG(flat, strings.clone_to_cstring(path, context.temp_allocator)) || failed(path)
}

@(private)
show :: proc() {
	if p.shown { _ = sdl.SubmitGPUCommandBuffer(p.commands); return }
	p.drawn = sdl.SubmitGPUCommandBufferAndAcquireFence(p.commands)
	if p.window != nil do time.sleep(10 * time.Millisecond) // It's minimized, or saves a picture: nothing waits for the screen then
}

// Until there's room for another frame: what is read of the devices after it is seen a frame earlier
@(private)
wait :: proc() {
	if p.drawn != nil { // Nothing else keeps those that no window shows from piling up
		_ = sdl.WaitForGPUFences(p.device, true, &p.drawn, 1)
		sdl.ReleaseGPUFence(p.device, p.drawn)
		p.drawn = nil
	}
	if p.window != nil do _ = sdl.WaitForGPUSwapchain(p.device, p.window)
}

// ------------------------------------------------------------------------------------------------- over what the view draws

@(private)
rectangle :: proc(at, size: [2]f32, color: Color) { append(&p.over, Quad{{0, 0, 1, 1}, at + size / 2, size, 0, faded(color, 1)}) }

@(private)
text :: proc(text: string, at: [2]f32, color: Color) {
	x := at.x
	for r in text {
		letter := in_font(r)
		quads: [32]easy_font.Quad
		n := easy_font.print(x, at.y, letter, color, quads[:])
		for q in quads[:n] do rectangle(q.tl.v.xy, q.br.v.xy - q.tl.v.xy, color)
		x += f32(easy_font.width(letter))
	}
}

@(private)
text_width :: proc(text: string) -> (width: f32) {
	for r in text do width += f32(easy_font.width(in_font(r)))
	return
}

// What the font has for a letter: only those of ASCII are in it, and it reads past its end for others
@(private)
in_font :: proc(r: rune) -> string {
	@(static, rodata) ASCII := " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
	switch r {
	case ' ' ..= '~': return ASCII[int(r) - ' ':][:1]
	case '\t': return "    "
	}
	return "?"
}
