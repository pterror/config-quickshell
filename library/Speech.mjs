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

const aussie = voice({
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
])

const cowboy = voice({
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
])

const pirate = voice({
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
])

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

const bard = voice({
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
])

const vampire = voice({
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
])

const cat = voice({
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
])

const valley = voice({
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
])

const snake = voice({
	"save changes": "keep the new skin", "new notification": "a rattle", "change": "shed and renew",
	"your": "your own", "here": "in the nest", "hide": "coil up", "show": "uncoil",
	"good morning": "rise and shine", "good afternoon": "sunbathing time", "good evening": "dusk has fallen",
	"you can": "you may", "speech style": "hiss", "settings": "scales", "search": "sense",
	"remove": "shed", "reset": "moult", "cancel": "slither back", "done": "set", "notifications": "rattles",
}, text => text.replace(/, you([.!?]*)$/, ", little mouse$1").replace(/[Ss]+/g, sound => sound[0] + "ss"), [
	[confirm, "Shall I $1?"], [empty, "I sense no $1."], [failed, "I could not $1."],
	[target, (_, noun, action) => "Which " + noun.toLowerCase() + " should I " + action + "?"],
])

const royal = voice({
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
])

const nya = voice({
	"good morning": "ohayō nya", "good afternoon": "konnyachiwa", "good evening": "konbannya",
	"you": "nyou", "your": "nyour", "me": "mew", "happy": "a pawsitively happy", "speech style": "nya dialect", "settings": "pawnel", "notifications": "mews",
	"search": "paw through", "save": "keep safe", "remove": "paw away", "cancel": "nyope", "done": "all done",
	"do not disturb": "sleepy time", "yes": "hai", "no results": "nyothing here", "please": "pretty please",
}, text => text.replace(/([nN])(?=[aeiou])/gi, "$1y")
	.replace(/\b([mM])e(?=ow\b)/g, "$1ya")
	.replace(/\b([mM])y\b/g, "$1yai").replace(/\b([oO])ne\b/g, "$1nye"), [
	[empty, "I couldn’t find any $1."], [confirm, "Should I $1 for you?"],
])

const scots = voice({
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
])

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

const irish = voice({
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
])

const patois = voice({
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
])

// Habitual “be” describes a recurring action. A current status uses a
// different construction, so “is playing” and “is usually playing” stay distinct.
const aave = voice({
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
])

// Keep character dialogue separate from the vocabulary for short controls.
// Names, holiday titles and action arguments in the dialogue are literal.
function dere(words, lines) {
	const label = voice(words)
	const rules = [
		[/^Good (morning|afternoon|evening), (.+?)\.$/i, lines.greeting],
		[/^Activate (.+)$/i, lines.activate],
		[/^Go to Settings to activate (.+)$/i, lines.activationHint],
		[confirm, lines.confirm], [empty, lines.empty], [failed, lines.failed],
	]
	return withCelebrations(lines.celebration, text => {
		const dialogue = phrasing(text, rules)
		return dialogue === text ? label(text) : dialogue
	})
}

const tsundere = dere({
	"speech style": "how I talk, okay?", "search settings": "search settings yourself", "search": "look it up",
	"save changes": "fine, I’ll save it", "save": "fine, save", "cancel": "forget it!", "done": "there. happy?",
	"reset": "reset already", "try again": "one more chance", "close": "just close", "open": "fine, open",
	"no results": "I looked, okay? Nothing.", "no notifications": "I wasn’t waiting for messages!",
	"do not disturb": "give me some space", "you can": "I suppose you could", "you should": "you’d better",
	"if you want to": "if you really have to", "please": "just", "choose": "make up your mind and pick",
}, {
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
	"speech style": "tone", "search settings": "find setting", "save changes": "save edits", "cancel": "stop",
	"reset": "restore defaults", "try again": "retry", "done": "handled", "choose": "select", "please": "kindly",
	"no results": "no match", "no notifications": "all quiet", "do not disturb": "silence alerts",
	"your name": "name", "you can": "you may", "you should": "best to", "go to": "proceed to",
	"good": "adequate", "very": "quite", "right now": "now", "as soon as possible": "at once",
}, {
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
	"speech style": "how I sound…", "search settings": "maybe look in settings…", "search": "look for…",
	"save changes": "save these…?", "cancel": "never mind…", "done": "I think that’s it…",
	"try again": "could we retry?", "choose": "maybe pick", "reset": "start over…?", "reply": "say something…",
	"no results": "I… didn’t find anything.", "no notifications": "no one’s written yet…",
	"do not disturb": "a little quiet, please", "you can": "you could maybe", "you should": "maybe you could",
	"please": "um… please", "if you want": "if that’s okay with you",
}, {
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
	"speech style": "how we chat", "search settings": "let’s find a setting!", "search": "let’s look!",
	"save changes": "save our changes!", "cancel": "maybe later", "done": "we did it!", "reset": "fresh start!",
	"try again": "let’s try again!", "add": "let’s add", "choose": "let’s pick", "show": "let’s see",
	"no results": "no luck yet. Let’s keep looking!", "no notifications": "all caught up! ♡",
	"do not disturb": "quiet time together", "you can": "we can", "you should": "we could", "your": "your very own",
}, {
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
	"speech style": "the voice you chose", "search settings": "find our settings", "search": "track down",
	"save changes": "save this forever", "cancel": "cancel for me", "done": "just for you", "try again": "I won’t give up",
	"reset": "reset our changes", "remove": "part with", "close": "close for now", "your name": "the name I remember",
	"no notifications": "no messages. Just us.", "do not disturb": "just the two of us", "no results": "I looked everywhere for you.",
	"your": "our", "only": "only ever", "always": "always, always", "do not forget": "promise you’ll remember",
}, {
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
	"speech style": "court etiquette", "search settings": "fetch my preferences", "search": "find me",
	"save changes": "save as ordered", "cancel": "I’ve changed my mind", "done": "that will do", "reset": "restore my defaults",
	"try again": "do it properly", "add": "bring me", "remove": "dismiss", "choose": "select for me",
	"do not disturb": "no visitors", "no notifications": "no callers today", "no results": "nothing fit for a princess",
	"your name": "how shall I address you?", "you may": "I permit you to", "please": "be a dear and",
}, {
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

const cockney = voice({
	"good morning": "mornin’", "good afternoon": "afternoon", "good evening": "evenin’",
	"your": "yer", "speech style": "patter", "search": "take a butcher’s at",
	"look": "butcher’s hook", "phone": "dog and bone", "time": "bird lime", "money": "bread and honey",
	"settings": "bits and bobs", "cancel": "leave it out", "done": "sorted", "no results": "no joy",
}, text => dropG(text).replace(/, you([.!?]*)$/, ", guv$1").replace(/\b[hH](?=[aeiou])/g, "’")
	.replace(/\b[Tt]h(?=i(?:ng|nk)|r|ou(?:sand|ght))/g, sound => sound[0] === "T" ? "F" : "f")
	.replace(/([aeiou])th(?=[aeiou])/gi, "$1v")
	.replace(/([aeiou])tt?(?=[aeiou])/gi, "$1’"), [
	[empty, "Can’t find any $1."], [confirm, "Fancy a go? Shall I $1?"],
])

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
