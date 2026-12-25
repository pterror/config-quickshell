// Text and images in notifications come from arbitrary programs. This turns them into
// something safe to draw.

const styles = { b: "b", strong: "b", i: "i", em: "i", u: "u" };
const blocks = /^(?:br|p|div|li|tr|h[1-6]|blockquote)$/;
const ignored = /^(?:img|span|font|tt|code|pre|small|big|sub|sup|s|strike|del|ul|ol|table|tbody|thead|td|th|hr|html|head|body)$/;
const entities = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };

/** @param {string} text @param {number} length @returns {string} */
function cut(text, length) {
	// A slice can end in the middle of a surrogate pair.
	return text.length <= length ? text : text.slice(0, length).replace(/[\ud800-\udbff]$/, "") + "…";
}

/** Plain text for a single line. @param {string} text @param {number} length @returns {string} */
export function singleLine(text, length) {
	return cut(text.slice(0, length * 4).replace(/[\s\x00-\x1f\x7f]+/g, " ").trim(), length);
}

/** Shortens a body without leaving part of a tag at its end. @param {string} body @param {number} length @returns {string} */
export function limitBody(body, length) {
	return body.length <= length ? body : cut(body, length).replace(/<\/?[a-z][^<>]*…$/i, "…");
}

/** @param {string} text @returns {string} */
function decode(text) {
	return text.replace(/&(?:#(\d{1,7})|#x([\da-f]{1,6})|([a-z]+));/gi, (entity, decimal, hex, name) => {
		if (name) return entities[name.toLowerCase()] ?? entity;
		const code = decimal ? Number(decimal) : parseInt(hex, 16);
		return code <= 0x10ffff && (code < 0xd800 || code > 0xdfff) ? String.fromCodePoint(code) : entity;
	});
}

/** @param {string} text @returns {string} */
function escape(text) {
	return text.replace(/\r\n?/g, "\n").replace(/[\x00-\x09\x0b-\x1f\x7f]/g, " ")
		.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

/** Whether a link may be opened from a notification. @param {string} link @returns {boolean} */
export function isSafeLink(link) {
	return /^(?:https?:\/\/|mailto:)[^\s\x00-\x1f"'<>]+$/i.test(link);
}

/** @param {string} attributes @returns {string} The link in an <a> tag, or "" if it isn't allowed. */
function linkIn(attributes) {
	const match = attributes.match(/(?:^|\s)href\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"']+))/i);
	const link = decode(match?.[1] ?? match?.[2] ?? match?.[3] ?? "").trim()
		.replace(/["'<>]/g, character => "%" + character.charCodeAt(0).toString(16).toUpperCase());
	return isSafeLink(link) ? link : "";
}

/**
 * Converts a body to Text.StyledText that holds nothing but bold, italics, underlines, line breaks
 * and web or mail links. Other HTML tags are dropped, and what isn't a tag stays as it was typed.
 * @param {string} body
 * @returns {string}
 */
export function toStyledText(body) {
	let result = "";
	/** @type {string[]} */
	const open = [];
	const tokens = /<(\/?)([a-z][a-z\d]*)(?=[\s\/>])([^<>]*)>|[^<]+|</gi;
	let match;
	while ((match = tokens.exec(body))) {
		const [token, slash, tag, attributes] = match;
		const name = tag?.toLowerCase();
		const style = name === "a" ? "a" : styles[name];
		if (style && slash) {
			const index = open.lastIndexOf(style);
			if (index >= 0) result += open.splice(index).reverse().map(name => `</${name}>`).join("");
		} else if (style) {
			const link = style === "a" ? linkIn(attributes) : "";
			if (open.includes(style) || (style === "a" && !link)) continue;
			open.push(style);
			result += link ? `<a href="${link}">` : `<${style}>`;
		} else if (name && blocks.test(name)) {
			result += "\n";
		} else if (name === "img") {
			result += escape(decode(attributes.match(/\salt\s*=\s*"([^"]*)"/i)?.[1] ?? ""));
		} else if (!name || !ignored.test(name)) {
			result += escape(decode(token));
		}
	}
	result += open.reverse().map(name => `</${name}>`).join("");
	return result.trim().replace(/\n{3,}/g, "\n\n").replace(/\n/g, "<br>");
}

/**
 * The URL of a local file given as a path or file URL, or "" for anything else, such as an icon
 * name or a remote URL.
 * @param {string} file
 * @returns {string}
 */
export function localFile(file) {
	if (file.startsWith("file:///")) return file;
	return /^\/[^\/]/.test(file) ? "file://" + file.split("/").map(encodeURIComponent).join("/") : "";
}
