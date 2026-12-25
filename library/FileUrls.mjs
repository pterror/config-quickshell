/** Turns a file URL into a plain path. Anything else is returned as it is.
 * @param {string} url */
export function toPath(url) {
	if (!url.startsWith("file://")) return url;
	const path = url.slice("file://".length);
	try {
		return decodeURIComponent(path);
	} catch (error) {
		return path;
	}
}

/** @param {string} path An absolute path. */
export function toUrl(path) {
	return "file://" + path.split("/").map(encodeURIComponent).join("/");
}
