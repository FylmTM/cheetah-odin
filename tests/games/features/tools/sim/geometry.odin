// geometry through the generated bindings.
package features
import "cheetah:geometry"
import "cheetah:sim"

@(singleton)
Mesh_Info :: struct {
	triangles: i32,
}

@(on)
make_box :: proc(_: sim.Early_Spawned, _: sim.With(Main), info: ^Mesh_Info) {
	mesh: geometry.Mesh
	geometry.add_box(&mesh, {0, 0, 0}, {2, 4, 6})
	info.triangles = geometry.triangle_count(mesh)
}
