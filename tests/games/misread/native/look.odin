// A second file of the package, whose mistake is found as well.
package view

import game "game:sim"

// This file never names cheetah:match
look :: proc(m: ^Shown) {_ = every(m, game.Match)} 	//! and Match is a singleton
