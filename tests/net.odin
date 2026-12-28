// Several machines in one match: programs that join each other on this computer.
package tests

import "../build"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "core:testing"
import "core:time"

// Several programs on this machine in one match over a poor network (tests/games/net/player): each guesses what the
// others do, and finds out that it was wrong. The second half has secrets, and players who come late and leave early.

POOR := []string{"--latency", "75", "--jitter", "18", "--loss", "5"}

Player :: struct {
	name:    string,
	process: os.Process,
	output:  string,
	numbers: map[string]int,
	code:    int,
}

join :: proc(t: ^testing.T, r: ^build.Rules, name: string, args: ..string) -> (p: Player) {
	p = {
		name   = name,
		output = fmt.aprintf("%s/%s.txt", r.out, name),
	}
	line := make([dynamic]string)
	append(&line, fmt.aprintf("%s/player%s", r.out, EXE), "--match", fmt.aprintf("%s/match", r.out))
	append(&line, ..args)
	append(&line, ..POOR)
	file, _ := os.open(p.output, {.Write, .Create, .Trunc, .Inheritable})
	defer os.close(file)
	e: os.Error
	p.process, e = os.process_start({command = line[:], stdout = file, stderr = file})
	if e != nil do testing.fail_now(t, fmt.aprintf("%s didn't start: %v", name, e))
	return
}

ended :: proc(t: ^testing.T, p: ^Player) {
	state, e := os.process_wait(p.process, 4 * time.Minute) // One that hangs. A busy machine takes a minute
	if e != nil {
		_ = os.process_kill(p.process)
		testing.fail_now(t, fmt.aprintf("%s goes on for ever:\n%s", p.name, read(t, p.output)))
	}
	p.code = state.exit_code
	for l in lines_of(read(t, p.output)) {
		if at := strings.index_byte(l, ' '); at > 0 {
			if n, ok := strconv.parse_int(l[at + 1:]); ok do p.numbers[l[:at]] = n
		}
	}
}

expect_player :: proc(t: ^testing.T, p: Player, ok: bool, what: string, loc := #caller_location) {
	testing.expectf(t, ok, "%s: %s\n%s", p.name, what, read(t, p.output), loc = loc)
}

// One that the program didn't print isn't 0: it's a check that checks nothing
number :: proc(t: ^testing.T, p: Player, name: string, loc := #caller_location) -> int {
	n, ok := p.numbers[name]
	testing.expectf(t, ok, "%s: it never says %s\n%s", p.name, name, read(t, p.output), loc = loc)
	return n
}

port :: proc() -> string {return fmt.aprint(20000 + time.tick_now()._nsec / 1000 % 20000)}

@(test)
net :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/net/.out/open", GAMES)
	// The same rules with no secrets: everyone's input goes to everyone, and all can record
	source := read(t, GAMES + "/net/sim/net.odin")
	open: strings.Builder
	for l in strings.split_lines(source) {
		if strings.contains(l, "sim.restrict(") ||
		   strings.contains(l, "seen: sim.Visibility") ||
		   strings.contains(l, "mine := ") ||
		   strings.has_suffix(l, "}, // SECRET") {
			continue
		}
		known, _ := strings.replace(l, ", seen) // SECRET", ")", 1)
		fmt.sbprintln(&open, known)
	}
	write(t, fmt.aprintf("%s/sim/net.odin", folder), strings.to_string(open))
	write(t, fmt.aprintf("%s/sim/devices.odin", folder), read(t, GAMES + "/net/sim/devices.odin"))
	write(t, fmt.aprintf("%s/player/main.odin", folder), read(t, GAMES + "/net/player/main.odin"))
	r, _ := rules_of(t, "net", folder)
	build_player(t, &r)

	at := port()
	recording :: proc(r: build.Rules, n: int) -> string {return fmt.aprintf("%s/%d.match", r.out, n)}
	host := join(t, &r, "host", "--host", at, "--frames", "900", "--record", recording(r, 1))
	guests := [2]Player{}
	for &g, i in guests {
		g = join(
			t,
			&r,
			fmt.aprintf("guest-%d", i + 1),
			"--connect",
			fmt.aprintf("127.0.0.1:%s", at),
			"--frames",
			"700",
			"--record",
			recording(r, i + 2),
		)
	}
	for &g in guests do ended(t, &g)
	ended(t, &host)
	expect_player(
		t,
		host,
		host.code == 0 && number(t, host, "present") == 3 && number(t, host, "guesses") == 0,
		"the host has them all, and never guessed",
	)
	expect_player(t, host, number(t, host, "screens") > 0, "it knows when a guest saw what they saw")
	for g in guests {
		expect_player(t, g, g.code == 0, "it ended as it should")
		expect_player(
			t,
			g,
			number(t, g, "ran_again") > 0 && number(t, g, "guesses") > 0,
			"it guessed wrong and ran ticks again",
		)
		expect_player(
			t,
			g,
			number(t, g, "resyncs") +
				number(t, g, "world_resends") +
				number(t, g, "repairs") +
				number(t, g, "disconnects") ==
			0,
			"its world came out as the server's",
		)
		expect_player(
			t,
			g,
			number(t, g, "shown_twice") == 0 && number(t, g, "verified_twice") == 0 && number(t, g, "shown") > 5,
			"a shown event is heard once, whatever was guessed",
		)
		expect_player(
			t,
			g,
			number(t, g, "1.aim") == 7 && number(t, g, "1.names") == 321,
			"a field that's `absolute` stays while its player is guessed",
		)
	}
	// All three recorded one match, tick by tick, and it comes out the same when it's played again
	said := cheetah(t, "replay", fmt.aprintf("-into:%s", r.out), recording(r, 1), recording(r, 2), recording(r, 3))
	testing.expectf(
		t,
		strings.count(said, "the same match") == 2 && strings.contains(said, "come out the same"),
		"%s",
		said,
	)
}

@(test)
secrets :: proc(t: ^testing.T) {
	context.allocator = kept()
	r, _ := rules_of(t, "net")
	build_player(t, &r)
	at := port()
	address := fmt.aprintf("127.0.0.1:%s", at)
	host := join(t, &r, "host", "--host", at, "--frames", "1500")
	stays := join(t, &r, "stays", "--connect", address, "--frames", "1100")
	leaves := join(t, &r, "leaves", "--connect", address, "--frames", "400")
	ended(t, &leaves)
	late := join(
		t,
		&r,
		"late",
		"--connect",
		address,
		"--frames",
		"400",
		"--record",
		fmt.aprintf("%s/secret.match", r.out),
	)
	ended(t, &late)
	ended(t, &stays)
	ended(t, &host)
	expect_player(t, late, late.code == 3, "a guest can't record a match with secrets")
	expect_player(
		t,
		host,
		host.code == 0 && number(t, host, "left") == 1,
		"who left is gone, and the host goes on without them",
	)
	expect_player(
		t,
		host,
		number(t, host, "hands") >= 3 &&
		number(t, host, "purses") == number(t, host, "hands") &&
		number(t, host, "guesses") == 0,
		"it has them all, and never guessed",
	)
	expect_player(t, host, number(t, host, "1.told") > 0, "@(on, each) came to a player from an event for all")
	for g in ([]Player{stays, leaves, late}) {
		expect_player(t, g, g.code == 0 || g.name == "late", "it ended as it should")
		expect_player(
			t,
			g,
			number(t, g, "hands") == 1 && number(t, g, "purses") == 1 && number(t, g, "strangers") == 0,
			"it's told its own hand and purse, and nobody else's",
		)
		// The server repairs what a guest guessed of secrets, and Cheetah can tell a shown event again after
		// that. Mostly it tells none, and on a busy machine some, but never more than there were repairs
		expect_player(
			t,
			g,
			number(t, g, "shown_twice") <= number(t, g, "repairs") && number(t, g, "shown") > 5,
			"a shown event is heard once",
		)
		expect_player(
			t,
			g,
			number(t, g, "verified_twice") == 0 && number(t, g, "verified") > 5 && number(t, g, "plain_verified") > 5,
			"so is every verified one",
		)
		expect_player(t, g, number(t, g, "sure") == 0, "the world that the server confirmed has no guess in it")
		// Only one that the world is still being sent to, piece by lost piece, doesn't run ahead
		expect_player(t, g, number(t, g, "ran_again") == 0 || number(t, g, "behind") > 100, "and it's behind")
		// The last can come in halves as it ends
		expect_player(t, g, number(t, g, "missed") <= 1, "neither event is heard without the other")
		expect_player(t, g, number(t, g, "disconnects") == 0, "it was never cut off")
	}
}

// A server without a player of its own makes a match for the first who comes, and others join it by its number
@(test)
dedicated :: proc(t: ^testing.T) {
	context.allocator = kept()
	folder := fmt.aprintf("%s/net/.out/served", GAMES)
	copy_files(t, GAMES + "/net/sim", fmt.aprintf("%s/sim", folder))
	copy_files(t, GAMES + "/net/player", fmt.aprintf("%s/player", folder))
	r, _ := rules_of(t, "net", folder)
	fine(t, &r, build.server(&r, nil))
	build_player(t, &r)

	at := port()
	output := fmt.aprintf("%s/server.txt", r.out)
	file, _ := os.open(output, {.Write, .Create, .Trunc, .Inheritable})
	defer os.close(file)
	environment, _ := os.environ(context.allocator)
	hidden := make([dynamic]string)
	append(&hidden, ..environment)
	append(&hidden, "PURR_HIDDEN=1") // For this machine alone. It ends by itself then
	server, e := os.process_start({
		command = {
			fmt.aprintf("%s/server/server%s", r.out, EXE),
			"--anonymous",
			"--udp-only",
			"--port",
			at,
			"--frames",
			"100000",
		},
		env     = hidden[:],
		stdout  = file,
		stderr  = file,
	})
	if e != nil do testing.fail_now(t, fmt.aprintf("the server didn't start: %v", e))
	defer {
		_ = os.process_kill(server)
		_, _ = os.process_wait(server)
	}
	says :: proc(t: ^testing.T, path, what: string) -> string {
		began := time.tick_now()
		for time.tick_since(began) < 30 * time.Second {
			for l in lines_of(read(t, path)) {
				if at := strings.index(l, what); at >= 0 do return l[at + len(what):]
			}
			time.sleep(20 * time.Millisecond)
		}
		testing.fail_now(t, fmt.aprintf("%s never says %s:\n%s", path, what, read(t, path)))
	}
	says(t, output, "listening on port")
	first := join(t, &r, "first", "--connect", fmt.aprintf("127.0.0.1:%s/0", at), "--frames", "900")
	second := join(t, &r, "second", "--connect", says(t, first.output, "room "), "--frames", "400")
	ended(t, &second)
	ended(t, &first)
	for p in ([]Player{first, second}) {
		expect_player(t, p, p.code == 0 && number(t, p, "present") == 2, "two are in the match")
		expect_player(
			t,
			p,
			number(t, p, "hands") == 1 && number(t, p, "strangers") == 0,
			"neither runs it, or sees more",
		)
	}
}

build_player :: proc(t: ^testing.T, r: ^build.Rules) {
	fine(
		t,
		r,
		build.check_native(r, fmt.aprintf("%s/player", r.collections["game"])) &&
		build.compile(r, {dev = true}, fmt.aprintf("%s/match", r.out)),
	)
	odin(t, r, "build", "player", fmt.aprintf("-out:%s/player%s", r.out, EXE))
}
