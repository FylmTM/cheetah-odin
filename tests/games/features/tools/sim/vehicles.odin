// vehicles through the generated bindings.
package features
import "cheetah:box3d"
import "cheetah:sim"
import "cheetah:vehicles"

@(system)
steer_car :: proc(car: ^box3d.Car) {
	car.throttle = 0.5
	car.steer = 0.2
}
