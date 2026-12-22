export const byteSuffixes = ["", ..."KMGTPEZY"];
export const byteDisplayLimit = 1000;
export const byteDecimalLimit = 10;

/** @param {number} bytes */
export const bytesToHumanReadable = (bytes) => {
	let exp = 0;
	while (Math.round(bytes) >= byteDisplayLimit && exp + 1 < byteSuffixes.length) {
		exp = exp + 1;
		bytes = bytes / 1024;
	}
	const decimal = Math.round(bytes * 10) / 10;
	return (decimal < byteDecimalLimit ? decimal : Math.round(bytes)) + byteSuffixes[exp];
};
