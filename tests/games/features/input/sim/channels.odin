// Independent command channels.
package features
import "cheetah:sim"

Lanes :: enum {
	Game,
	Chat,
}

@(command, channel = Lanes.Chat)
say :: proc(text: string, racer: ^Racer, _: sim.Owned) {
	racer.name = text
}

@(command, unordered)
wave :: proc(racer: ^Racer, _: sim.Owned) {racer.taken = true}

@(command, secret)
whisper :: proc(text: string, racer: ^Racer, _: sim.Owned) {racer.name = text}
