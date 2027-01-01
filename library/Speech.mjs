// Keep transforms deterministic so the greeting, settings preview and desktop agree.
function soften(text) {
	const result = text.replace(/[rl]/g, "w").replace(/[RL]/g, "W")
		.replace(/([nN])(?=[aeiou])/g, "$1y")
	return result.replace(/\b([bghmps])(?=[aeiou])/gi, "$1w")
}

function matchCase(original, word) {
	if (original === original.toUpperCase()) return word.toUpperCase()
	return original[0] === original[0].toUpperCase() ? word[0].toUpperCase() + word.slice(1) : word
}

function ermahgerd(text) {
	return text.replace(/\boh my (?:god|gosh)\b|[a-z]+/gi, original => {
		const word = original.toLowerCase()
		if (word.startsWith("oh my ")) return matchCase(original, "ermahgerd")
		if (word === "my") return matchCase(original, "mah")
		return matchCase(original, word.replace(/[aeiou]+r?|y$/g, "er").replace(/erng$/, "ing"))
	})
}

function doge(text) {
	// Keep related words together. In particular, never split a negative from its verb.
	return text.toLowerCase().split(/(?:[,;.!?]+\s+|\s+and\s+)/).map(part => {
		const phrase = part.replace(/[.!?]+$/, "").trim()
		if (!phrase) return ""
		if (/^(no|not|never|cannot|can't|couldn't|don't|do not)\b/.test(phrase)) return "much " + phrase
		if (/^good (morning|afternoon|evening)$/.test(phrase)) return "such " + phrase.slice(5)
		if (/^happy /.test(phrase)) return "such " + phrase.slice(6) + ". very celebrate"
		if (/^(search|open|save|remove|add|change|show|hide|go|reset|close)\b/.test(phrase)) {
			const [action, ...rest] = phrase.split(/\s+/)
			return rest.length ? "much " + action + ". such " + rest.join(" ") : "much " + action
		}
		return "so " + phrase
	}).filter(Boolean).join(". ") + "."
}

const catSpelling = new Map(Object.entries({
	"can i have": "i can haz", "good": "gud", "happy": "happeh", "you": "u", "your": "ur",
	"the": "teh", "to": "2", "is": "iz", "have": "haz", "settings": "settinz", "search": "hunt",
	"remove": "yeet", "save": "saev", "day": "dai",
}))

function lolcat(text) {
	return text.replace(/^there (?:are|is) no |^no |\bcan i have\b|[a-z]+/gi, original => {
		const word = original.toLowerCase()
		if (word.endsWith("no ")) return matchCase(original, "no haz ")
		const result = catSpelling.get(word) ?? word.replace(/tion(s?)$/, "shun$1").replace(/([a-z])s$/, "$1z")
		return matchCase(original, result)
	})
}

// Full UI lines take precedence over grammar and pronunciation rules.
// Use a Map so arbitrary user text can never resolve to an inherited property.
function withLabels(labels, speak) {
	const exact = new Map(Object.entries(labels))
	return (text, year) => exact.get(text) ?? speak(text, year)
}

// Replace the longest phrase first, in one pass. A replacement is never reinterpreted
// as another word in the same voice.
function voice(words, inflect = text => text, rules = [], celebrations) {
	const phrases = Object.keys(words).sort((a, b) => b.length - a.length)
	const pattern = new RegExp("\\b(" + phrases.join("|") + ")\\b", "gi")
	const speak = text => {
		const result = phrasing(text, rules).replace(pattern, match => {
			const phrase = words[match.toLowerCase()]
			return match[0] === match[0].toUpperCase()
				? phrase[0].toUpperCase() + phrase.slice(1) : phrase
		})
		return inflect(result)
	}
	return celebrations ? withCelebrations(celebrations, speak) : speak
}

function dropG(text) {
	// Leave nouns like "spring" and "ring" alone.
	return text.replace(/\b(?!spring\b|string\b|[a-z]*thing\b)([a-z]{3,})ing\b/gi, "$1in’")
}

// The same label can be a question, an instruction, or a status message.
// Match the structure before changing the words inside it.
function phrasing(text, rules) {
	for (const [pattern, replacement] of rules) {
		if (pattern.test(text)) return text.replace(pattern, replacement)
	}
	return text
}

// Rotate complete lines annually. Key by title so moving a holiday or
// changing the order of the calendar doesn't change its greeting.
function withCelebrations(lines, speak) {
	const celebration = /^(?:Happy|Merry) (.+?)!$/i
	return (text, year = 0) => {
		const match = celebration.exec(text)
		if (!match) return speak(text)

		const title = match[1].toLowerCase()
		let hash = 5381
		for (let i = 0; i < title.length; ++i) hash = (hash * 33 + title.charCodeAt(i)) >>> 0
		const index = ((hash ^ (hash >>> 16)) >>> 0) + year
		return text.replace(celebration, lines[index % lines.length])
	}
}

const confirm = /^(?:Do you want to|Are you sure you want to) (.+?)\?$/i
const empty = /^No (.+?) (?:found|available)[.!]?$/i
const failed = /^(?:Could not|Couldn't|Failed to|Cannot|Can't) (.+?)\.?$/i
const target = /^(Files|Folders|Workspaces|Widgets|Windows|Screens|Items) to (.+)$/i

const aussie = withLabels({
	"Search widgets": "Have a squiz at the widgets", "No matching widgets": "No widgets fit the bill.",
	"No matches": "No matches, mate.", "No notifications": "No alerts. All quiet.",
	"Add holiday": "Pop a holiday in", "Add widgets": "Add a few widgets",
	"Close widget list": "Shut the widget list", "Filter…": "Filter the lot…", "Save": "Save it, mate",
	"Cancel": "Cancel, then",
}, voice({
	"activate": "fire up",
	"good morning": "g’day", "good afternoon": "g’day", "good evening": "evenin’",
	"happy": "have a ripper", "go to": "head to", "you can": "feel free to", "you are": "you’re",
	"settings": "tweaks", "speech style": "lingo", "search": "have a squiz", "search settings": "find a tweak",
	"remove": "ditch", "cancel": "nah", "done": "all sorted", "notifications": "heads-ups",
	"do not disturb": "having a kip", "afternoon": "arvo", "quick": "quick as", "no results": "no luck",
	"save changes": "lock it in", "new notification": "fresh heads-up", "your name": "what to call ya",
	"choose": "pick", "show": "bring up", "hide": "tuck away", "enable": "switch on", "disable": "switch off",
	"too many": "heaps of", "nothing": "not a thing", "a little": "a tad", "try again": "give it another go",
	"can't": "can’t", "no matching": "couldn’t find any matching", "do you want to": "keen to",
	"main screen": "main display", "screen": "display", "wallpaper": "backdrop", "picture": "pic",
	"volume": "sound level", "background": "backdrop",
	"color": "colour", "colors": "colours", "favorite": "favourite", "center": "centre", "behavior": "behaviour",
	"greeting": "g’day", "breakfast": "brekkie", "barbecue": "barbie",
}, text => dropG(text).replace(/, you([.!?]*)$/, ", mate$1"), [
	[confirm, "Keen to $1?"], [empty, "Couldn’t find any $1."], [failed, "Couldn’t quite $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " d’you want to " + action + "?"],
	[/^How (many|much|long) (.+?)\.?$/i, "How $1 $2, reckon?"],
]))

const cowboy = withLabels({
	"Search widgets": "Scout for widgets", "No matching widgets": "No widgets on that trail.",
	"No matches": "No matches out here.", "No notifications": "No telegrams today.",
	"Add holiday": "Mark a holiday", "Add widgets": "Round up widgets",
	"Close widget list": "Close widget corral", "Filter…": "Thin the herd…", "Save": "Save to the ledger",
	"Cancel": "Hold up",
}, voice({
	"activate": "saddle up",
	"good morning": "mornin’", "good afternoon": "howdy", "good evening": "evenin’",
	"happy": "mighty happy", "you can": "reckon you can", "you are": "you’re", "your": "yer", "go to": "mosey on to",
	"speech style": "drawl", "settings": "tack room", "search": "scout", "search settings": "scout the tack room",
	"add": "round up", "remove": "cut loose", "close": "shut the gate", "cancel": "hold up",
	"done": "all set", "reset": "start fresh", "notifications": "telegrams", "no results": "trail’s gone cold",
	"do not disturb": "gone ridin’", "very": "mighty",
	"save changes": "brand it", "new notification": "telegram just came in", "new": "fresh",
	"show": "bring out", "hide": "tuck away", "choose": "pick out", "here": "round these parts",
	"want to": "aim to", "try again": "give it another shot", "about to": "fixin’ to",
	"are not": "ain’t", "is not": "ain’t", "cannot": "can’t", "do not": "don’t",
	"screen": "range", "screens": "ranges", "desktop": "ranch", "folder": "saddlebag", "folders": "saddlebags",
	"files": "papers", "change": "adjust", "messages": "letters", "name": "handle", "wallpaper": "scenery",
	"workspaces": "pastures", "background": "backdrop", "bar": "rail", "pointer": "lasso",
}, text => dropG(text).replace(/, you([.!?]*)$/, ", partner$1"), [
	[confirm, "Reckon we ought to $1?"], [empty, "Ain’t a trace of $1."], [failed, "Couldn’t manage to $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " are we fixin’ to " + action + "?"],
]))

const pirate = withLabels({
	"Search widgets": "Scout for widgets", "No matching widgets": "No widgets on the horizon.",
	"No matches": "No sign of a match.", "No notifications": "No dispatches, Captain.",
	"Add holiday": "Log a holiday", "Add widgets": "Haul widgets aboard",
	"Close widget list": "Stow the widget list", "Filter…": "Narrow the hunt…", "Save": "Save to the log",
	"Cancel": "Belay that",
}, voice({
	"activate": "hoist the flag of",
	"good morning": "ahoy", "good afternoon": "fair winds", "good evening": "evenin’ aboard",
	"happy": "raise a tankard to", "you": "ye", "your": "yer", "my": "me", "go to": "set sail for",
	"speech style": "way of parley", "settings": "ship’s orders", "search settings": "scour the ship’s orders",
	"search": "scour", "add": "haul aboard", "remove": "toss overboard", "cancel": "belay that",
	"reset": "restore orders", "open": "unseal", "close": "batten down", "done": "aye aye",
	"notifications": "dispatches", "no results": "no treasure in sight", "do not disturb": "silent running",
	"desktop": "deck", "launcher": "cannon", "widgets": "trinkets", "hide": "stow", "show": "hoist",
	"save changes": "log the changes", "new notification": "dispatch ahoy", "notification": "dispatch",
	"change": "amend", "here": "aboard", "choose": "pick out", "main screen": "main deck",
	"screen": "porthole", "screens": "portholes", "folder": "chest", "folders": "chests", "files": "charts",
	"messages": "missives", "name": "moniker", "there are": "there be", "there is": "there be",
	"you are": "ye be", "you can": "ye may", "it is": "it be", "is not": "be not", "are not": "be not",
	"do not": "don’t", "does not": "doesn’t", "cannot": "can’t", "try again": "take another tack",
	"wallpaper": "sailcloth", "background": "backdrop", "bar": "rail", "bars": "rails", "panels": "bulkheads",
	"workspaces": "decks", "lock": "bolt", "unlock": "unbolt", "password": "passphrase", "sound": "shanty",
}, dropG, [
	[confirm, "Be ye certain ye wish to $1?"], [empty, "Nary a sign of $1."], [failed, "Couldn’t $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " shall we " + action + "?"],
]))

// Subject and object take different forms, and a modal leaves the next verb bare.
const auxiliaries = { can: "canst", may: "mayst", must: "must", should: "shouldst", would: "wouldst",
	could: "couldst", will: "wilt", have: "hast", are: "art", do: "dost", cannot: "canst not" }

function bardGrammar(text) {
	return text.replace(/, thou([.!?]*)$/, ", thee$1")
		.replace(/\b([Tt])hy (?=[aeiou])/gi, "$1hine ")
		.replace(/\b(thou) ([a-z]+)\b/gi, (phrase, subject, verb) => {
			const verbForm = auxiliaries[verb.toLowerCase()]
			return typeof verbForm === "string" ? subject + " " + verbForm : phrase
		})
		// After "dost thou" or "thou canst", leave the main verb alone.
		.replace(/^(Thou|If thou|When thou) (choose|amend|seek|type|wish|use|save|press|pick|want|need|see|know|find|turn|keep)\b/i,
			(_, subject, verb) => subject + " " + verb + (verb.endsWith("e") ? "st" : "est"))
		.replace(/^Choose /, "Choose thou ")
}

const bard = withLabels({
	"Search widgets": "Seek a widget", "No matching widgets": "No widget answers thy call.",
	"No matches": "None fit thy verse.", "No notifications": "No tidings, friend.",
	"Add holiday": "Mark a feast day", "Add widgets": "Bring forth widgets",
	"Close widget list": "Close the scroll", "Filter…": "Refine thy quest…",
	"Search settings": "Seek a setting", "Save": "Inscribe it", "Cancel": "Stay thy hand",
}, voice({
	"activate": "rouse",
	"good morning": "fair morn", "good afternoon": "good morrow", "good evening": "fair eventide",
	"happy": "a joyous", "go to": "hie thee to", "your": "thy",
	"speech style": "manner of speech", "settings": "decrees", "search": "seek",
	"add": "bestow", "remove": "banish", "reset": "restore", "cancel": "stay thy hand", "done": "’tis done",
	"notifications": "tidings", "no results": "naught was found", "do not disturb": "let me slumber",
	"before": "ere", "often": "oft", "come here": "come hither", "soon": "anon", "nothing": "naught",
	"show": "reveal", "hide": "conceal", "open": "unbar", "close": "seal",
	"save changes": "inscribe the amendments", "new notification": "fresh tidings", "notification": "missive",
	"you can't": "thou canst not", "you can’t": "thou canst not", "you’re": "thou art", "you're": "thou art",
	"are you": "art thou", "do you": "dost thou", "to you": "unto thee", "for you": "for thee",
	"yourself": "thyself", "yours": "thine", "you": "thou", "with you": "with thee", "of you": "of thee",
	"before you": "ere thou", "after you": "after thou", "from you": "from thee", "by you": "by thee",
	"it is": "’tis", "has": "hath", "does": "doth", "change": "amend",
	"messages": "missives", "language": "tongue", "screen": "looking glass", "folder": "folio", "folders": "folios",
	"try again": "try once more", "wait": "tarry", "go back": "return whence thou camest",
}, bardGrammar, [
	[confirm, "Wouldst thou $1?"], [empty, "Of $1 there are none."], [failed, "Alas, I could not $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " wilt thou " + action + "?"],
]))

const vampire = withLabels({
	"Search widgets": "Hunt for widgets", "No matching widgets": "No widget casts that shadow.",
	"No matches": "No trace of a match.", "No notifications": "No summons tonight.",
	"Add holiday": "Mark a feast night", "Add widgets": "Summon widgets", "Close widget list": "Seal the list",
	"Filter…": "Trace a scent…", "Search settings": "Search the grimoire", "Save": "Save by moonlight",
	"Cancel": "Cancel the spell",
}, voice({
	"activate": "awaken",
	"save changes": "bind the spell", "new notification": "a summons at dusk",
	"change": "alter", "your": "thy", "here": "in this crypt", "cancel": "break the spell",
	"good morning": "draw the curtains", "good afternoon": "the sun still burns", "good evening": "the night is ours",
	"happy": "a blood-red", "go to": "descend into", "you can": "you may", "speech style": "accent of the night",
	"settings": "grimoire", "search": "hunt for", "remove": "vanquish", "reset": "resurrect",
	"notifications": "summons", "do not disturb": "coffin closed", "light": "sunlit", "dark": "nocturnal",
	"close": "seal", "open": "unseal", "done": "it is done",
}, text => text.replace(/, you([.!?]*)$/, ", mortal$1").replace(/w/g, "v").replace(/W/g, "V").replace(/th/g, "z").replace(/Th/g, "Z"), [
	[confirm, "Do you dare to $1?"], [empty, "Not a trace of $1 in sight."], [failed, "I could not $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " shall I " + action + "?"],
]))

const cat = withLabels({
	"Search widgets": "Sniff out a widget",
	"No matching widgets": "No matching widgets. I checked the box twice.",
	"No matches": "No matches. I checked under the sofa.", "No notifications": "No alerts. Back to my nap.",
	"Add holiday": "Add a feast day", "Add widgets": "Adopt widgets", "Close widget list": "Shut the list",
	"Filter…": "Narrow the hunt…", "Save": "Save for later", "Cancel": "Paws off",
}, voice({
	"activate": "wake up",
	"save changes": "mark as mine", "new notification": "new meow", "you can": "hooman may",
	"change": "rearrange", "here": "right under my paw", "choose": "pick out", "show": "uncover", "hide": "bury",
	"good morning": "time for breakfast", "good afternoon": "nap time", "good evening": "time for zoomies",
	"happy": "a pawsome", "you": "hooman", "your": "ur", "now": "meow", "very": "purrfectly",
	"speech style": "meow dialect", "settings": "purrferences", "search": "sniff out", "search settings": "sniff out purrferences",
	"add": "adopt", "remove": "bat away", "reset": "start furresh", "cancel": "nevermind", "done": "purrfect",
	"notifications": "meows", "no results": "nothing to pounce on", "do not disturb": "catnap",
	"mouse": "prey", "keyboard": "warm bed", "close": "shut the cat flap", "open": "let me in",
}, text => text.replace(/([nN])(?=[aeiou])/g, "$1y"), [
	[confirm, "Shall I $1 for you?"], [empty, "I sniffed everywhere. No $1."],
	[failed, "Tried to $1. No luck."], [target, (_, noun, action) => "Which " + noun.toLowerCase() + " should I " + action + "?"],
]))

const valley = withLabels({
	"Search widgets": "Find cute widgets", "No matching widgets": "Like, none of the widgets match.",
	"No matches": "Literally no matches.", "No notifications": "Zero notifications. Wow.",
	"Add holiday": "Add a holiday!", "Add widgets": "Add some widgets!", "Close widget list": "Close the list",
	"Filter…": "Narrow it down…", "Search settings": "Find a preference", "Save": "Totally save",
	"Cancel": "Cancel it",
}, voice({
	"activate": "totally activate",
	"good morning": "rise and shine", "good afternoon": "hey there", "good evening": "omg, hey",
	"happy": "have the best", "you can": "you can totally", "you are": "you’re", "very": "literally so",
	"speech style": "the vibe", "settings": "preferences", "search": "look up", "choose": "pick",
	"add": "bring in", "remove": "ditch", "reset": "start over", "cancel": "as if", "done": "nailed it",
	"notifications": "the tea", "no results": "literally nothing", "do not disturb": "need some space",
	"good": "totally awesome", "bad": "so not cute", "important": "a big deal", "really": "totally",
	"save changes": "keep the makeover", "new notification": "fresh gossip", "notification": "update",
	"your name": "what everyone calls you", "main screen": "main character screen", "wallpaper": "background aesthetic",
	"show": "show off", "hide": "keep low-key", "change": "switch up", "here": "right here",
	"you have": "you’ve got", "you should": "you should totally", "cannot": "literally can’t", "don't": "totally don’t",
	"always": "literally always", "only": "just", "exactly": "literally", "everything": "the whole thing",
	"looks like": "is giving", "before": "right before", "after": "right after",
	"colors": "palette", "background": "backdrop", "accent": "pop of color", "highlight": "glow-up",
	"text": "type", "outline": "edge", "shadows": "shade", "shapes": "silhouettes",
	"opacity": "sheerness", "spacing": "breathing room", "size": "sizing", "picture": "pic", "font": "typeface",
	"messages": "texts", "screen": "display", "speed": "pace",
}, text => text.replace(/, you([.!?]*)$/, ", bestie$1"), [
	[confirm, "Are we seriously about to $1?"], [empty, "Wait, where are all the $1?"],
	[failed, "Okay, so I couldn’t $1."], [/^Are you sure (.+?)\?$/i, "Are you, like, totally sure $1?"],
	[/^How (many|much|long) (.+?)\.?$/i, "Like, how $1 $2?"],
	[/^Where (.+?) (go|sit)\.?$/i, "Where do $1 actually $2?"],
	[/^Used (in|for|when) (.+?)\.?$/i, "This is, like, $1 $2."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " are we gonna " + action + "?"],
]))

const snake = withLabels({
	"Search widgets": "Ssscent out widgets", "No matching widgets": "No widgetsss match.",
	"No matches": "No matchesss.", "No notifications": "No rattlesss today.", "Add holiday": "Add a holiday",
	"Add widgets": "Add widgetsss", "Close widget list": "Closse the lisst", "Filter…": "Sssift through…",
	"Search settings": "Find a setting…", "Save": "Sssave", "Cancel": "Cancel, hisss",
}, voice({
	"save changes": "keep the new skin", "new notification": "a rattle", "change": "shed and renew",
	"your": "your own", "here": "in the nest", "hide": "coil up", "show": "uncoil",
	"good morning": "rise and shine", "good afternoon": "sunbathing time", "good evening": "dusk has fallen",
	"you can": "you may", "speech style": "hiss", "settings": "scales", "search": "sense",
	"remove": "shed", "reset": "moult", "cancel": "slither back", "done": "set", "notifications": "rattles",
}, text => text.replace(/, you([.!?]*)$/, ", little mouse$1").replace(/[Ss]+/g, sound => sound[0] + "ss"), [
	[confirm, "Shall I $1?"], [empty, "I sense no $1."], [failed, "I could not $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " should I " + action + "?"],
]))

const royal = withLabels({
	"Search widgets": "Summon the widgets", "No matching widgets": "No widget answers the summons.",
	"No matches": "The court finds no match.", "No notifications": "No dispatches for the Crown.",
	"Add holiday": "Add a feast day", "Add widgets": "Admit widgets", "Close widget list": "Dismiss the list",
	"Filter…": "Refine the petition…", "Save": "Save by decree", "Cancel": "Cancel petition",
}, voice({
	"activate": "grant royal assent to",
	"speech style": "royal diction", "your name": "name of the petitioner", "settings": "royal edicts",
	"search settings": "consult the royal edicts", "search": "consult", "notifications": "proclamations",
	"new notification": "a proclamation from the court", "do not disturb": "the court is in recess",
	"open": "grant audience to", "close": "dismiss", "remove": "banish", "add": "admit",
	"save changes": "affix the royal seal", "save": "ratify", "apply": "enact", "reset": "restore by decree",
	"cancel": "withdraw the petition", "done": "so ordered", "undo": "revoke", "choose": "designate",
	"you can": "we grant you leave to", "you may": "we grant you leave to", "you must": "we require you to",
	"go to": "proceed to", "change": "amend", "try again": "petition anew",
	"no results": "the court finds no match", "show": "present", "hide": "withhold",
}, undefined, [
	[/^Good (morning|afternoon|evening), (.+?)\.$/i, "The Crown bids $2 good $1."],
	[confirm, "Shall the Crown grant leave to $1?"], [empty, "The heralds report no $1."],
	[failed, "The Crown was unable to $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " shall the court " + action + "?"],
], [
	"We hereby proclaim $1 a day of celebration!",
	"Let the bells ring for $1!",
	"By royal decree, $1 shall be a holiday throughout the realm.",
	"$& The Crown invites you to the feast.",
	"Three cheers for $1, by order of the Crown!",
]))

const nya = withLabels({
	"Search widgets": "Find a widget, nya", "No matching widgets": "No matching widgets, nya…",
	"No matches": "No matches, nya…", "No notifications": "Nyo mews", "Add holiday": "Add a holiday, nya",
	"Add widgets": "Add widgets, nya", "Close widget list": "Close list, nya", "Filter…": "Filter, nya…",
	"Search settings": "Find settin’s, nya", "Save": "Save, nya", "Cancel": "Cancel, nya",
}, voice({
	"good morning": "ohayō nya", "good afternoon": "konnyachiwa", "good evening": "konbannya",
	"you": "nyou", "your": "nyour", "me": "mew", "happy": "a pawsitively happy", "speech style": "nya dialect", "settings": "pawnel", "notifications": "mews",
	"search": "paw through", "save": "keep safe", "remove": "paw away", "cancel": "nyope", "done": "all done",
	"do not disturb": "sleepy time", "yes": "hai", "no results": "nyothing here", "please": "pretty please",
}, text => text.replace(/([nN])(?=[aeiou])/gi, "$1y")
	.replace(/\b([mM])e(?=ow\b)/g, "$1ya")
	.replace(/\b([mM])y\b/g, "$1yai").replace(/\b([oO])ne\b/g, "$1nye"), [
	[empty, "I couldn’t find any $1."], [confirm, "Should I $1 for you?"],
]))

const scots = withLabels({
	"Search widgets": "Look for widgets", "No matching widgets": "Nae widgets match that.",
	"No matches": "Nae matches.", "No notifications": "Nae notices the day.", "Add holiday": "Add a holiday",
	"Add widgets": "Add some widgets", "Close widget list": "Shut the list", "Filter…": "Narrow it doon…",
	"Search settings": "Look through settin’s", "Save": "Save it", "Cancel": "Leave it be",
}, voice({
	"activate": "set up",
	"good morning": "guid mornin’", "good afternoon": "guid efternuin", "good evening": "guid e’en",
	"happy": "a braw", "speech style": "way o’ speakin’", "settings": "settins", "search": "hae a keek at",
	"do not disturb": "dinnae fash me", "do not": "dinnae", "don't": "dinnae", "can't": "cannae",
	"cannot": "cannae", "isn't": "isnae", "doesn't": "disnae", "won't": "winnae", "don't know": "dinnae ken",
	"little": "wee", "small": "wee", "good": "guid", "yes": "aye", "no results": "nae matches",
	"you": "ye", "your": "yer", "know": "ken", "all": "aw", "nothing": "naething", "now": "noo",
	"remove": "tak awa’", "choose": "pick", "try again": "gie it anither go", "where": "whaur",
}, dropG, [
	[confirm, "D’ye want to $1?"], [empty, "Nae $1 tae be found."], [failed, "Couldnae $1."],
]))

// Irish English uses “after” plus a participle for a just-completed action.
const recentActions = {
	saved: "saving", changed: "changing", opened: "opening", closed: "closing", added: "adding",
	removed: "removing", sent: "sending", found: "finding", finished: "finishing", reset: "resetting",
}

// Spell the two dental stops differently: “three things” but “these days”.
const irishSpelling = {
	another: "anudder", other: "udder", brother: "brudder", mother: "mudder", father: "fadder",
	weather: "wedder", through: "troo", film: "fillum", films: "fillums",
}

function irishSounds(text) {
	return dropG(text)
		.replace(/\b(?:another|other|brother|mother|father|weather|through|films?)\b/gi,
			word => matchCase(word, irishSpelling[word.toLowerCase()]))
		.replace(/\bth(?=(?:e|em|ey|eir|ere|en|ese|ose|is|at|an|ough|us)\b)/gi, th => th[0] === "T" ? "D" : "d")
		.replace(/th(?=r|ing|ink|irty|ank|ousand|ursday)|th\b/gi, th => th[0])
		.replace(/\b(?!spring|strin|[a-z]*thing)([a-z]{3,})ings\b/gi, "$1in’s")
}

const irish = withLabels({
	"Search widgets": "Have a look for widgets", "No matching widgets": "Not a single widget matches that.",
	"No matches": "No match at all.", "No notifications": "Not a word from anyone.",
	"Add holiday": "Put in a holiday", "Add widgets": "Put in some widgets",
	"Close widget list": "Close up the list", "Filter…": "Narrow it down…", "Save": "Save it so",
	"Cancel": "Leave it so",
}, voice({
	"activate": "get going with",
	"speech style": "way of talking", "good morning": "morning", "good afternoon": "how’s things",
	"good evening": "evening", "your name": "what they call you", "yourself": "your good self",
	"search settings": "have a look through the settings", "search": "look for", "choose": "pick out",
	"try again": "give it another go", "cancel": "leave it so", "done": "grand", "save changes": "keep the changes",
	"do not disturb": "give me a bit of peace", "new notification": "word just in", "no results": "not a thing turned up",
	"no matching": "not a single matching", "nothing": "not a thing", "a lot of": "a rake of", "a little": "a wee bit",
	"very": "fierce", "right now": "this minute", "go to": "head over to", "do you know": "would you know",
	"small": "wee", "great": "grand", "yes": "aye", "well done": "fair play to you",
}, irishSounds, [
	[/^Good (morning|afternoon|evening), you\.$/i, "How’s the form this $1?"],
	[/^Good (morning|afternoon|evening), (.+?)\.$/i, "How’s the form, $2?"],
	[/^I(?:['’]ve| have)? just ([a-z]+)(?=\s|[.!?]|$)/i, (match, verb) => {
		const action = recentActions[verb.toLowerCase()]
		return typeof action === "string" ? "I’m after " + action : match
	}],
	[/^(.+?) is back to its defaults\.$/i, "I’m after putting $1 back the way it was."],
	[/^Please (.+?)\.?$/i, "Will you $1, please?"],
	[confirm, "Will I $1?"], [empty, "There’s no sign of $1."], [failed, "I couldn’t manage to $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " would you like me to " + action + "?"],
]))

const patois = withLabels({
	"Search widgets": "Look fi a widget", "No matching widgets": "Mi nuh find no widget fi dat.",
	"No matches": "Nuttin’ match.", "Add holiday": "Add a holiday fi mi", "Add widgets": "Put in di widgets",
	"Close widget list": "Close di list", "Filter…": "Narrow it dung…", "Save": "Save dis",
	"Cancel": "Leave it",
}, voice({
	"good morning": "mawnin’", "good afternoon": "good aftanoon", "good evening": "good evenin’",
	"speech style": "how wi talk", "your name": "weh dem call yuh", "what's happening": "wah gwaan",
	"search settings": "look fi di settin’s", "search": "look fi", "settings": "settin’s",
	"try again": "try one more time", "cancel": "leave it", "done": "done an’ done",
	"remove": "tek out", "choose": "pick out", "show": "show mi", "hide": "put away", "close": "shut",
	"do not disturb": "mek mi rest", "no results": "mi nuh find nuttin’", "no notifications": "nuh message deh yah",
	"do not": "nuh", "don't": "nuh", "can't": "cyaan", "cannot": "cyaan", "want to": "waan",
	"you are": "yuh a", "you can": "yuh can", "you": "yuh", "your": "yuh", "me": "mi", "my": "mi",
	"the": "di", "this": "dis", "that": "dat", "these": "dem", "them": "dem", "with": "wid",
	"here": "yah", "where": "weh", "go to": "guh a", "to": "fi", "for": "fi", "and": "an’",
	"nothing": "nuttin’", "something": "someting", "small": "likkle", "little": "likkle",
	"three": "tree", "thing": "ting", "things": "tings", "thanks": "give thanks", "right now": "right yah now",
}, dropG, [
	[/^Good (?:morning|afternoon|evening), you\.$/i, "Wah gwaan?"],
	[/^Good (?:morning|afternoon|evening), (.+?)\.$/i, "Wah gwaan, $1?"],
	[/^Please (.+?)\.?$/i, "Mi beg yuh, $1."],
	[confirm, "Yuh waan mi fi $1?"], [empty, "Mi nuh find no $1."], [failed, "Mi couldn’t $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " yuh waan mi fi " + action + "?"],
], [
	"Nuff blessings fi $1!",
	"$& Big up yuhself!",
	"Mek wi celebrate $1 together!",
	"A $1 today! Enjoy yuhself!",
	"One love fi $1!",
]))

// Habitual “be” describes a recurring action. A current status uses a
// different construction, so “is playing” and “is usually playing” stay distinct.
const aave = withLabels({
	"Search widgets": "Look through the widgets", "No matching widgets": "Ain’t no matchin’ widgets",
	"No matches": "Nothing came up.", "Add holiday": "Put a holiday on there",
	"Add widgets": "Add some widgets", "Close widget list": "Close up the list", "Filter…": "Narrow it down…",
	"Save": "Save it", "Cancel": "Call it off",
}, voice({
	"activate": "go ahead and activate",
	"speech style": "how we talk", "your name": "what folks call you",
	"search settings": "look through the settings", "search": "look up", "choose": "pick",
	"save changes": "keep my changes", "try again": "give it another shot",
	"do not disturb": "let me be", "show": "let me see", "hide": "put away", "go to": "head to",
	"no results": "nothing came up", "no media playing": "nothing playing right now",
	"no notifications": "you ain’t got no notifications", "no matching": "ain’t no matching",
	"you are about to": "you finna", "you're about to": "you finna", "you’re about to": "you finna",
	"i'm about to": "i’m finna", "i’m about to": "i’m finna", "i am about to": "i’m finna",
	"want to": "wanna", "let me": "lemme", "give me": "gimme",
	"you don't have any": "you ain’t got no", "you don’t have any": "you ain’t got no",
	"you do not have any": "you ain’t got no", "there aren't any": "there ain’t no",
	"you are not": "you ain’t", "you aren't": "you ain’t", "it isn't": "it ain’t",
	"where is": "where’s", "what is": "what’s", "you all": "y’all", "everyone": "everybody",
}, dropG, [
	[/^Done$/i, "All set"],
	[/^Good (morning|afternoon|evening), you\.$/i, "How you doin’ this $1?"],
	[/^Good (morning|afternoon|evening), (.+?)\.$/i, "How you doin’ this $1, $2?"],
	[/^(I|You|We|They|He|She|It|Notifications|Widgets) (?:am|is|are) (usually|always|often) ([a-z]+ing\b.*)$/i, "$1 $2 be $3"],
	[/^(You|We|They|He|She|It|Notifications|Widgets) (?:is|are) ((?:still |already )?[a-z]+ing\b.*)$/i, "$1 $2"],
	[/^(I|You|We|They|He|She|It)(?:['’]ve|['’]s| have| has)? (?:just|already) (saved|changed|opened|closed|added|removed|sent|found|finished|reset)\b/i, "$1 done $2"],
	[/^(Wi-Fi|Bluetooth|Shuffle|Repeat) is (on|off)$/i, "$1 $2 right now"],
	[confirm, "You sure you wanna $1?"], [/^Are you (.+?)\?$/i, "You $1?"],
	[empty, "Ain’t no $1 here."], [failed, "I couldn’t $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " you wanna " + action + "?"],
], [
	"$& Hope y’all enjoy it!",
	"It’s $1! Y’all know what time it is.",
	"$1 snuck up on us! Y’all ready?",
	"We made it to $1, y’all!",
	"Sending y’all some love for $1!",
]))

// Button dialogue only makes sense as a whole line. Never splice an answer
// like “Second thoughts?” into an instruction that happens to mention Cancel.
const nameHint = "Used in the greeting on the desktop."
const speechHint = "Changes labels, buttons, hints and greetings throughout the shell. Choose Plain for the original wording."
const widgetHint = "Settings of a single widget are on the widget itself."
const noSettings = "No settings match “%1”. " + widgetHint

function dere(labels, lines) {
	const rules = [
		[/^Good (morning|afternoon|evening), (.+?)\.$/i, lines.greeting],
		[/^Activate (.+)$/i, lines.activate],
		[/^Go to Settings to activate (.+)$/i, lines.activationHint],
		[/^Reset all of (.+)$/, lines.resetAll],
		[/^Forget (.+?)\?$/, lines.forget],
		[confirm, lines.confirm], [empty, lines.empty], [failed, lines.failed],
	]
	return withLabels(labels, withCelebrations(lines.celebration, text => phrasing(text, rules)))
}

const tsundere = dere({
	"Speech style": "How I talk, okay?", "Settings": "My settings",
	"Search settings": "Which setting do you want?", "Search": "Look it up", "Filter…": "Filter it, then…",
	"Search widgets": "Which widget was it?", "Search fonts": "Pick a font already",
	"Search time zones": "Which time zone, then?", "No results": "I looked twice, okay? Nothing.",
	"No matches": "Nothing matches. I checked.",
	"No applications found": "I couldn’t find any apps. I did look!",
	"No matching widgets": "No matching widgets. I checked twice!",
	"No matching time zones": "No matching time zones. I checked!",
	"No notifications": "No notifications. I wasn’t waiting!",
	"No media playing": "Nothing’s playing. I like the quiet, okay?",
	"No notes": "No notes. I didn’t peek!", "Do not disturb": "Give me some quiet",
	"Clear all": "Fine, clear all", "Add widgets": "Add widgets, then",
	"Close widget list": "Just close the list", "Add holiday": "Add holiday, then",
	"Holiday greetings": "Holiday greetings, okay?", "Your name": "Your name, obviously",
	"Save changes": "Fine, I’ll save it", "Save": "Fine, save", "Cancel": "Just cancel",
	"Done": "Done. Happy?", "Undo": "Undo it, then", "Reset": "Reset already", "Try again": "One more try",
	"Remove": "Fine, remove", "Close": "Just close", "Open": "Fine, open",
	"Dates and messages": "Dates I remembered", "Holiday region": "Where you celebrate",
	"Greeting": "What I’ll say", "Letter case": "Caps or not, okay?", "Custom format": "Your own format",
	"Insert token": "Insert it, then", "No events": "No events. I checked, okay?",
	"No tray items": "Tray’s empty. I checked!", "No matching window": "No window matches, okay?",
	[nameHint]: "I need it for the desktop greeting, okay?",
	[speechHint]: "I’ll change how the shell talks, even the greetings. Pick Plain to get the original wording back, okay?",
	[noSettings]: "I checked, okay? Nothing matches “%1”. " + widgetHint,
}, {
	resetAll: "Reset all of $1? Really?", forget: "Forget $1? You’re sure?",
	greeting: "G-good $1, $2. I wasn’t waiting for you!",
	activate: "A-activate $1 already!",
	activationHint: "It’s in Settings. I only looked it up once, okay?",
	celebration: [
		"$& I just happened to remember.",
		"H-hey, it’s $1! Don’t make a big deal out of it.",
		"I got you a card for $1. It was on sale, okay?",
		"It’s $1. I saved you a slice, that’s all.",
		"You’re free for $1, right? …Just checking.",
	],
	confirm: "You really want to $1?", empty: "I checked twice! No $1.",
	failed: "I tried to $1, okay? It didn’t work.",
})

const kuudere = dere({
	"Speech style": "Speaking tone", "Settings": "Preferences", "Search settings": "Find a setting",
	"Search": "Find", "Filter…": "Narrow selection…", "Search widgets": "Find a widget",
	"Search fonts": "Find a typeface", "Search time zones": "Find a time zone",
	"No results": "No results. I checked.", "No matches": "No match",
	"No applications found": "No applications. I checked twice.",
	"No matching widgets": "No widget matches.", "No matching time zones": "No matching zones.",
	"No notifications": "No alerts. All quiet.", "No media playing": "Playback idle.",
	"No notes": "Blank notebook.", "No events": "Calendar clear.", "Do not disturb": "Silence alerts",
	"Clear all": "Dismiss all", "Add widgets": "Select widgets", "Close widget list": "Close list",
	"Add holiday": "New holiday", "Holiday greetings": "Holiday wishes", "Your name": "Name",
	"Save changes": "Save edits", "Save": "Save edits", "Cancel": "Cancel", "Done": "Done",
	"Undo": "Undo edit", "Reset": "Reset to default", "Try again": "Retry", "Remove": "Remove",
	"Close": "Dismiss", "Open": "Open", "Dates and messages": "Dates and lines", "Holiday region": "Region",
	"Greeting": "Message", "Letter case": "Capitalisation", "Custom format": "Format pattern",
	"Insert token": "Insert token", "No tray items": "Tray empty.",
	"No matching window": "No window matches.",
	[nameHint]: "For the desktop greeting. I’ll remember.",
	[speechHint]: "Applies to shell text and greetings. Plain restores the original wording.",
	[noSettings]: "No setting matches “%1”. " + widgetHint,
}, {
	resetAll: "Restore defaults for $1", forget: "Forget $1? Confirm.",
	greeting: (_, period, name) => period[0].toUpperCase() + period.slice(1) + ", " + name + ". I made tea.",
	activate: "$1. Activation pending.",
	activationHint: "Open Settings. I’ll wait.",
	celebration: [
		"It’s $1. I remembered.",
		"$& Your tea’s getting cold.",
		"I cleared my schedule for $1. If you’re free.",
		"$1. Two plates, as usual.",
		"I suppose we could spend $1 together.",
	],
	confirm: "Proceed to $1?",
	empty: "No $1. I checked.", failed: "Unable to $1.",
})

const dandere = dere({
	"Speech style": "How I sound…", "Settings": "Um… settings", "Search settings": "Which setting…?",
	"Search": "Search…", "Filter…": "Filter a little…", "Search widgets": "Which widget…?",
	"Search fonts": "A font you like…?", "Search time zones": "Um… which time zone?",
	"No results": "I… didn’t find anything.", "No matches": "Nothing matches…",
	"No applications found": "I couldn’t find any apps…",
	"No matching widgets": "Um… none of the widgets match.",
	"No matching time zones": "I looked… no time zones match.", "No notifications": "No alerts yet…",
	"No media playing": "Um… nothing’s playing.", "No notes": "No notes yet…",
	"Do not disturb": "Quiet, please…", "Clear all": "Clear all…?", "Add widgets": "Add widgets…?",
	"Close widget list": "Close the list…", "Add holiday": "Add holiday…?",
	"Holiday greetings": "Holiday wishes…", "Your name": "Your name…?", "Save changes": "Save changes…?",
	"Save": "Save…?", "Cancel": "Cancel…", "Done": "I’m done…", "Undo": "Undo…?", "Reset": "Reset…?",
	"Try again": "Try again…?", "Remove": "Remove…?", "Close": "Close…", "Open": "Open…?",
	"Dates and messages": "Dates and wishes…", "Holiday region": "Where you celebrate…",
	"Greeting": "A little wish…", "Letter case": "Um… capitals?", "Custom format": "Your own words…",
	"Insert token": "Add a token…", "No events": "No plans yet…", "No tray items": "The tray’s empty…",
	"No matching window": "I… can’t find that window.",
	[nameHint]: "I’d like to greet you by name on the desktop…",
	[speechHint]: "I can change the labels, hints and greetings… Plain brings the original words back.",
	[noSettings]: "I… couldn’t find “%1”. " + widgetHint,
}, {
	resetAll: "Um… reset all of $1?", forget: "Is it okay to forget $1…?",
	greeting: "Um… good $1, $2. I’m glad you’re here.",
	activate: "Um… could you activate $1?",
	activationHint: "It’s in Settings… if you have a moment.",
	celebration: [
		"I… wanted to wish you a lovely $1.",
		"Um… $&",
		"Could I sit with you for $1…?",
		"I made you something for $1… here.",
		"It’s $1… I practised saying this all week.",
	],
	confirm: "Um… is it okay if I $1?",
	empty: "I looked, but… I couldn’t find any $1.", failed: "I couldn’t quite $1…",
})

const deredere = dere({
	"Speech style": "How we chat", "Settings": "Our settings", "Search settings": "Let’s find a setting!",
	"Search": "Let’s search!", "Filter…": "Let’s filter!", "Search widgets": "Let’s find a widget!",
	"Search fonts": "Find a font you love!", "Search time zones": "Let’s find a time zone!",
	"No results": "No luck yet. Let’s keep looking!", "No matches": "Nothing matches yet! ♡",
	"No applications found": "No apps here yet. Let’s get some!",
	"No matching widgets": "No matching widgets. Try another name!",
	"No matching time zones": "No time zones match. Try a city!", "No notifications": "All caught up! ♡",
	"No media playing": "Nothing’s playing. Pick us a song!", "No notes": "A blank page for us! ♡",
	"Do not disturb": "Quiet time together", "Clear all": "Clear them all!",
	"Add widgets": "Let’s add widgets!", "Close widget list": "Close our list",
	"Add holiday": "Add holiday! ♡", "Holiday greetings": "Holiday cheer! ♡",
	"Your name": "Your lovely name", "Save changes": "Save our changes!", "Save": "Save it!",
	"Cancel": "Cancel for now", "Done": "All done! ♡", "Undo": "Undo it!", "Reset": "Reset it!",
	"Try again": "Let’s retry!", "Remove": "Remove it", "Close": "Close it up", "Open": "Open it up!",
	"Dates and messages": "Our holiday cards", "Holiday region": "Where we celebrate",
	"Greeting": "A little wish ♡", "Letter case": "Big or little letters?",
	"Custom format": "Our own format", "Insert token": "Add a token!", "No events": "A free day for us! ♡",
	"No tray items": "A tidy little tray!", "No matching window": "No match! Let’s try another window.",
	[nameHint]: "I get to say your name every time I greet you on the desktop! ♡",
	[speechHint]: "Let’s pick a voice for the whole shell, greetings too! Choose Plain for the original words. ♡",
	[noSettings]: "No luck with “%1” yet! ♡ " + widgetHint,
}, {
	resetAll: "Give all of $1 a fresh start!", forget: "Shall we forget $1 together?",
	greeting: "Good $1, $2! I’m so glad to see you! ♡",
	activate: "Let’s activate $1 together! ♡",
	activationHint: "Meet me in Settings!",
	celebration: [
		"$& Let’s celebrate together! ♡",
		"It’s $1! Come here, you! ♡",
		"Guess who gets the first hug of $1? You!",
		"I get to spend $1 with you! ♡",
		"A toast to $1 and my favourite person!",
	],
	confirm: "Shall we $1 together?",
	empty: "No $1 yet. Let’s keep looking!", failed: "We couldn’t $1. Let’s try again!",
})

const yandere = dere({
	"Speech style": "The voice you chose", "Settings": "Our settings",
	"Search settings": "Which setting did you change?", "Search": "Track down",
	"Filter…": "Narrow my search…", "Search widgets": "Find our widgets",
	"Search fonts": "Which font caught your eye?", "Search time zones": "Whose time zone?",
	"No results": "I looked everywhere. Nothing.", "No matches": "Nothing matches. I made sure.",
	"No applications found": "No apps. Just us.",
	"No matching widgets": "No match. I checked every widget for you.",
	"No matching time zones": "I checked every time zone. No match.",
	"No notifications": "No alerts. Just us.", "No media playing": "Nothing’s playing. I can hear you now.",
	"No notes": "No notes. I’d have remembered.", "Do not disturb": "Quiet. Just us.",
	"Clear all": "Clear them all for me", "Add widgets": "Add our widgets",
	"Close widget list": "Close our list", "Add holiday": "Add our holiday",
	"Holiday greetings": "Our holidays", "Your name": "Your name, by heart",
	"Save changes": "Save our changes", "Save": "Save for us", "Cancel": "Cancel for me",
	"Done": "Done for you", "Undo": "Undo for me", "Reset": "Reset our edits", "Try again": "Retry for me",
	"Remove": "Remove it", "Close": "Close for now", "Open": "Open for me",
	"Dates and messages": "Our dates and messages", "Holiday region": "Where we celebrate",
	"Greeting": "Our little message", "Letter case": "Our capitals", "Custom format": "Our secret format",
	"Insert token": "Add our token", "No events": "No events. You’re free, right?",
	"No tray items": "An empty tray. Just us.",
	"No matching window": "I checked every window for you. No match.",
	[nameHint]: "I put your name on the desktop so I can greet you every day.",
	[speechHint]: "You’ll hear me in every label, hint and greeting. Pick Plain if you miss the old words.",
	[noSettings]: "I searched everywhere for “%1”. Nothing. " + widgetHint,
}, {
	resetAll: "Reset all of $1. Even our edits.", forget: "Forget $1? I’ll remember for both of us.",
	greeting: "Good $1, $2. I’ve been waiting for you.",
	activate: "Activate $1 for me. ♡",
	activationHint: "Go straight to Settings. I’ll be watching.",
	celebration: [
		"I marked $1 on our calendar. Just us, right?",
		"$& I turned off the doorbell. ♡",
		"You saved $1 for me, didn’t you?",
		"It’s $1. I told everyone we’re busy.",
		"I made plans for $1. You only need me. ♡",
	],
	confirm: "You want me to $1? You’re sure?",
	empty: "I checked everywhere for you. No $1.", failed: "I couldn’t $1. I’ll keep trying for you.",
})

const himedere = dere({
	"Speech style": "Court etiquette", "Settings": "Royal settings",
	"Search settings": "Fetch my preferences", "Search": "Search for me", "Filter…": "Refine the list…",
	"Search widgets": "Find me a widget", "Search fonts": "Summon the typefaces",
	"Search time zones": "Consult the palace clocks", "No results": "No results worthy of a princess.",
	"No matches": "None meet my standards.", "No applications found": "My staff found no applications.",
	"No matching widgets": "No widget meets my requirements.",
	"No matching time zones": "No such zone in my atlas.",
	"No notifications": "No dispatches at court today.",
	"No media playing": "Nothing’s playing. Where’s my orchestra?", "No notes": "My diary is empty.",
	"Do not disturb": "No interruptions", "Clear all": "Dismiss them all",
	"Add widgets": "Bring me widgets", "Close widget list": "Dismiss the list",
	"Add holiday": "Add a feast day", "Holiday greetings": "Royal festivities",
	"Your name": "How shall I address you?", "Save changes": "Save as ordered", "Save": "Save by decree",
	"Cancel": "Cancel this", "Done": "It is done", "Undo": "Undo at once", "Reset": "Reset as ordered",
	"Try again": "Retry, properly", "Remove": "Remove this", "Close": "Dismiss this", "Open": "Open for me",
	"Dates and messages": "The court calendar", "Holiday region": "My realm", "Greeting": "My proclamation",
	"Letter case": "Use of capitals", "Custom format": "My own wording", "Insert token": "Insert a token",
	"No events": "No engagements today.", "No tray items": "Nothing on my tray?",
	"No matching window": "My staff found no matching window.",
	[nameHint]: "I shall address you by this name on the desktop.",
	[speechHint]: "The whole shell shall speak as I decree. Choose Plain to restore the original wording.",
	[noSettings]: "My staff found no setting for “%1”. " + widgetHint,
}, {
	resetAll: "Restore all of $1 by decree", forget: "Shall I order the court to forget $1?",
	greeting: "Good $1, $2. You may approach.",
	activate: "I command you to activate $1!",
	activationHint: "Off to Settings with you. Chop chop!",
	celebration: [
		"I expect a banquet for $1!",
		"$& You may sit beside me today.",
		"Bring out the good china. It’s $1!",
		"For $1, I grant you the first dance.",
		"A parade for $1? How thoughtful of you.",
	],
	confirm: "Shall I have the staff $1?",
	empty: "My attendants found no $1.", failed: "My attendants couldn’t $1.",
})

const smugdere = dere({
	"Speech style": "My impeccable delivery", "Settings": "My settings",
	"Search settings": "Let me find that setting", "Search": "Watch me search",
	"Filter…": "Give me a clue…", "Search widgets": "Which widget? I’ll find it.",
	"Search fonts": "I know just the font", "Search time zones": "Test my geography",
	"No results": "Even I drew a blank.", "No matches": "No matches. Called it.",
	"No applications found": "No apps. See? I told you.",
	"No matching widgets": "Even I can’t find that widget.",
	"No matching time zones": "No matching zones. Need my atlas?",
	"No notifications": "No alerts. Holding your applause?",
	"No media playing": "Nothing’s playing. Enjoy my voice instead.",
	"No notes": "No notes. I’ve got it memorised.", "Do not disturb": "Silence, please",
	"Clear all": "Clear all, obviously", "Add widgets": "Add my widgets",
	"Close widget list": "Close the list", "Add holiday": "Add a holiday",
	"Holiday greetings": "My holiday cards", "Your name": "Your name, of course",
	"Save changes": "Save my edits", "Save": "Save, obviously", "Cancel": "Cancel, then",
	"Done": "Done. Easy.", "Undo": "Undo my work?", "Reset": "Reset, of course",
	"Try again": "Watch me retry", "Remove": "Remove, then", "Close": "Close it, then",
	"Open": "Open it, then", "Dates and messages": "Dates I never miss",
	"Holiday region": "Where I send the cards", "Greeting": "My opening line",
	"Letter case": "My use of capitals", "Custom format": "My signature format",
	"Insert token": "Insert a token", "No events": "No events. I checked before you asked.",
	"No tray items": "Empty tray. Spotless.", "No matching window": "Even I can’t find that window.",
	[nameHint]: "I’ll use it in your desktop greeting. See? I know your name.",
	[speechHint]: "Even the greetings are in my voice. Pick Plain if you miss the original wording.",
	[noSettings]: "Even I couldn’t find “%1”. " + widgetHint,
}, {
	resetAll: "Reset all of $1. Miss my defaults?", forget: "Forget $1? I knew you’d ask.",
	greeting: "Good $1, $2. Miss me already?",
	activate: "Still haven’t activated $1?",
	activationHint: "It’s in Settings. Want me to point at it?",
	celebration: [
		"$& Beat you to it. ♡",
		"Guess who remembered $1 first? Go on, guess.",
		"I got you exactly what you wanted for $1. I know that face.",
		"It’s $1. You can stop hiding the card now.",
		"You saved me a seat for $1? How predictable. Scoot over. ♡",
	],
	confirm: "Ready to let me $1, then?",
	empty: "No $1. Told you so.", failed: "I couldn’t $1. You saw nothing.",
})

const brat = dere({
	"Speech style": "My voice, my rules", "Settings": "My settings",
	"Search settings": "Dig through settings", "Search": "Go look", "Filter…": "Be specific…",
	"Search widgets": "Find me a widget", "Search fonts": "Find a cooler font",
	"Search time zones": "Find my time zone", "No results": "Nothing. Can we go now?",
	"No matches": "Nothing matches. Next!",
	"No applications found": "No apps? What am I supposed to play with?",
	"No matching widgets": "None of these widgets match!",
	"No matching time zones": "No zones match. Just use mine!",
	"No notifications": "No alerts. Pay attention to me!",
	"No media playing": "Nothing’s playing. Put something on!", "No notes": "No notes. I hate homework.",
	"Do not disturb": "Leave me alone", "Clear all": "Clear all!", "Add widgets": "More widgets!",
	"Close widget list": "Shut the list!", "Add holiday": "Add a holiday!",
	"Holiday greetings": "My holidays", "Your name": "What do I call you?", "Save changes": "Fine, save it",
	"Save": "Save it", "Cancel": "Nah, cancel", "Done": "Done. Happy?", "Undo": "Undo it",
	"Reset": "Reset it?!", "Try again": "Fiiine, retry", "Remove": "Remove it!", "Close": "Shut it",
	"Open": "Open up!", "Dates and messages": "Dates and presents",
	"Holiday region": "Where I get days off", "Greeting": "My turn to talk",
	"Letter case": "Caps if I want!", "Custom format": "My own format", "Insert token": "Put a token in",
	"No events": "No events. I’m bored!", "No tray items": "Who emptied my tray?!",
	"No matching window": "No windows match!",
	[nameHint]: "I need a name for the desktop greeting. I’m picking one if you don’t.",
	[speechHint]: "I get to talk everywhere, even in the greetings! Pick Plain to put the old words back.",
	[noSettings]: "Nothing matches “%1”. Can we stop looking now? " + widgetHint,
}, {
	resetAll: "Reset all of $1?!", forget: "Can we forget $1 already?",
	greeting: "Good $1, $2. Five more minutes!",
	activate: "Ugh, activate $1 already!",
	activationHint: "You go to Settings. I did it last time.",
	celebration: [
		"$& I get first pick!",
		"It’s $1! I called dibs on the corner piece.",
		"If I dress up for $1, you’re doing it too.",
		"We’re staying up late for $1. I already decided.",
		"For $1, I want the big one. Yes, that one.",
	],
	confirm: "Do I really have to $1?",
	empty: "No $1. I’m bored.", failed: "I couldn’t $1. Who designed this thing?!",
})

const mesugaki = dere({
	"Speech style": "My voice. Too much?", "Settings": "Settings. Lost?",
	"Search settings": "Lost in settings again?", "Search": "Search. Need a hint?",
	"Filter…": "Need a filter?", "Search widgets": "Can you find that widget?",
	"Search fonts": "Need a bigger font?", "Search time zones": "Know your time zones?",
	"No results": "Lost something? …Wait, where’d it go?",
	"No matches": "Bet you can’t find a match. …Me neither.",
	"No applications found": "No apps? …Hey, I didn’t hide them!",
	"No matching widgets": "No matching widgets. …I looked too!",
	"No matching time zones": "No zone matches. …I can read a map!",
	"No notifications": "No alerts. Checking again? Aww.",
	"No media playing": "Nothing playing? …You heard me humming?!",
	"No notes": "No notes. …You remembered all that?", "Do not disturb": "Quiet time already?",
	"Clear all": "Clear all? Shy?", "Add widgets": "Add widgets, go on",
	"Close widget list": "Close list. Done?", "Add holiday": "Add holiday, huh?",
	"Holiday greetings": "Holiday cards. Miss me?", "Your name": "Got a name, genius?",
	"Save changes": "Save edits, scaredy-cat", "Save": "Better save it", "Cancel": "Cancel? Scared?",
	"Done": "Done already?", "Undo": "Undo? Regrets?", "Reset": "Reset? Oops!",
	"Try again": "Retry? Nervous?", "Remove": "Dare to remove?", "Close": "Close it, chicken",
	"Open": "Dare to open?", "Dates and messages": "Dates. Got a pen?",
	"Holiday region": "Where’s the party?", "Greeting": "Your opening move",
	"Letter case": "Scared of capitals?", "Custom format": "Your comeback",
	"Insert token": "Insert a token?", "No events": "No events. …Want to make plans?",
	"No tray items": "Empty tray. …I didn’t touch it!",
	"No matching window": "Lost a window? …I can’t find it either!",
	[nameHint]: "I use it to tease you on the desktop. …I mean, greet you!",
	[speechHint]: "Think you can handle me on every label and greeting? …Plain brings the original words back.",
	[noSettings]: "Can’t find “%1”? …Wait, I can’t either. " + widgetHint,
}, {
	resetAll: "Reset all of $1? Big talk.", forget: "Forget $1? …You’d remember me, right?",
	greeting: "Good $1, $2. Still sleepy? …I didn’t yawn!",
	activate: "Need help activating $1?",
	activationHint: "It’s in Settings. …I knew you knew that!",
	celebration: [
		"$& Hey, you were supposed to say it back!",
		"All dressed up for $1? …Quit looking at my outfit!",
		"I bet you forgot $1. …Wait, that’s for me?",
		"It’s $1! Go on, read my card. Wait, not out loud!",
		"Got a plus-one for $1? …M-me?!",
	],
	confirm: "Want me to $1? Scared to do it yourself?",
	empty: "No $1. Want me to check under your bed?", failed: "I couldn’t $1. H-hey, quit grinning!",
})

const cockney = withLabels({
	"Search widgets": "Have a butcher’s at the widgets", "No matching widgets": "No joy with those widgets.",
	"No matches": "No luck there.", "No notifications": "No messages, guv.", "Add holiday": "Pop in a holiday",
	"Add widgets": "Pop in some widgets", "Close widget list": "Shut the list", "Filter…": "Narrow it down…",
	"Search settings": "Have a look at settings", "Save": "Save it, guv", "Cancel": "Call it off",
}, voice({
	"good morning": "mornin’", "good afternoon": "afternoon", "good evening": "evenin’",
	"your": "yer", "speech style": "patter", "search": "take a butcher’s at",
	"look": "butcher’s hook", "phone": "dog and bone", "time": "bird lime", "money": "bread and honey",
	"settings": "bits and bobs", "cancel": "leave it out", "done": "sorted", "no results": "no joy",
}, text => dropG(text).replace(/, you([.!?]*)$/, ", guv$1").replace(/\b[hH](?=[aeiou])/g, "’")
	.replace(/\b[Tt]h(?=i(?:ng|nk)|r|ou(?:sand|ght))/g, sound => sound[0] === "T" ? "F" : "f")
	.replace(/([aeiou])th(?=[aeiou])/gi, "$1v")
	.replace(/([aeiou])tt?(?=[aeiou])/gi, "$1’"), [
	[empty, "Can’t find any $1."], [confirm, "Fancy a go? Shall I $1?"],
]))

function stutter(text) {
	// Repeat the onset of a phrase, not every word or a numeric format argument.
	return text.replace(/(^|[.!?,;:]\s+)([A-Za-z])(?=[A-Za-z])/g, "$1$2-$2")
}

function softS(text) {
	return text.replace(/ss?|zz?/gi, sound => sound[0] === sound[0].toUpperCase() ? "Th" : "th")
}

function softR(text) {
	return text.replace(/[rR]/g, letter => letter === "R" ? "W" : "w")
}

function pigLatin(text) {
	return text.replace(/[A-Za-z]+/g, word => {
		const start = word.search(/[aeiou]/i)
		if (start < 0) return word
		const lower = word.toLowerCase()
		const result = start === 0 ? lower + "yay" : lower.slice(start) + lower.slice(0, start) + "ay"
		if (word === word.toUpperCase()) return result.toUpperCase()
		return word[0] === lower[0] ? result : result[0].toUpperCase() + result.slice(1)
	})
}

function alternating(text) {
	let upper = false
	return text.replace(/[a-z]/gi, letter => {
		upper = !upper
		return upper ? letter.toUpperCase() : letter.toLowerCase()
	})
}

const digits = { a: "4", e: "3", i: "1", o: "0", s: "5", t: "7" }

export const styles = [
	{ value: "plain", label: qsTranslate("Speech", "Plain") },
	{ value: "custom", label: qsTranslate("Speech", "Custom") },
	{ value: "owo", label: qsTranslate("Speech", "Owo-speak"), transform: soften },
	{ value: "ermahgerd", label: qsTranslate("Speech", "Ermahgerd"), transform: ermahgerd },
	{ value: "doge", label: qsTranslate("Speech", "Doge"), transform: doge },
	{ value: "lolcat", label: qsTranslate("Speech", "LOLCAT"), transform: lolcat },
	{ value: "royal", label: qsTranslate("Speech", "Royal Decree"), transform: royal },
	{ value: "nya", label: qsTranslate("Speech", "Nya"), transform: nya },
	{ value: "irish", label: qsTranslate("Speech", "Irish English"), transform: irish },
	{ value: "patois", label: qsTranslate("Speech", "Jamaican Patois"), transform: patois },
	{ value: "aave", label: qsTranslate("Speech", "AAVE"), transform: aave },
	{ value: "tsundere", label: qsTranslate("Speech", "Tsundere"), transform: tsundere },
	{ value: "kuudere", label: qsTranslate("Speech", "Kuudere"), transform: kuudere },
	{ value: "dandere", label: qsTranslate("Speech", "Dandere"), transform: dandere },
	{ value: "deredere", label: qsTranslate("Speech", "Deredere"), transform: deredere },
	{ value: "yandere", label: qsTranslate("Speech", "Yandere"), transform: yandere },
	{ value: "himedere", label: qsTranslate("Speech", "Himedere"), transform: himedere },
	{ value: "smugdere", label: qsTranslate("Speech", "Smugdere"), transform: smugdere },
	{ value: "brat", label: qsTranslate("Speech", "Brat"), transform: brat },
	{ value: "mesugaki", label: qsTranslate("Speech", "Mesugaki"), transform: mesugaki },
	{ value: "scots", label: qsTranslate("Speech", "Scots"), transform: scots },
	{ value: "cockney", label: qsTranslate("Speech", "Cockney"), transform: cockney },
	{ value: "stutter", label: qsTranslate("Speech", "Stutter"), transform: stutter },
	{ value: "softS", label: qsTranslate("Speech", "Lisp (S → TH)"), transform: softS },
	{ value: "softR", label: qsTranslate("Speech", "R → W"), transform: softR },
	{ value: "aussie", label: qsTranslate("Speech", "Aussie"), transform: aussie },
	{ value: "cowboy", label: qsTranslate("Speech", "Cowboy"), transform: cowboy },
	{ value: "vampire", label: qsTranslate("Speech", "Vampire"), transform: vampire },
	{ value: "snake", label: qsTranslate("Speech", "Snake"), transform: snake },
	{ value: "valley", label: qsTranslate("Speech", "Valley girl"), transform: valley },
	{ value: "echo", label: qsTranslate("Speech", "Echo"), transform: text =>
		text.replace(/([^\s.!?]+)([.!?]*)$/, "$1… $1… $1$2") },
	{ value: "pirate", label: qsTranslate("Speech", "Pirate"), transform: pirate },
	{ value: "cat", label: qsTranslate("Speech", "Cat"), transform: cat },
	{ value: "bard", label: qsTranslate("Speech", "Bard"), transform: bard },
	{ value: "pigLatin", label: qsTranslate("Speech", "Pig Latin"), transform: pigLatin },
	{ value: "leet", label: qsTranslate("Speech", "Leetspeak"), transform: text =>
		text.replace(/[aeiost]/gi, letter => digits[letter.toLowerCase()]) },
]

export const cases = [
	{ value: "original", label: qsTranslate("Speech", "Keep case") },
	{ value: "upper", label: qsTranslate("Speech", "Uppercase"), transform: text => text.toUpperCase() },
	{ value: "lower", label: qsTranslate("Speech", "Lowercase"), transform: text => text.toLowerCase() },
	{ value: "alternating", label: qsTranslate("Speech", "Alternating case"), transform: alternating },
]

const latin = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"

// Each slot is one Unicode code point, including mathematical letters outside the BMP.
// Preserve Qt's %1 arguments until the caller supplies the original data.
function remap(chars) {
	return text => text.replace(/%[0-9]+|[A-Za-z0-9]/g, token =>
		token.length === 1 ? chars[latin.indexOf(token)] ?? token : token)
}

// Qt's Array.from(string) splits surrogate pairs, including mathematical letters.
export function glyphs(input) {
	return input.match(/[\uD800-\uDBFF][\uDC00-\uDFFF]|[\s\S]/g) ?? []
}

export function customAlphabet(input) {
	const chars = glyphs(input)
	if (![26, 52, 62].includes(chars.length)) return null
	return remap(chars.length === 26 ? chars.concat(chars) : chars)
}

// Some mathematical alphabets use symbols from the older Letterlike Symbols block.
function alphabet(value, label, first, numbers, exceptions = {}) {
	const chars = Array.from(latin, (letter, index) => {
		if (exceptions[letter]) return exceptions[letter]
		if (index < 52) return String.fromCodePoint(first + index)
		return numbers ? String.fromCodePoint(numbers + index - 52) : letter
	})
	return { value, label, transform: remap(chars) }
}

export const alphabets = [
	{ value: "normal", label: qsTranslate("Speech", "Original") },
	{ value: "customAlphabet", label: qsTranslate("Speech", "Custom alphabet") },
	{ value: "wide", label: qsTranslate("Speech", "Fullwidth"), transform: text =>
		text.replace(/%[0-9]+|[!-~]/g, token => token.length > 1 ? token : String.fromCharCode(token.charCodeAt(0) + 0xfee0)) },
	alphabet("bold", qsTranslate("Speech", "Bold"), 0x1d400, 0x1d7ce),
	alphabet("italic", qsTranslate("Speech", "Italic"), 0x1d434, null, { h: "ℎ" }),
	alphabet("boldItalic", qsTranslate("Speech", "Bold italic"), 0x1d468),
	alphabet("script", qsTranslate("Speech", "Script"), 0x1d49c, null,
		{ B: "ℬ", E: "ℰ", F: "ℱ", H: "ℋ", I: "ℐ", L: "ℒ", M: "ℳ", R: "ℛ", e: "ℯ", g: "ℊ", o: "ℴ" }),
	alphabet("boldScript", qsTranslate("Speech", "Bold script"), 0x1d4d0),
	alphabet("fraktur", qsTranslate("Speech", "Fraktur"), 0x1d504, null,
		{ C: "ℭ", H: "ℌ", I: "ℑ", R: "ℜ", Z: "ℨ" }),
	alphabet("boldFraktur", qsTranslate("Speech", "Bold Fraktur"), 0x1d56c),
	alphabet("doubleStruck", qsTranslate("Speech", "Double-struck"), 0x1d538, 0x1d7d8,
		{ C: "ℂ", H: "ℍ", N: "ℕ", P: "ℙ", Q: "ℚ", R: "ℝ", Z: "ℤ" }),
	alphabet("sans", qsTranslate("Speech", "Sans serif"), 0x1d5a0, 0x1d7e2),
	alphabet("sansBold", qsTranslate("Speech", "Sans serif bold"), 0x1d5d4, 0x1d7ec),
	alphabet("sansItalic", qsTranslate("Speech", "Sans serif italic"), 0x1d608),
	alphabet("sansBoldItalic", qsTranslate("Speech", "Sans serif bold italic"), 0x1d63c),
	alphabet("mono", qsTranslate("Speech", "Monospace"), 0x1d670, 0x1d7f6),
	alphabet("circled", qsTranslate("Speech", "Circled"), 0x24b6, 0x245f, { 0: "⓪" }),
]

export const tokens = [...styles, ...cases, ...alphabets].filter(style => style.transform)
const transforms = new Map(tokens.map(style => [style.value, style.transform]))
const caseTransforms = new Map(cases.map(style => [style.value, style.transform]))
const alphabetTransforms = new Map(alphabets.map(style => [style.value, style.transform]))

// A case or fullwidth preset saved as a speech style still has its original label.
export function voices(current) {
	const legacy = tokens.find(item => item.value === current)
	return legacy && !styles.includes(legacy) ? styles.concat(legacy) : styles
}

// Expand each token once. Input and replacement text are always literal, even
// if a user name contains braces or replacement characters like $&.
export function render(text, pattern, year) {
	let inserted = false
	const output = pattern.replace(/\{([a-zA-Z]+(?:\|[a-zA-Z]+)*)\}/g, (token, expression) => {
		let result = text
		for (const name of expression.split("|")) {
			if (name === "text" || name === "plain") continue
			const transform = transforms.get(name)
			if (!transform) return token
			result = transform(result, year)
		}
		inserted = true
		return result
	})
	// An incomplete pattern must never blank the entire shell.
	return inserted ? output : text
}

export function format(text, style, override, pattern = "✦ {text} ✦", letterCase = "original", alphabet = "normal", glyphs = "", year) {
	let output = text
	if (style !== "plain" && override?.trim()) output = override.trim()
	else if (!text?.trim()) return ""
	else if (style === "custom") output = render(text, pattern, year)
	else if (transforms.has(style)) output = transforms.get(style)(text, year)

	// The alphabet runs last because mathematical letters don't have Unicode case mappings.
	const changeCase = caseTransforms.get(letterCase)
	if (changeCase) output = changeCase(output)
	const remapLetters = alphabet === "customAlphabet" ? customAlphabet(glyphs) : alphabetTransforms.get(alphabet)
	return remapLetters ? remapLetters(output) : output
}
