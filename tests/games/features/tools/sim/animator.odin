// animator through the generated bindings.
package features
import "cheetah:animator"
import "cheetah:sim"

@(system)
walk_animation :: proc(animated: ^animator.Animated) {
	animator.set_value(animated, 0, 1)
}
