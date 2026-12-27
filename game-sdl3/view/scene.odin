// The world as the graphics card gets it. Things are put in it in any order, and their layer says what is over what. It's drawn in
// three passes: the lights, as small as the art's pixels are, the world, and both together through shaders/screen.hlsl into the
// window, with what's over the world on top of that.
package view

import "core:math"
import "core:slice"
import "cheetah:app"
import "cheetah:sdl3"
import sdl "vendor:sdl3"

// From the lowest to the highest. Within Standing, who is nearer hides who is farther
Layer :: enum { Floor, Shadows, Lying, Standing, Flying, Above }

NIGHT_LIGHT :: Color{165, 160, 205, 255} // How bright it is where no light is
BACKGROUND :: Color{17, 15, 26, 255}
GLOW :: 256 // The glow's size in pixels

Scene :: struct {
	layers:       [Layer][dynamic]sdl3.Quad,
	depths:       [dynamic]u64, // Of those that stand: how near, and which it is
	sorted:       [dynamic]sdl3.Quad, // ...in that order
	lights:       [dynamic]sdl3.Quad,
	over:         [dynamic]sdl3.Quad, // In the window's pixels, as draw.odin puts them
	red:          f32, // How red the edge is, from 0 to 1
	stream:       sdl3.Stream,
	world, light: sdl3.Texture,
	glow:         sdl3.Texture,
	screen:       ^sdl.GPUGraphicsPipeline,
}

scene_begin :: proc(c: ^Scene) {
	for &layer in c.layers do clear(&layer)
	clear(&c.depths)
	clear(&c.sorted)
	clear(&c.lights)
	clear(&c.over)
	c.red = 0
}

free_scene :: proc(c: ^Scene) {
	for layer in c.layers do delete(layer)
	delete(c.depths)
	delete(c.sorted)
	delete(c.lights)
	delete(c.over)
	sdl3.free_stream(g, &c.stream)
	for texture in ([]^sdl3.Texture{&c.world, &c.light, &c.glow}) do sdl3.free_texture(g, texture)
	sdl.ReleaseGPUGraphicsPipeline(g.device, c.screen)
	c^ = {}
}

// Its shader, and the light that all lights are: steps rather than a smooth fall, as pixel art has them
load_scene :: proc(c: ^Scene) {
	if screen, ok := sdl3.load_pipeline(g, app.asset(a, "shaders/screen"), .Opaque, textures = 2); ok { // Else the last one stays
		sdl.ReleaseGPUGraphicsPipeline(g.device, c.screen)
		c.screen = screen
	}
	if c.glow.handle != nil do return
	STEPS :: 10
	pixels := make([]Color, GLOW * GLOW, context.temp_allocator)
	for &pixel, i in pixels {
		x, y := f32(i % GLOW) + 0.5 - GLOW / 2, f32(i / GLOW) + 0.5 - GLOW / 2
		far := math.sqrt(x * x + y * y) / (GLOW / 2)
		pixel = u8(255 * math.ceil(math.pow(max(0, 1 - far), 1.3) * STEPS) / STEPS)
	}
	c.glow, _ = sdl3.make_texture(g, GLOW, pixels)
}

// Whether something this far around a place on the screen can be seen
seen :: proc(at, around: [2]f32) -> bool { return at.x + around.x >= 0 && at.x - around.x <= size.x && at.y + around.y >= 0 && at.y - around.y <= size.y }

// A sprite with its middle at a place in tiles, or with its feet if it's Standing. `lift`: how many tiles above that place it is.
// `glowing` adds it to what's behind it
see :: proc(sprite: Sprite, at: [2]f32, layer: Layer, frame := 0, lift: f32 = 0, color := WHITE, left := false, turn: f32 = 0, glowing := false) {
	from := frame_of(sprite, frame)
	wide := [2]f32{f32(from.z), f32(from.w)} * zoom
	middle := on_screen({at.x, at.y - lift})
	if layer == .Standing do middle.y -= math.round(wide.y / 2)
	if !seen(middle, wide) do return
	middle = rounded(middle - wide / 2) + wide / 2 // Its pixels stay in line with the screen's
	c := &s.scene
	if layer == .Standing do append(&c.depths, u64(clamp(at.y, -1000, 1000) * 1000 + 1_000_000) << 32 | u64(len(c.layers[layer])))
	tint := color if color.a == 255 else sdl3.faded(color, 1)
	if glowing do tint.a = 0
	append(&c.layers[layer], sdl3.Quad{from, middle, {-zoom if left else zoom, zoom}, turn, tint})
}

// Light around a place, `radius` tiles far. It makes the world up to twice as bright as its art is
glow :: proc(at: [2]f32, radius: f32, color: Color) {
	middle, wide := on_screen(at), radius * TILE * zoom
	if s.plain || !seen(middle, wide) do return
	append(&s.scene.lights, sdl3.Quad{{0, 0, GLOW, GLOW}, (middle + light_corner()) / zoom, wide * 2 / zoom / GLOW, 0, times(color, 0.5)})
}

// Where the screen's corner is in the light's texture, whose pixels stay in line with the art's as the camera moves
light_corner :: proc() -> [2]f32 { return {corner.x - math.floor(corner.x / zoom) * zoom, corner.y - math.floor(corner.y / zoom) * zoom} }

scene_draw :: proc(c: ^Scene) {
	slice.sort(c.depths[:])
	for depth in c.depths do append(&c.sorted, c.layers[.Standing][u32(depth)])
	sdl3.upload(g, &c.stream, c.lights[:], c.layers[.Floor][:], c.layers[.Shadows][:], c.layers[.Lying][:], c.sorted[:], c.layers[.Flying][:], c.layers[.Above][:], c.over[:])
	lights, world, over := len(c.lights), 0, len(c.over)
	for layer in c.layers do world += len(layer)

	full := [2]i32{i32(size.x), i32(size.y)}
	atlas := s.art.atlas
	if s.plain || c.screen == nil {
		pass := sdl3.begin(g, g.target, BACKGROUND)
		sdl3.draw(g, pass, g.blend, c.stream, atlas, full, lights, world + over)
		sdl.EndGPURenderPass(pass)
		return
	}
	// One of the light's pixels is one of the art's, and there is one more in each direction for those cut at the edge
	light_size := [2]i32{full.x / i32(zoom) + 2, full.y / i32(zoom) + 2}
	sdl3.fit(g, &c.world, full, BACKGROUND)
	sdl3.fit(g, &c.light, light_size, {0, 0, 0, 255})
	{
		pass := sdl3.begin(g, c.light, Color{0, 0, 0, 255})
		defer sdl.EndGPURenderPass(pass)
		sdl3.draw(g, pass, g.add, c.stream, c.glow, light_size, 0, lights)
	}
	{
		pass := sdl3.begin(g, c.world, BACKGROUND)
		defer sdl.EndGPURenderPass(pass)
		sdl3.draw(g, pass, g.blend, c.stream, atlas, full, lights, world)
	}
	pass := sdl3.begin(g, g.target, BACKGROUND)
	defer sdl.EndGPURenderPass(pass)
	Numbers :: struct { darkness: [3]f32, red: f32, size, light_size, light_corner: [2]f32 } // As screen.hlsl has them
	dark := NIGHT_LIGHT
	numbers := Numbers{{f32(dark.r), f32(dark.g), f32(dark.b)} / 2 / 255, c.red, size, {f32(light_size.x), f32(light_size.y)} * zoom, light_corner()}
	sdl.BindGPUGraphicsPipeline(pass, c.screen)
	sdl3.bind(g, pass, c.world)
	sdl3.bind(g, pass, c.light, 1)
	sdl.PushGPUFragmentUniformData(g.commands, 0, &numbers, size_of(numbers))
	sdl.DrawGPUPrimitives(pass, 3, 1, 0, 0)
	sdl3.draw(g, pass, g.blend, c.stream, atlas, full, lights + world, over)
}
