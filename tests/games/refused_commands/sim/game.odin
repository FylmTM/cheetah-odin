// Commands that the native side couldn't send: it says the match and the entity by `m` and `to`, and has to write each
// type. These are looked at once all else is right, so they have a simulation of their own.
package refused_commands

import "cheetah:sim"

@(singleton)
Log :: struct {
	sum: i32,
}

@(private)
Hidden :: enum {
	One,
	Two,
}

@(command)
takes_m :: proc(_: sim.Sender, m: i32, log: ^Log) {log.sum += m} 	//! a command's value can't be called m
@(command)
takes_to :: proc(_: sim.Sender, to: i32, log: ^Log) {log.sum += to} 	//! a command's value can't be called to
@(command)
takes_hidden :: proc(_: sim.Sender, what: Hidden, log: ^Log) {log.sum += i32(what)} 	//! Hidden is private
//odinfmt: disable
@(command)
takes_nameless :: proc(_: sim.Sender, at: struct {x, y: i32}, log: ^Log) {log.sum += at.x} //! name the type of at
//odinfmt: enable
@(command)
takes_all :: proc(_: sim.Sender, by: i32, log: ^Log) {log.sum += by}
