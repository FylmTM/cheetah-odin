// navigation through the generated bindings.
package features
import "cheetah:navigation"
import "cheetah:sim"

@(component)
Navigator :: struct {
	mesh: navigation.Nav_Mesh,
}

@(system)
find_route :: proc(nav: Navigator) {
	corners: [dynamic][3]f32
	status := navigation.find_path(nav.mesh, {0, 0, 0}, {8, 0, 8}, -1, &corners)
}
