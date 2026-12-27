// The program's window with raylib. A view imports this for `play_sound` alone, and draws with vendor:raylib itself: its
// BeginDrawing and EndDrawing are the program's to call.
package cheetah_raylib // A name that no other in the program has

import "core:fmt"
import "core:strings"
import "core:time"
import "cheetah:app"
import "cheetah:match"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

WINDOW :: app.Window {
	open = open, close = close, devices = devices, size = size, native = native, fullscreen = fullscreen,
	begin = begin, finish = finish, save = save, show = show,
	rectangle = rectangle, text = text, text_width = text_width,
}

play_sound :: proc(a: ^app.App, sound: rl.Sound, volume: f32 = 1, pitch: f32 = 1) {
	if a.mute do return
	rl.SetSoundVolume(sound, volume)
	rl.SetSoundPitch(sound, pitch)
	rl.PlaySound(sound)
}

@(private)
open :: proc(o: app.Opening) -> bool {
	rl.SetTraceLogLevel(.WARNING)
	// Without ALWAYS_RUN raylib stops at a minimized window until it gets an event, and the others in the match lose this player
	flags := rl.ConfigFlags{.WINDOW_RESIZABLE, .WINDOW_ALWAYS_RUN}
	if !o.fast do flags += {.VSYNC_HINT}
	if o.hidden do flags += {.WINDOW_HIDDEN}
	rl.SetConfigFlags(flags)
	rl.InitWindow(i32(o.size.x), i32(o.size.y), strings.clone_to_cstring(o.title))
	if !rl.IsWindowReady() do return false
	rl.SetExitKey(.KEY_NULL)
	if !o.mute do rl.InitAudioDevice()
	return true
}

@(private)
close :: proc() {
	if rl.IsAudioDeviceReady() do rl.CloseAudioDevice()
	rl.CloseWindow()
}

@(private) devices :: proc() -> (input: match.Input, stays: bool) { return read_devices(), !rl.WindowShouldClose() }
@(private) size :: proc() -> [2]f32 { return {f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())} }
@(private) native :: proc() -> rawptr { return nil }
@(private) fullscreen :: proc(on: bool) { if on != rl.IsWindowState({.BORDERLESS_WINDOWED_MODE}) do rl.ToggleBorderlessWindowed() }

@(private) begin :: proc(picture: bool) { rl.BeginDrawing() }
@(private) finish :: proc() { rlgl.DrawRenderBatchActive() } // What EndDrawing would do first: it's drawing, not presenting

@(private)
save :: proc(path: string) -> bool {
	picture := rl.LoadImageFromScreen()
	defer rl.UnloadImage(picture)
	return rl.ExportImage(picture, fmt.ctprint(path))
}

@(private)
show :: proc() {
	rl.EndDrawing()
	if rl.IsWindowMinimized() do time.sleep(10 * time.Millisecond) // Nothing waits for the screen then
}

@(private) FONT :: 10
@(private) rectangle :: proc(at, size: [2]f32, color: app.Color) { rl.DrawRectangle(i32(at.x), i32(at.y), i32(size.x), i32(size.y), rl.Color(color)) }
@(private) text :: proc(text: string, at: [2]f32, color: app.Color) { rl.DrawText(fmt.ctprint(text), i32(at.x), i32(at.y), FONT, rl.Color(color)) }
@(private) text_width :: proc(text: string) -> f32 { return f32(rl.MeasureText(fmt.ctprint(text), FONT)) }
