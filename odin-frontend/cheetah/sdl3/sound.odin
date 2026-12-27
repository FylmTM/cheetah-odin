package cheetah_sdl3

import "cheetah:app"
import sdl "vendor:sdl3"

// A wav file. It has a few voices, used in turn, so that a sound that's heard often doesn't pile up
Sound :: struct {
	samples: [^]u8,
	bytes:   u32,
	voices:  [4]^sdl.AudioStream,
	next:    int,
}

// Without sound there's nothing to load: it's empty then, and plays nothing
load_sound :: proc(g: ^Gpu, path: cstring) -> (s: Sound, ok: bool) {
	if g.audio == 0 do return {}, true
	format: sdl.AudioSpec
	if !sdl.LoadWAV(path, &format, &s.samples, &s.bytes) do return {}, failed("a sound can't be read")
	for &voice in s.voices {
		voice = sdl.CreateAudioStream(&format, nil)
		if voice == nil || !sdl.BindAudioStream(g.audio, voice) { failed("a sound can't be played"); free_sound(&s); return }
	}
	return s, true
}

free_sound :: proc(s: ^Sound) {
	for voice in s.voices do sdl.DestroyAudioStream(voice)
	sdl.free(s.samples)
	s^ = {}
}

play_sound :: proc(a: ^app.App, s: ^Sound, volume: f32 = 1, pitch: f32 = 1) {
	voice := s.voices[s.next % len(s.voices)]
	if a.mute || voice == nil do return
	s.next += 1
	sdl.ClearAudioStream(voice)
	sdl.SetAudioStreamGain(voice, volume)
	sdl.SetAudioStreamFrequencyRatio(voice, pitch)
	sdl.PutAudioStreamDataNoCopy(voice, s.samples, i32(s.bytes), nil, nil)
	sdl.FlushAudioStream(voice) // There is no more to come that its end would wait for
}
