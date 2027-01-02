extends RefCounted
## Crawlspaces and cave floors have real form (slice 469): one mesh of low relief to an area, over the same flat
## colliders, with the colours its cells had.

## The singing cave's six holes in the wall have a floor board each; they are rock cells, not cells of the floor.
const NOOK_FLOORS: Dictionary[String, int] = {SingingCave.ID: 6}
const SOME: Array[String] = ["mine_crawl", "olympus_crawl", "polar_crawl", "colony_ruin", "vent_maze", SingingCave.ID]
## Every solid that does not follow from an area's map: furniture, shelves, counters and uneven ground, as
## measured in the game before the floor's code was changed (slice 595). Kind, middle, size in m and, where it
## is turned, its turn in radians. A drum's size is that of the box round it; a mesh has the bounds of its points.
## A fifth entry, true, means it is off until somebody comes there.
## Moving or adding a solid on purpose means changing its line here.
const FITTINGS: Dictionary[String, Array] = {
	"airing_cupboard": [
		["mesh", Vector3(-7.58, 0.125, 2.837), Vector3(8.483, 0.37, 7.111)],
		["mesh", Vector3(8.46, 0.22, 3.25), Vector3(9.941, 0.56, 5.792)],
		["box", Vector3(3.966, 0.255, 0.034), Vector3(2.722, 0.75, 1.182)],
		["box", Vector3(-7.998, 0.285, -9.778), Vector3(3.272, 0.65, 0.677)],
	],
	"circus_tank": [
		["box", Vector3(0, 1, -0.55), Vector3(13.4, 2, 1.4)],
		["box", Vector3(-4.9, 0.6, 0.72), Vector3(0.8, 1.2, 0.62)],
		["box", Vector3(2, 0.7, 2), Vector3(0.45, 1.4, 0.45)],
		["box", Vector3(4.86, 0.7, 2), Vector3(0.72, 1.4, 1.3)],
		["box", Vector3(6, 0.7, 2), Vector3(0.45, 1.4, 0.45), Vector3.ZERO, true],
		["box", Vector3(-1.9, 0.46, 4.9), Vector3(2.66, 0.92, 0.5), Vector3.ZERO, true],
		["box", Vector3(1.9, 0.46, 4.9), Vector3(2.66, 0.92, 0.5), Vector3.ZERO, true],
		["box", Vector3(-1.9, 0.46, 6.3), Vector3(2.66, 0.92, 0.5), Vector3.ZERO, true],
		["box", Vector3(1.9, 0.46, 6.3), Vector3(2.66, 0.92, 0.5), Vector3.ZERO, true],
		["box", Vector3(-4.2, 0.5, 3.4), Vector3(3.2, 1, 0.6), Vector3.ZERO, true],
		["box", Vector3(2.4, 0.8, 0.9), Vector3(0.45, 1.6, 0.45), Vector3.ZERO, true],
	],
	"deep_lockers": [
		["box", Vector3(6, 0, 0), Vector3(2, 1, 2)],
		["box", Vector3(6, 0, -2), Vector3(2, 1, 2)],
		["drum", Vector3(10, 0.8, 0), Vector3(1.74, 1.6, 1.74)],
		["box", Vector3(-8, 0.8, -8), Vector3(1.84, 1.6, 0.72)],
		["box", Vector3(-6, 0.8, 8.45), Vector3(1.1, 1.6, 0.35)],
		["box", Vector3(-4, 0.8, -6), Vector3(1.84, 1.6, 0.72)],
		["drum", Vector3(2, 0.8, -4), Vector3(1.74, 1.6, 1.74)],
	],
	"elevator_f1": [
		["box", Vector3(-4, 1.22, -3.74), Vector3(2.6, 2.44, 0.5)],
		["box", Vector3(-3.55, 0.415, 2.75), Vector3(3.08, 0.83, 1.27)],
		["box", Vector3(4.2, 0.415, 2.2), Vector3(3.08, 0.83, 1.27), Vector3(0, -3.142, 0)],
		["box", Vector3(1, 1.075, -0.9), Vector3(3.6, 2.15, 1.45)],
		["box", Vector3(-1.35, 0.3, -0.35), Vector3(0.84, 0.6, 0.38), Vector3(0, 0.5, 0)],
	],
	"elevator_f2": [
		["box", Vector3(-5.75, 0.52, -3.95), Vector3(0.98, 1.04, 0.98), Vector3(0, -1.05, 0)],
		["box", Vector3(-5.6, 0.52, -1.1), Vector3(0.98, 1.04, 0.98), Vector3(0, -2.1, 0)],
		["box", Vector3(-4.15, 0.52, 1.2), Vector3(0.98, 1.04, 0.98), Vector3(0, 1.571, 0)],
		["box", Vector3(-1.15, 0.52, 1.2), Vector3(0.98, 1.04, 0.98), Vector3(0, -1.571, 0)],
		["box", Vector3(-1.2, 0.3, -0.1), Vector3(0.66, 0.6, 0.66)],
		["box", Vector3(3, 0.725, -0.71), Vector3(1.6, 1.45, 0.82)],
		["box", Vector3(1.175, 0.725, -1.16), Vector3(0.15, 1.45, 0.48)],
		["box", Vector3(1.35, 0.725, -1.16), Vector3(0.2, 1.45, 0.68)],
		["box", Vector3(1.6, 0.725, -1.115), Vector3(0.3, 1.45, 0.89)],
		["box", Vector3(1.9, 0.725, -0.965), Vector3(0.3, 1.45, 0.97)],
		["box", Vector3(2.125, 0.725, -0.82), Vector3(0.15, 1.45, 0.84)],
		["box", Vector3(4.4, 0.725, -1.115), Vector3(0.3, 1.45, 0.89)],
		["box", Vector3(4.65, 0.725, -1.16), Vector3(0.2, 1.45, 0.68)],
		["box", Vector3(4.825, 0.725, -1.16), Vector3(0.15, 1.45, 0.48)],
		["box", Vector3(3.875, 0.725, -0.82), Vector3(0.15, 1.45, 0.84)],
		["box", Vector3(4.1, 0.725, -0.965), Vector3(0.3, 1.45, 0.97)],
		["box", Vector3(-8.775, 1.325, -2.84), Vector3(4.32, 2.65, 0.45), Vector3(0, 1.571, 0)],
		["box", Vector3(2.34, 0.96, -4.755), Vector3(2.22, 1.92, 0.49)],
		["box", Vector3(-3.75, 0.805, -0.2), Vector3(0.48, 1.61, 0.48)],
		["box", Vector3(-2.6, 0.4, -0.1), Vector3(1.62, 0.8, 0.94)],
		["box", Vector3(-2.3, 1.08, -4.73), Vector3(2, 2.16, 0.54)],
	],
	"elevator_f3": [
		["box", Vector3(3, 0.45, -1), Vector3(2.76, 0.9, 0.9)],
		["box", Vector3(-6.77, 1.215, -1.86), Vector3(4.24, 2.43, 0.46), Vector3(0, 1.571, 0)],
	],
	"elevator_f4": [
		["box", Vector3(-6.52, 0.935, -1.55), Vector3(2.24, 1.87, 0.68), Vector3(0, 1.571, 0)],
		["box", Vector3(1, 0.63, -0.825), Vector3(0.8, 1.26, 1.15)],
		["box", Vector3(0.175, 0.63, -0.68), Vector3(0.85, 1.26, 1.12)],
		["box", Vector3(1.825, 0.63, -0.68), Vector3(0.85, 1.26, 1.12)],
		["box", Vector3(-4, 1.165, -3.81), Vector3(2.5, 2.33, 0.38)],
	],
	"elevator_f5": [
		["box", Vector3(-4, 1.65, -3.5), Vector3(1.4, 3.3, 0.9)],
		["box", Vector3(-3.83, 1.65, -2.975), Vector3(0.94, 3.3, 0.15)],
		["box", Vector3(-3.88, 1.65, -2.845), Vector3(0.84, 3.3, 0.11)],
		["box", Vector3(-4, 1.65, -2.735), Vector3(0.6, 3.3, 0.11)],
		["box", Vector3(3, 0.82, -1.1), Vector3(2.76, 1.64, 0.86)],
	],
	"elevator_top": [
		["box", Vector3(4, 0.505, -1.2), Vector3(1.74, 1.01, 2.14)],
		["box", Vector3(-4.75, 0.3, -0.62), Vector3(0.66, 0.6, 0.66), Vector3(0, -1.571, 0)],
		["box", Vector3(-3.5, 0.615, -3.66), Vector3(0.96, 1.23, 0.68)],
		["box", Vector3(-4.95, 0.805, -2.98), Vector3(0.48, 1.61, 0.48)],
		["box", Vector3(-4.35, 0.4, -1.85), Vector3(1.62, 0.8, 0.94), Vector3(0, -1.571, 0)],
		["box", Vector3(-6.782, 1.435, -1.86), Vector3(4.28, 2.87, 0.435), Vector3(0, 1.571, 0)],
	],
	"hairbreadth": [
		["box", Vector3(-10.3, 0.8, 2.3), Vector3(0.95, 1.6, 1.5)],
		["drum", Vector3(5, 0.8, 0), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(3, 0.8, -4), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(-1, 0.8, -4), Vector3(0.8, 1.6, 0.8)],
	],
	"lower_gallery": [
		["box", Vector3(2, 0.8, 0), Vector3(2, 1.6, 2)],
		["box", Vector3(0, 0.8, 0), Vector3(2, 1.6, 2)],
		["box", Vector3(0, 0.8, 2), Vector3(2, 1.6, 2)],
	],
	"maybe_yard": [
		["drum", Vector3(9.92, 0.8, -9.58), Vector3(1.06, 1.6, 1.06)],
		["box", Vector3(10.22, 0.8, -10.12), Vector3(1.34, 1.6, 0.58)],
		["drum", Vector3(-16.5, 0.8, -2.6), Vector3(0.68, 1.6, 0.68)],
		["box", Vector3(1.15, 0.8, 1.15), Vector3(1.2, 1.6, 1.1)],
		["box", Vector3(6, 0.8, -6), Vector3(1.96, 1.6, 1.96)],
		["box", Vector3(8, 0.8, -10.7), Vector3(5.2, 1.6, 0.56)],
		["box", Vector3(11.3, 0.8, -2.3), Vector3(0.95, 1.6, 0.46)],
		["drum", Vector3(13.2, 0.8, -2), Vector3(1.96, 1.6, 1.96)],
		["box", Vector3(14, 0.8, 2), Vector3(1.96, 1.6, 1.96)],
		["drum", Vector3(15.6, 0.8, -2), Vector3(1.96, 1.6, 1.96)],
		["box", Vector3(16, 0.8, 2), Vector3(1.96, 1.6, 1.96)],
		["drum", Vector3(-13, 0.8, -3), Vector3(2.36, 1.6, 2.36)],
		["drum", Vector3(-5.5, 0.8, 9.8), Vector3(2.18, 1.6, 2.18)], ["drum", Vector3(-2.6, 0.8, 9.8), Vector3(0.84, 1.6, 0.84)],
		["box", Vector3(-2, 0.8, -6), Vector3(1.96, 1.6, 1.96)],
		["box", Vector3(-0.35, 0.8, 0.35), Vector3(2.4, 1.6, 1.4)],
		["drum", Vector3(-0.45, 0.8, 1.85), Vector3(1.6, 1.6, 1.6)],
	],
	"nearly": [
		["drum", Vector3(-5, 0.8, -2), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(-9, 0.8, 4), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(5, 0.8, -2), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(9, 0.8, -2), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(3, 0.8, 4), Vector3(0.8, 1.6, 0.8)],
		["drum", Vector3(9, 0.8, 4), Vector3(1.1, 1.6, 1.1)],
	],
	"number_nought": [
		["box", Vector3(10, 0.8, -3), Vector3(1.8, 1.6, 1.28)],
		["box", Vector3(11.41, 0.8, -3), Vector3(1, 1.6, 1.24)],
		["box", Vector3(9, 0.8, 5), Vector3(4, 1.6, 4)],
	],
	"relay_hut": [
		["box", Vector3(-4.254, 0.445, -2.044), Vector3(1.519, 0.91, 2.657)],
		["box", Vector3(-4.441, 0.435, 1.813), Vector3(0.913, 0.91, 0.941)],
		["box", Vector3(-1.96, 0.78, -2.997), Vector3(2.43, 1.6, 0.904)],
		["box", Vector3(-0.016, 0.47, 0.479), Vector3(1.686, 1.01, 1.403)],
		["box", Vector3(4.22, 0.398, -2.458), Vector3(1.157, 0.855, 0.988)],
	],
	"umbra_flag": [
		["mesh", Vector3(0.0, 1.343, 0.0), Vector3(94.673, 3.728, 94.673)],
		["box", Vector3(0.0, 1.313, 0.0), Vector3(0.7, 2.0, 0.7)],
		["box", Vector3(-3.041, 1.124, -3.041), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.356, 0.0)],
		["box", Vector3(-1.814, 1.15, -3.899), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.502, 0.0)],
		["box", Vector3(-3.899, 1.05, -1.814), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.211, 0.0)],
		["box", Vector3(-0.367, 1.129, -4.284), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.645, 0.0)],
		["box", Vector3(-4.284, 0.995, -0.367), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.067, 0.0)],
		["box", Vector3(1.125, 1.121, -4.15), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.785, 0.0)],
		["box", Vector3(-4.15, 1.016, 1.125), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -1.927, 0.0)],
		["box", Vector3(2.48, 1.169, -3.513), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -2.917, 0.0)],
		["box", Vector3(-3.513, 1.091, 2.48), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -1.796, 0.0)],
		["box", Vector3(3.534, 1.25, -2.45), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -3.034, 0.0)],
		["box", Vector3(-2.45, 1.146, 3.534), Vector3(0.9, 1.9, 0.9), Vector3(0.0, -1.678, 0.0)],
		["box", Vector3(6.0, 0.725, 4.0), Vector3(1.75, 1.45, 2.4)],
	],
	"umbra_ledge": [
		["box", Vector3(-10, 0.8, -6), Vector3(2, 1.5, 2)],
		["box", Vector3(-10, 1.196, -4), Vector3(2, 1.5, 2)],
		["box", Vector3(-10, 0.589, -2), Vector3(2, 1.5, 2)],
		["box", Vector3(-10, 1.169, 0), Vector3(2, 1.5, 2)],
		["box", Vector3(-10, 0.339, 2), Vector3(2, 1.5, 2)],
		["box", Vector3(-10, 0.505, 4), Vector3(2, 1.5, 2)],
		["box", Vector3(-10, 0.047, 6), Vector3(2, 1.5, 2)],
		["box", Vector3(-8, 0.829, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(-8, 0.884, -6), Vector3(2, 1.5, 2)],
		["box", Vector3(-8, 0.336, 6), Vector3(2, 1.5, 2)],
		["box", Vector3(-8, 0.112, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 1.245, -6), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 0.347, -4), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 0.208, -2), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 0.8, 0), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 0.443, 2), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 0.571, 4), Vector3(2, 1.5, 2)],
		["box", Vector3(10, 0.273, 6), Vector3(2, 1.5, 2)],
		["box", Vector3(-6, 0.681, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(-6, 0.068, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(-4, 0.851, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(-4, -0.03, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(-2, 0.502, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(-2, 0.207, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(0, 0.569, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(0, 0.112, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(2, 0.302, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(2, 0.004, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(4, 0.79, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(4, -0.005, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(6, 0.627, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(6, -0.09, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(8, 0.503, -8), Vector3(2, 1.5, 2)],
		["box", Vector3(8, 1.119, -6), Vector3(2, 1.5, 2)],
		["box", Vector3(8, 0.294, 6), Vector3(2, 1.5, 2)],
		["box", Vector3(8, 0.09, 8), Vector3(2, 1.5, 2)],
		["box", Vector3(-7.068, 1.216, -1.868), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-7.23, 0.636, -0.441), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-5.67, 1.14, -6.205), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(-6.279, 1.103, -3.2), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-6.749, 0.858, 0.954), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-5.668, 0.765, 2.193), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-3.146, 0.756, -5.125), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-4.05, 1.14, -6.346), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(-4.931, 0.702, -4.319), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-3.35, 0.81, 2.05), Vector3(3.38, 0.62, 0.76)],
		["box", Vector3(-4.084, 0.802, 3.166), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-1.081, 0.724, -5.546), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-2.43, 1.14, -6.441), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(-2.137, 0.285, 3.787), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(-0.81, 1.14, -6.488), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(0.81, 1.14, -6.488), Vector3(1.64, 1.18, 0.14)],
		["mesh", Vector3(0, -1.942, 0), Vector3(22.658, 6.274, 17.799)],
		["box", Vector3(0, 0.595, 6), Vector3(0.2, 1.31, 0.24)],
		["box", Vector3(1.081, 0.94, -5.546), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(2.43, 1.14, -6.441), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(2.137, 0.292, 3.787), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(1.26, 0.728, 6.22), Vector3(0.2, 1.31, 0.24)],
		["box", Vector3(2.52, 1.028, 6.44), Vector3(0.2, 1.31, 0.24)],
		["box", Vector3(3.146, 0.84, -5.125), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(4.05, 1.14, -6.346), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(4, 1.605, -4), Vector3(0.22, 2.5, 0.22)],
		["box", Vector3(4.931, 0.98, -4.319), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(3.35, 0.81, 2.05), Vector3(3.38, 0.62, 0.76)],
		["box", Vector3(4.084, 0.712, 3.166), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(5.67, 1.14, -6.205), Vector3(1.64, 1.18, 0.14)],
		["box", Vector3(6.279, 0.753, -3.2), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(6.749, 0.741, 0.954), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(5.668, 0.885, 2.193), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(7.068, 0.9, -1.868), Vector3(0.33, 0.65, 0.33)],
		["box", Vector3(7.23, 0.824, -0.441), Vector3(0.33, 0.65, 0.33)],
	],
	"umbra_stone_e": [
		["mesh", Vector3(0, 2.12, 0), Vector3(94.673, 4.24, 94.673)],
		["box", Vector3(2, 0.885, -2.65), Vector3(0.5, 1.2, 0.3)],
		["box", Vector3(6, 0.725, 4), Vector3(1.75, 1.45, 2.4)],
	],
	"umbra_stone_n": [
		["mesh", Vector3(0, 1.388, 0), Vector3(94.673, 2.776, 94.673)],
		["box", Vector3(2, 0.885, -2.65), Vector3(0.5, 1.2, 0.3)],
		["box", Vector3(6, 0.725, 4), Vector3(1.75, 1.45, 2.4)],
	],
	"umbra_stone_s": [
		["mesh", Vector3(0, 1.343, 0), Vector3(94.673, 3.728, 94.673)],
		["box", Vector3(2, 0.885, -2.65), Vector3(0.5, 1.2, 0.3)],
		["box", Vector3(6, 0.725, 4), Vector3(1.75, 1.45, 2.4)],
	],
	"white_walk": [
		["mesh", Vector3(0, 2.386, 0), Vector3(115.68, 4.773, 115.68)],
		["box", Vector3(-15.004, 0.675, 15.989), Vector3(0.944, 1.394, 0.758)],
		["box", Vector3(15.986, 0.003, -15.304), Vector3(3.301, 4.805, 1.527)],
		["box", Vector3(16.899, 0.675, 16.012), Vector3(0.898, 1.385, 0.795)],
		["box", Vector3(-14.027, 0.003, -17.258), Vector3(3.447, 4.805, 1.302)],
		["box", Vector3(-14.999, 0.675, -13.963), Vector3(0.636, 1.35, 0.297)],
		["box", Vector3(-0.002, 0.92, -13.229), Vector3(1.906, 2.14, 1.141)],
	],
	"winter_garden": [
		["drum", Vector3(7, 0.8, 4.4), Vector3(1.36, 1.6, 1.36)],
		["drum", Vector3(8.35, 0.8, 3.4), Vector3(0.62, 1.6, 0.62)],
		["box", Vector3(10, 0.8, 2), Vector3(1.96, 1.6, 1.96)],
		["drum", Vector3(10.28, 0.8, 3.44), Vector3(0.62, 1.6, 0.62)],
		["drum", Vector3(-2, 0.8, -8.5), Vector3(0.36, 1.6, 0.36)],
	],
}


## The meshes CrawlGround makes for an area.
func _laid(area: WalkArea) -> Node3D:
	var root := Node3D.new()
	CrawlGround.lay(root, area, StandardMaterial3D.new())
	return root


func _arrays(root: Node3D, called: String) -> Array:
	return ((root.get_node(called) as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)


func _cell_of(area: WalkArea, at: Vector3) -> Vector2i:
	var from: Vector3 = at - area.cell_to_world(Vector2i.ZERO)
	return Vector2i(roundi(from.x / WalkArea.CELL_M), roundi(from.z / WalkArea.CELL_M))


# These rooms build their own terrain. Check the surface under every cell against
# the real support, including raised ground where a flat cave floor would float.
func _own_ground(area: WalkArea, called: String) -> String:
	var flat: bool = area.id in [RelayHut.ID, CircusTank.ID, Hairbreadth.ID, TowerTop.ID, Nearly.ID]
	var previous: String = WalkAreaScene.area_id
	var arrival: Vector2i = WalkAreaScene.arrive_cell
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate()
	WalkAreaScene.area_id = area.id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var ground := scene.find_child(called, true, false) as MeshInstance3D
	var drawn := TriangleMesh.new()
	var support := TriangleMesh.new()
	var supported: bool = false
	for part: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		if part.shape is BoxShape3D and part.get_parent().name == "Floor":
			supported = is_zero_approx(part.global_position.y + (part.shape as BoxShape3D).size.y * 0.5)
		if part.shape is ConcavePolygonShape3D and part.get_parent() is StaticBody3D:
			supported = true
			support.create_from_faces(part.global_transform * (part.shape as ConcavePolygonShape3D).get_faces())
	var laid: bool = ground != null and ground.mesh != null
	if laid:
		drawn.create_from_faces(ground.global_transform * ground.mesh.get_faces())
	scene.free()
	WalkAreaScene.area_id = previous
	WalkAreaScene.arrive_cell = arrival
	if not laid or not supported:
		return "Missing floor " + area.id
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if area.is_solid(cell):
				continue
			var ray: Vector3 = area.cell_to_world(cell) + (Vector3(0.013, 0.04, 0.017) if flat else Vector3.UP * 5.0)
			var hit: Dictionary = drawn.intersect_ray(ray, Vector3.DOWN)
			var at: float = 0.0
			if not flat:
				var base: Dictionary = support.intersect_ray(ray, Vector3.DOWN)
				if base.is_empty():
					return "%s lacks support at %s" % [area.id, cell]
				at = base.position.y
			if hit.is_empty() or absf(hit.position.y - at) > 0.04:
				return "%s has a gap at %s" % [area.id, cell]
	return ""


func _floor_name(id: String) -> String:
	if UmbraStone.post_of(id) > 0:
		return "Ground"
	if id == WhiteWalk.ID:
		return "CrawlGroundSastrugi"
	if id == RelayHut.ID:
		return "CrawlGroundBoards"
	if id == CircusTank.ID:
		return "Ring"
	if id in [Hairbreadth.ID, TowerTop.ID, Nearly.ID]:
		return "Solid"
	return "CrawlGround"


func test_ground_is_low_where_people_walk() -> String:
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var skin: String = _floor_name(id)
		if skin != "CrawlGround":
			var problem: String = _own_ground(area, skin)
			if problem != "":
				return problem
		var root: Node3D = _laid(area)
		if skin in ["Ground", "Ring"]:
			if root.get_child_count() != 0:
				root.free()
				return "Two ground builders in " + id
			root.free()
			continue
		var points: PackedVector3Array = _arrays(root, "CrawlGround")[Mesh.ARRAY_VERTEX]
		root.free()
		var seen: Dictionary[Vector2i, bool] = {}
		for at: Vector3 in points:
			var cell: Vector2i = _cell_of(area, at)
			var kind: String = area.char_at(cell)
			var off: Vector3 = (at - area.cell_to_world(cell)).abs()
			# The edge strip belongs to the walls' feet and their stones; a body's middle never comes there.
			if kind in [WalkArea.WALL, WalkArea.LEDGE, WalkArea.RUBBLE] or maxf(off.x, off.z) > 1.0 - CrawlGround.EDGE_M:
				continue
			seen[cell] = true
			if at.y < -0.04 or at.y > 0.04:
				return "%s has ground at %.3f m in cell %s" % [id, at.y, cell]
		var blast: Array = area.blast.get("cells", [])
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if not seen.has(cell) and cell not in blast and area.char_at(cell) not in [WalkArea.WALL, WalkArea.LEDGE, WalkArea.RUBBLE] and not CrawlGround.is_laid_floor(area, cell):
					return "%s has no ground in cell %s" % [id, cell]
	return ""


## Rooms with their own cutaway walls get floor and nothing else: no rock round them, no stones on the boards.
func test_rooms_with_own_walls_get_no_rock() -> String:
	for id: String in [MaybeShed.ID, BShift.ID, QuietHouse.ID, BurrowEnd.ID]:
		var root: Node3D = _laid(WalkArea.get_area(id))
		var arrays: Array = _arrays(root, "CrawlGround")
		root.free()
		for at: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			if at.y > 0.04:
				return "%s has something %.2f m high on its floor" % [id, at.y]
		for tint: Color in arrays[Mesh.ARRAY_COLOR]:
			if tint.a > 0.0:
				return "%s has rock in its floor" % id
	return ""


## An area as the game builds it. The caller frees it and puts the area's id back.
func _built(id: String) -> WalkAreaScene:
	WalkAreaScene.area_id = id
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


func _solid(kind: String, at: Vector3, size: Vector3, turn: Vector3 = Vector3.ZERO, off: bool = false, layer: int = 1, clicks: bool = true) -> Dictionary:
	return {"kind": kind, "at": at, "size": size, "turn": Basis.from_euler(turn), "off": off, "layer": layer, "clicks": clicks}


## Every solid of an area as it was built, from the live scene.
func _solids(scene: WalkAreaScene) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for part: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		var body := part.get_parent() as StaticBody3D
		if body == null:
			continue
		var kind: String = "no shape"
		var at: Vector3 = part.global_position
		var size := Vector3.ZERO
		if part.shape is BoxShape3D:
			kind = "box"
			size = (part.shape as BoxShape3D).size
		elif part.shape is CylinderShape3D:
			var drum := part.shape as CylinderShape3D
			kind = "drum"
			size = Vector3(drum.radius * 2.0, drum.height, drum.radius * 2.0)
		elif part.shape is ConcavePolygonShape3D:
			var faces: PackedVector3Array = (part.shape as ConcavePolygonShape3D).get_faces()
			var bounds := AABB(faces[0], Vector3.ZERO)
			for point: Vector3 in faces:
				bounds = bounds.expand(point)
			kind = "mesh"
			at = part.global_transform * bounds.get_center()
			size = bounds.size
		elif part.shape != null:
			kind = part.shape.get_class()
		var one: Dictionary = _solid(kind, at, size, Vector3.ZERO, part.disabled, body.collision_layer, body.input_ray_pickable)
		one["turn"] = part.global_basis.orthonormalized()
		found.append(one)
	return found


## Every solid an area should have, from its map and FITTINGS and never from a built scene. `opened`: its doors
## stand open and its flood is drained. An opened door's shape is off; a drained flood's body is on no layer.
func _wanted_solids(area: WalkArea, opened: bool) -> Array[Dictionary]:
	var wanted: Array[Dictionary] = []
	for row: Array in FITTINGS.get(area.id, []):
		# A click goes past the elevator's furniture and the circus net to the station behind it.
		wanted.append(_solid(row[0], row[1], row[2], row[3] if row.size() > 3 else Vector3.ZERO, row.size() > 4 and row[4], 1, not ElevatorRooms.has(area.id) and area.id != CircusTank.ID))
	if area.id == UmbraLedge.ID:
		return wanted  # Its slope is a solid of its own and its walls stand on it, so all of them are listed.
	wanted.append(_solid("box", Vector3(0.0, -0.5, 0.0), Vector3(area.width() * 2.0 + 2.0, 1.0, area.height() * 2.0 + 2.0)))
	# These two draw their own ground, over walls that nobody sees and that a click goes through.
	var bare: bool = area.id in [WhiteWalk.ID, RelayHut.ID]
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var at: Vector3 = area.cell_to_world(cell)
			if bare:
				if area.is_solid(cell):
					wanted.append(_solid("box", at + Vector3.UP, Vector3(2.0, 2.0, 2.0), Vector3.ZERO, false, 1, false))
				continue
			var solid: bool = area.char_at(cell) in [WalkArea.RUBBLE, "F"]
			for side: Vector2i in CrawlGround.AROUND if area.char_at(cell) == WalkArea.WALL else [] as Array[Vector2i]:
				solid = solid or area.char_at(cell + side) != WalkArea.WALL
			if solid:
				var drained: bool = opened and area.char_at(cell) == "F"
				wanted.append(_solid("box", at + Vector3.UP * 0.75, Vector3(2.0, 1.5, 2.0), Vector3.ZERO, false, 0 if drained else 1))
	for door: Dictionary in area.doors:
		wanted.append(_solid("box", area.cell_to_world(door["cell"]) + Vector3.UP * 0.75, Vector3(2.0, 1.5, 2.0), Vector3.ZERO, opened))
	return wanted


func _alike(one: Dictionary, other: Dictionary) -> bool:
	for key: String in ["kind", "off", "layer", "clicks"]:
		if one[key] != other[key]:
			return false
	for axis: int in 3:
		if ((one["turn"] as Basis)[axis] - (other["turn"] as Basis)[axis]).length() > 0.005:
			return false
	return (one["at"] as Vector3).distance_to(other["at"]) < 0.005 and (one["size"] as Vector3).distance_to(other["size"]) < 0.005


## Pairs what is there with what should be there, one to one. "" is a full match.
func _solids_problem(scene: WalkAreaScene, area: WalkArea, opened: bool) -> String:
	var missing: Array[Dictionary] = _wanted_solids(area, opened)
	var extra: Array[String] = []
	for one: Dictionary in _solids(scene):
		var match_at: int = -1
		for i: int in missing.size():
			if _alike(one, missing[i]):
				match_at = i
				break
		if match_at >= 0:
			missing.remove_at(match_at)
		else:
			extra.append("%s at %s cell %s" % [one, one["at"], _cell_of(area, one["at"])])
	if missing.is_empty() and extra.is_empty():
		return ""
	return "%s, doors %s: %d solids are missing, first %s; %d should not be there, first %s" % [area.id, "open" if opened else "shut", missing.size(), missing.slice(0, 1), extra.size(), extra.slice(0, 1)]


## Every solid of every area, by place, size, turn, layer and whether it is switched off: on arrival, and again
## with the doors open. A solid too many could shut a hatch with nothing to see there.
func test_every_area_has_its_own_solids() -> String:
	var previous: String = WalkAreaScene.area_id
	var states: Dictionary = GameState.walk_areas
	var problem: String = ""
	var opened: int = 0
	var drained: int = 0
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		GameState.walk_areas = {}
		var scene: WalkAreaScene = _built(id)
		problem = _solids_problem(scene, area, false)
		var doors: Array[String] = []
		for door: Dictionary in area.doors:
			doors.append(str(door["id"]))
		opened += doors.size()
		if area.flood_gate != "":
			drained += 1
			if area.flood_gate not in doors:
				doors.append(area.flood_gate)
		if problem == "" and not doors.is_empty():
			GameState.walk_areas = {id: {"solved": doors}}
			scene.refresh()
			problem = _solids_problem(scene, area, true)
		scene.free()
		if problem != "":
			break
	GameState.walk_areas = states
	WalkAreaScene.area_id = previous
	if problem == "" and (opened == 0 or drained == 0):
		return "%d doors and %d floods were opened" % [opened, drained]
	return problem


## Loose floor tiles: a flat box as wide as a cell, lying in the floor.
func _tiles(scene: WalkAreaScene) -> int:
	var tiles: int = 0
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var box: Vector3 = part.mesh.get_aabb().size if part.mesh != null else Vector3.ZERO
		if absf(box.x - WalkArea.CELL_M) < 0.01 and absf(box.z - WalkArea.CELL_M) < 0.01 and box.y < 0.12 and absf(part.global_position.y) < 0.06:
			tiles += 1
	return tiles


## The game lays each area's floor once, as one mesh with no loose tile, and it covers every cell: level ground
## where people walk, the grate where the vent blasts, a drop under a ledge.
func test_one_floor_covers_every_cell() -> String:
	var previous: String = WalkAreaScene.area_id
	var problem: String = ""
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var called: String = _floor_name(id)
		var scene: WalkAreaScene = _built(id)
		var floors: Array[Node] = scene.find_children(called if called != "CrawlGround" else "CrawlGround*", "MeshInstance3D", true, false)
		var tiles: int = _tiles(scene)
		if floors.size() != 1 or tiles != NOOK_FLOORS.get(id, 0):
			problem = "%s has %d floor meshes and %d loose tiles" % [id, floors.size(), tiles]
		elif id == UmbraLedge.ID:
			problem = _own_ground(area, called)  # A slope: measured against the ground that carries the walker.
		elif called == "CrawlGround":
			problem = _floor_gap(scene, floors[0] as MeshInstance3D, area)
		scene.free()
		if problem != "":
			break
	WalkAreaScene.area_id = previous
	return problem


## The first cell the drawn floor leaves open, asked at its middle and half a meter to each side.
func _floor_gap(scene: WalkAreaScene, ground: MeshInstance3D, area: WalkArea) -> String:
	var faces: PackedVector3Array = ground.global_transform * ground.mesh.get_faces()
	var grate := scene.find_child("CrawlGrate", true, false) as MeshInstance3D
	if grate != null:
		faces.append_array(grate.global_transform * grate.mesh.get_faces())
	var drawn := TriangleMesh.new()
	drawn.create_from_faces(faces)
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var kind: String = area.char_at(cell)
			if kind == WalkArea.WALL:
				continue
			for off: Vector3 in [Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]:
				# A little beside the middle, so that no ray runs down a seam between two triangles.
				var hit: Dictionary = drawn.intersect_ray(area.cell_to_world(cell) + off + Vector3(0.013, 5.0, 0.017), Vector3.DOWN)
				if hit.is_empty():
					return "%s has no floor in cell %s (%s)" % [area.id, cell, kind]
				var high: float = (hit.position as Vector3).y
				if kind == WalkArea.LEDGE and off == Vector3.ZERO and high > -0.5:
					return "%s has no drop in cell %s, but ground at %.3f m" % [area.id, cell, high]
				if kind not in [WalkArea.LEDGE, WalkArea.RUBBLE] and absf(high) > 0.05:
					return "%s has its floor at %.3f m in cell %s" % [area.id, high, cell]
	return ""


## The cells a merged mesh covers, from the middles of its triangles.
func _covers(scene: Node, called: String, area: WalkArea) -> Array[Vector2i]:
	var part := scene.find_child(called, true, false) as MeshInstance3D
	var cells: Array[Vector2i] = []
	if part == null:
		return cells
	var arrays: Array = (part.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in range(0, index.size(), 3):
		var cell: Vector2i = _cell_of(area, (points[index[i]] + points[index[i + 1]] + points[index[i + 2]]) / 3.0)
		if cell not in cells:
			cells.append(cell)
	cells.sort()
	return cells


## Water, glowing cracks and the vent blast's grate lie on the cells that had them, and nowhere else.
func test_water_cracks_and_grate_are_where_they_belong() -> String:
	var previous := WalkAreaScene.area_id
	var problem: String = ""
	var met: Dictionary[String, bool] = {}
	for id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(id)
		var wanted: Dictionary[String, Array] = {"CrawlWater": [], "CrawlCracks": [], "CrawlGrate": area.blast.get("cells", []).duplicate()}
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				var kind: String = area.char_at(cell)
				if kind == WalkArea.WALL or kind == "F" or cell in wanted.CrawlGrate:
					continue
				if kind == "~" or (kind == WalkArea.LEDGE and not area.theme.is_empty()):
					wanted.CrawlWater.append(cell)
				elif area.theme.has("cracks") and (x + y) % 3 == 0:
					wanted.CrawlCracks.append(cell)
		var scene: WalkAreaScene = _built(id)
		for called: String in wanted:
			wanted[called].sort()
			var got: Array[Vector2i] = _covers(scene, called, area)
			if got != Array(wanted[called], TYPE_VECTOR2I, &"", null):
				problem = "%s: %s lies on %s, not %s" % [id, called, got, wanted[called]]
			if not got.is_empty():
				met[called] = true
		var grate := scene.find_child("CrawlGrate", true, false) as MeshInstance3D
		if grate != null:
			# The blast warns by this one material: the mesh must show the live one.
			scene._vents.phase("warn")
			var shown := grate.get_active_material(0) as StandardMaterial3D
			if shown != scene._vents.grate or shown.albedo_color != VentLook.WARN:
				problem = "%s: the grate does not show the blast's warning" % id
		scene.free()
		if problem != "":
			break
	WalkAreaScene.area_id = previous
	return problem if problem != "" or met.size() == 3 else "Only %s are in any area" % [met.keys()]


## What a cell's own tile showed before slice 469, from the area's data and not from CrawlGround.
func _old_color(area: WalkArea, cell: Vector2i) -> Color:
	if area.thin_air.has(cell):
		return VentLook.THIN
	if cell in area.high_cells:
		return Color(0.85, 0.5, 0.35)
	var level: int = area.level_of(cell)
	var base: Color = area.levels[level]["tint"] if level >= 0 else area.look.get("floor", area.theme.get("floor", WalkAreaScene.FLOOR_COLOR))
	return area.room_at(cell).get("floor", base)


func test_cells_keep_their_colours() -> String:
	for id: String in SOME:
		var area: WalkArea = WalkArea.get_area(id)
		var root: Node3D = _laid(area)
		var parts: Array = _arrays(root, "CrawlGround")
		root.free()
		var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var tints: PackedColorArray = parts[Mesh.ARRAY_COLOR]
		var sums: Dictionary[Vector2i, Color] = {}
		for i: int in points.size():
			var cell: Vector2i = _cell_of(area, points[i])
			var off: Vector3 = (points[i] - area.cell_to_world(cell)).abs()
			if area.char_at(cell) in [WalkArea.WALL, WalkArea.LEDGE, WalkArea.RUBBLE] or maxf(off.x, off.z) > 0.7:
				continue
			sums[cell] = sums.get(cell, Color(0, 0, 0, 0)) + Color(tints[i].r, tints[i].g, tints[i].b, 1.0)
		for cell: Vector2i in sums:
			var mean: Color = sums[cell] / sums[cell].a
			var own: Color = _old_color(area, cell)
			# Lighter or darker as the ground rolls (and by its seams), but of the same colour.
			var gain: float = (mean.r + mean.g + mean.b) / (own.r + own.g + own.b)
			var off: float = maxf(absf(mean.r - own.r * gain), maxf(absf(mean.g - own.g * gain), absf(mean.b - own.b * gain)))
			if off > 0.06 or gain < 0.5 or gain > 1.35:
				return "%s cell %s is %s, not %s" % [id, cell, mean.to_html(false), own.to_html(false)]
	return ""


func test_same_mesh_twice_and_bounded() -> String:
	for id: String in SOME:
		var area: WalkArea = WalkArea.get_area(id)
		CrawlGround._laid.clear()
		var one: Node3D = _laid(area)
		var kept: Node3D = _laid(area)
		CrawlGround._laid.clear()
		var two: Node3D = _laid(area)
		var shared: bool = (one.get_child(0) as MeshInstance3D).mesh == (kept.get_child(0) as MeshInstance3D).mesh
		var same: bool = one.get_child_count() == two.get_child_count()
		for part: Node in one.get_children():
			same = same and _arrays(one, part.name) == _arrays(two, part.name)
		one.free()
		kept.free()
		two.free()
		if not shared:
			return "%s was built again for a second visit" % id
		if not same:
			return "%s came out different the second time" % id
	for id: String in WalkArea.ids():
		_laid(WalkArea.get_area(id)).free()
	if CrawlGround._laid.size() > CrawlGround.MOST_LAID:
		return "%d areas are kept" % CrawlGround._laid.size()
	return ""


## There are fewer areas than the materials' cache holds, so this asks for more under made-up names.
func test_materials_are_bounded() -> String:
	var area: WalkArea = WalkArea.get_area("mine_crawl")
	var id: String = area.id
	var problem: String = ""
	for k: int in 40:
		area.id = "made_up_%d" % k
		var skin: ShaderMaterial = CrawlGround._skin(area)
		if skin == null or CrawlGround._skin(area) != skin:
			problem = "Material %d was not kept for a second visit" % k
		elif CrawlGround._skins.size() > 16:
			problem = "%d materials are kept" % CrawlGround._skins.size()
		if problem != "":
			break
	area.id = id
	CrawlGround._skins.clear()
	return problem


func _rock() -> TunnelRock:
	var rock := TunnelRock.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(rock)
	return rock


## A cave's loose stones are round and low.
func test_cave_stones_are_round() -> String:
	var rock: TunnelRock = _rock()
	var stones: MultiMeshInstance3D = rock.get_node("Blocks").get_node_or_null("Pebbles")
	var problem: String = ""
	if stones == null or stones.multimesh.instance_count == 0:
		problem = "No stones on the floor"
	elif stones.multimesh.mesh.get_aabb().size.y * TunnelRock.PEBBLES_M.max() * 1.25 > 0.2:
		problem = "The stones stand too high to walk among"
	elif (stones.multimesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > 16:
		problem = "The stones have too many points"
	rock.free()
	return problem


## Where the stones stand now, or a problem: just one set of them, with the blocks and all on open floor.
func _stones_of(rock: TunnelRock, places: PackedVector3Array) -> String:
	var sets: Array[Node] = rock.find_children("*Pebbles*", "MultiMeshInstance3D", true, false)
	if sets.size() != 1:
		return "%d sets of stones" % sets.size()
	if sets[0].get_parent() != rock.get_node("Blocks"):
		return "The stones do not go with the blocks"
	places.append_array(sets[0].get_meta(&"places"))
	if places.size() != (sets[0] as MultiMeshInstance3D).multimesh.instance_count:
		return "%d stones, %d places" % [(sets[0] as MultiMeshInstance3D).multimesh.instance_count, places.size()]
	for at: Vector3 in places:
		if TunnelRock.tile(TunnelRock.cell_of(at)) != ".":
			return "A stone stands in the rock or a hazard at %s, cell %s" % [at, TunnelRock.cell_of(at)]
	return ""


## The rebuild of a cleared rockfall takes the old stones away and lays them for the floor as it is now.
func test_cave_stones_go_with_the_blocks() -> String:
	var held: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout]
	# Added first: a new child of the root counts as a change of scene, which puts the depth back to 0.
	var rock: TunnelRock = _rock()
	var open: PackedStringArray = TunnelRock.MAP.duplicate()
	ZoneDepth.local_zone = ZoneDepth.ZONE
	ZoneDepth.local_depth = 1
	ZoneDepth.local_layout = {"grid": open}
	rock.rebuild_from_layout()
	var first := PackedVector3Array()
	var problem: String = _stones_of(rock, first)
	if problem == "":
		# Rock falls on a cell that has stones...
		var cell: Vector2i = TunnelRock.cell_of(first[floori(first.size() / 2.0)])
		var shut: PackedStringArray = open.duplicate()
		shut[cell.y] = shut[cell.y].substr(0, cell.x) + "#" + shut[cell.y].substr(cell.x + 1)
		ZoneDepth.local_layout = {"grid": shut}
		var old: Node = rock.get_node("Blocks/Pebbles")
		rock.rebuild_from_layout()
		var buried := PackedVector3Array()
		problem = _stones_of(rock, buried)
		if problem == "" and (is_instance_valid(old) or buried.size() >= first.size()):
			problem = "The stones stayed when the rock fell on them"
		# ...and is cleared away again.
		if problem == "":
			old = rock.get_node("Blocks/Pebbles")
			ZoneDepth.local_layout = {"grid": open}
			rock.rebuild_from_layout()
			var again := PackedVector3Array()
			problem = _stones_of(rock, again)
			if problem == "" and (is_instance_valid(old) or again != first):
				problem = "The opened floor has other stones than it had before the fall"
	rock.free()
	ZoneDepth.local_zone = held[0]
	ZoneDepth.local_depth = held[1]
	ZoneDepth.local_layout = held[2]
	return problem
