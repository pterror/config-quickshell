const WHOLE_RATIO = /^(\d+)\s*:\s*(\d+)$/;
const RATIO_TERM = /^(?:\d+(?:\.\d*)?|\.\d+)$/;
const PROPORTION = /^([^:=]+):([^:=]+)=([^:=]+):([^:=]+)$/;

/** @param {string} s */
export const calculate = (s) => {
	s = s.trim();
	const ratio = WHOLE_RATIO.exec(s);
	if (ratio) {
		const left = Number(ratio[1]);
		const right = Number(ratio[2]);
		if (!Number.isSafeInteger(left) || !Number.isSafeInteger(right) || right === 0) return;
		let a = left;
		let b = right;
		while (b !== 0) {
			const remainder = a % b;
			a = b;
			b = remainder;
		}
		return `${left / a}:${right / a}`;
	}

	const proportion = PROPORTION.exec(s);
	if (!proportion) return;
	const terms = proportion.slice(1).map((term) => term.trim());
	const missing = terms.indexOf("?");
	if (missing === -1) return;
	const values = terms.map(Number);
	if (!terms.every((term, index) => index === missing
		|| (RATIO_TERM.test(term) && Number.isFinite(values[index]) && values[index] > 0))) return;

	// In a:b = c:d, the cross products a*d and b*c are equal.
	const [a, b, c, d] = values;
	const divisor = values[3 - missing];
	const result = missing === 0 || missing === 3 ? b * c / divisor : a * d / divisor;
	if (Number.isFinite(result) && result > 0) {
		return String(Number.isSafeInteger(result) ? result : Number(result.toPrecision(15)));
	}
};
