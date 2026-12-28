// Looking up physics at the time the player saw.
package features
import "cheetah:box2d"
import "cheetah:sim"

@(command)
aim :: proc(_: sim.Sender, time: sim.View_Time, physics: box2d.Physics) {
	past, ok := box2d.rewind(physics, time)
	if ok {
		_, hit := box2d.raycast(past, {0, 0}, {10, 0})
		if hit do sim.send(Target_Hit{})
	}
}

@(event)
Target_Hit :: struct {}
