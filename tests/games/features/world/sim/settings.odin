// Match settings used in the documentation.
package features
import "cheetah:sim"

@(settings)
SETTINGS :: sim.Settings {
	prediction     = .Owned,
	host_migration = true,
}
