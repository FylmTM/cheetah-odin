// Whether pictures show what those that are kept do: `pictures <folder of the kept> <folder of the new> [--save]`. The kept ones are
// an eighth as wide and high, each point the mean of 64, and what differs is counted in those: another graphics card may round a point's color otherwise,
// and nobody sees it.
package pictures

import "core:fmt"
import "core:os"
import "core:strings"
import rl "vendor:raylib"

SMALLER :: 8
Point :: [3]u8

read :: proc(path: string) -> (points: []Point, width, height: int, ok: bool) {
	image := rl.LoadImage(fmt.ctprint(path))
	if image.data == nil do return
	rl.ImageFormat(&image, .UNCOMPRESSED_R8G8B8)
	width, height = int(image.width), int(image.height)
	return (cast([^]Point)image.data)[:width * height], width, height, true
}

reduced :: proc(points: []Point, width, height: int) -> []Point {
	w, h := width / SMALLER, height / SMALLER
	small := make([]Point, w * h)
	for y in 0 ..< h do for x in 0 ..< w {
		sum: [3]int
		for j in 0 ..< SMALLER do for i in 0 ..< SMALLER { p := points[(y * SMALLER + j) * width + x * SMALLER + i]; sum += {int(p.r), int(p.g), int(p.b)} }
		sum /= SMALLER * SMALLER
		small[y * w + x] = {u8(sum.r), u8(sum.g), u8(sum.b)}
	}
	return small
}

main :: proc() {
	rl.SetTraceLogLevel(.WARNING)
	kept_in, new_in := os.args[1], os.args[2]
	save := len(os.args) > 3 && os.args[3] == "--save"
	entries, err := os.read_all_directory_by_path(new_in if save else kept_in, context.allocator)
	compared, wrong := 0, 0
	if err == nil do for e in entries do if strings.has_suffix(e.name, ".png") {
		points, width, height, ok := read(fmt.tprintf("%s/%s", new_in, e.name))
		if !ok { fmt.printfln("%s: there's no such picture", e.name); wrong += 1; continue }
		small := reduced(points, width, height)
		w, h := width / SMALLER, height / SMALLER
		if save {
			if !os.exists(fmt.tprintf("%s/%s", kept_in, e.name)) do continue // Which ones is said by an empty file
			if !rl.ExportImage({raw_data(small), i32(w), i32(h), 1, .UNCOMPRESSED_R8G8B8}, fmt.ctprintf("%s/%s", kept_in, e.name)) do os.exit(1)
			continue
		}
		kept, kw, kh, there := read(fmt.tprintf("%s/%s", kept_in, e.name))
		if !there || kw != w || kh != h { fmt.printfln("%s: it's %dx%d, and the kept one is %dx%d", e.name, w, h, kw, kh); wrong += 1; continue }
		other := 0
		for p, i in small { d := [3]int{int(p.r), int(p.g), int(p.b)} - {int(kept[i].r), int(kept[i].g), int(kept[i].b)}; if max(abs(d.r), abs(d.g), abs(d.b)) > 24 do other += 1 }
		compared += 1
		share := f64(other) * 100 / f64(len(small))
		if share > 2 { fmt.printfln("%s: %.1f%% of it is another picture", e.name, share); wrong += 1 }
		else do fmt.printfln("%s: %.2f%% differs", e.name, share)
	}
	if !save && compared == 0 || wrong > 0 do os.exit(1)
}
