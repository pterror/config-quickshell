// Each group uses the first unit's scale as the common base.
const groups = [
	[
		[1, "m", "meter", "metre"], [0.001, "mm"], [0.01, "cm"], [1000, "km"],
		[0.0254, "in", "inch", "inches", '"', "″", "”"],
		[0.3048, "ft", "foot", "feet", "'", "′", "’"],
		[0.9144, "yd", "yard"], [1609.344, "mi", "mile"], [1852, "nmi"],
	],
	[
		[1, "kg", "kilogram"], [0.001, "g", "gram"], [0.000001, "mg"],
		[0.45359237, "lb", "pound", "lbs"], [0.028349523125, "oz", "ounce"],
		[1000, "t", "tonne"], [6.35029318, "st", "stone"],
	],
	[
		[1, "s", "sec", "second"], [0.001, "ms", "millisecond"],
		[60, "min", "minute"], [3600, "h", "hr", "hour"],
		[86400, "d", "day"], [604800, "wk", "week"],
	],
	[
		[1, "L", "liter", "litre"], [0.001, "mL", "milliliter", "millilitre"],
		[3.785411784, "gal", "gallon"], [4.54609, "imp gal"],
		[0.946352946, "qt", "quart"], [0.473176473, "pt", "pint"],
		[0.2365882365, "cup"], [0.0295735295625, "fl oz"],
		[0.01478676478125, "tbsp", "tablespoon"],
		[0.00492892159375, "tsp", "teaspoon"],
	],
	[
		[1, "m/s"], [1 / 3.6, "km/h", "kph"], [0.44704, "mph", "mi/h"],
		[1852 / 3600, "kn", "knot"],
	],
	[
		[1, "m²", "m^2", "m2"], [1e-4, "cm²", "cm^2", "cm2"],
		[1e6, "km²", "km^2", "km2"], [0.09290304, "ft²", "ft^2", "ft2"],
		[4046.8564224, "ac", "acre"], [10000, "ha", "hectare"],
	],
	[
		[1, "B", "byte"], [1e3, "KB"], [1e6, "MB"], [1e9, "GB"], [1e12, "TB"],
		[1024, "KiB"], [1024 ** 2, "MiB"], [1024 ** 3, "GiB"], [1024 ** 4, "TiB"],
	],
	[
		[1, "rad", "radian"], [Math.PI / 180, "°", "deg", "degree"],
		[2 * Math.PI, "turn"],
	],
];

const units = new Map();

function addUnit(group, scale, offset, label, aliases) {
	const unit = { group, scale, offset, label };
	for (const alias of [label, ...aliases]) units.set(alias.toLowerCase(), unit);
}

groups.forEach((group, index) => {
	for (const [scale, label, ...aliases] of group) addUnit(index, scale, 0, label, aliases);
});

addUnit("temperature", 1, 0, "°C", ["c", "celsius"]);
addUnit("temperature", 5 / 9, -32 * 5 / 9, "°F", ["f", "fahrenheit"]);
addUnit("temperature", 1, -273.15, "K", ["kelvin"]);

function findUnit(text) {
	const key = text.trim().toLowerCase().replace(/\s+/g, " ")
		.replace(/^° ([cf])$/, "°$1");
	return units.get(key) ?? units.get(key.replace(/s$/, ""));
}

/** @param {string} query */
export function convert(query) {
	const match = /^([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:e[+-]?\d+)?)\s*(\S.*?)\s+(?:to|in|as|=)\s+(\S.*)$/i.exec(query.trim());
	if (!match) return undefined;

	const [, number, source, target] = match;
	const to = findUnit(target);
	if (!to) return undefined;

	// A leading minus on a compound measurement applies to the whole length.
	const inches = /^[′'’]\s*(\d+(?:\.\d*)?|\.\d+)\s*["″”]$/.exec(source);
	const from = findUnit(inches ? "ft" : source);
	if (!from || from.group !== to.group) return undefined;

	let base = Number(number) * from.scale + from.offset;
	if (inches) {
		const sign = number.startsWith("-") ? -1 : 1;
		base += sign * Number(inches[1]) * findUnit("in").scale;
	}
	const converted = (base - to.offset) / to.scale;
	if (!Number.isFinite(converted)) return undefined;
	return { value: Number(converted.toPrecision(10)), unit: to.label };
}
