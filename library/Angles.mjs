// Angles are in degrees and grow clockwise, as Item.rotation does. 0 points right.

export function pointerAngle(x, y) {
	return (Math.atan2(y, x) * 180) / Math.PI;
}

/** The shorter way around from one angle to another, from -180 up to 180. */
export function turn(from, to) {
	return ((((to - from + 180) % 360) + 360) % 360) - 180;
}
