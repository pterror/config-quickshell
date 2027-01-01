// The time zone database identifies countries. Use more specific defaults only
// where the local zone also gives a useful hint about the state or province.
const localZones = {
	"AU-ACT": ["Australia/Canberra", "Australia/ACT"],
	"AU-NSW": ["Australia/Sydney", "Australia/Broken_Hill", "Australia/Lord_Howe", "Australia/NSW", "Australia/LHI", "Australia/Yancowinna"],
	"AU-NT": ["Australia/Darwin", "Australia/North"],
	"AU-QLD": ["Australia/Brisbane", "Australia/Lindeman", "Australia/Queensland"],
	"AU-SA": ["Australia/Adelaide", "Australia/South"],
	"AU-TAS": ["Australia/Hobart", "Australia/Macquarie", "Australia/Tasmania", "Australia/Currie"],
	"AU-VIC": ["Australia/Melbourne", "Australia/Victoria"],
	"AU-WA": ["Australia/Perth", "Australia/Eucla", "Australia/West"],
	"CA-AB": ["America/Edmonton"],
	"CA-BC": ["America/Vancouver", "America/Dawson_Creek", "America/Fort_Nelson"],
	"CA-MB": ["America/Winnipeg"],
	"CA-NB": ["America/Moncton"],
	"CA-NS": ["America/Halifax", "America/Glace_Bay"],
	"CA-ON": ["America/Thunder_Bay", "America/Atikokan"],
	"CA-QC": ["America/Montreal", "America/Blanc-Sablon"],
	"CA-SK": ["America/Regina", "America/Swift_Current"],
	"GB-NIR": ["Europe/Belfast"],
	"US-AK": ["America/Anchorage", "America/Juneau", "America/Sitka", "America/Nome", "America/Adak", "America/Yakutat", "America/Metlakatla"],
	"US-HI": ["Pacific/Honolulu"],
}

export function region(locale, zone, data) {
	const territory = locale.split("_")[1]
	const local = Object.keys(localZones).find(code => localZones[code].includes(zone))
	const country = territory || data.zones[zone] || local?.split("-")[0] || ""
	return local?.startsWith(country + "-") ? local : country
}

export function choices(data) {
	return Object.keys(data.regions).map(value => ({ value, label: data.regions[value][0] }))
		.sort((a, b) => a.label.localeCompare(b.label))
}

// Greetings mark the occasion itself, even when the public holiday moves to a weekday.
export function defaults(region, data, year) {
	const [country, subdivision] = region.split("-")
	const entries = []
	function add(date, message) {
		entries.push({ date, message })
	}

	add("01-01", "Happy New Year!")
	add("02-14", "Happy Valentine's Day!")
	add("10-31", "Happy Halloween!")
	add("12-25", "Merry Christmas!")

	if (["AU", "NZ", "GB", "CA"].includes(country)) {
		add({ easterOffset: -2 }, "Good Friday")
		if (region !== "GB-SCT") add({ easterOffset: 1 }, "Happy Easter Monday!")
		add("12-26", "Happy Boxing Day!")
	}
	if (["AU", "NZ", "GB", "CA", "US"].includes(country))
		add({ easterOffset: 0 }, "Happy Easter!")
	if (country === "AU" || country === "NZ")
		add("04-25", "Anzac Day · Lest we forget.")

	if (country === "AU") {
		add("01-26", "Happy Australia Day!")
		if (["ACT", "NSW", "NT", "QLD", "SA", "TAS", "VIC", "WA"].includes(subdivision)) australianHolidays(subdivision, add)
	} else if (country === "NZ") {
		add("02-06", "Happy Waitangi Day!")
		add({ month: 6, week: 1 }, "King's Birthday")
		add({ month: 10, week: 4 }, "Happy Labour Day!")
	} else if (country === "GB") {
		add({ month: 5, week: 1 }, "Happy May Day!")
		add({ month: 5, week: -1 }, "Happy spring bank holiday!")
		if (subdivision) {
			add({ month: 8, week: subdivision === "SCT" ? 1 : -1 }, "Happy summer bank holiday!")
			if (subdivision === "SCT") add("11-30", "Happy St Andrew's Day!")
			if (subdivision === "NIR") {
				add("03-17", "Happy St Patrick's Day!")
				add("07-12", "Battle of the Boyne")
			}
			if (subdivision === "WLS") add("03-01", "Happy St David's Day!")
			if (subdivision === "ENG") add("04-23", "Happy St George's Day!")
		}
	} else if (country === "US") {
		if (subdivision === "HI") add("06-11", "Happy King Kamehameha Day!")
		if (subdivision === "AK") add("10-18", "Happy Alaska Day!")
		if (subdivision === "TX") add("03-02", "Happy Texas Independence Day!")
		if (subdivision === "ME" || subdivision === "MA") add({ month: 4, week: 3 }, "Happy Patriots’ Day!")

		add({ month: 1, week: 3 }, "Martin Luther King Jr. Day")
		add({ month: 5, week: -1 }, "Memorial Day")
		add("06-19", "Happy Juneteenth!")
		add("07-04", "Happy Independence Day!")
		add({ month: 9, week: 1 }, "Happy Labor Day!")
		add("11-11", "Veterans Day")
		add({ month: 11, week: 4, weekday: 4 }, "Happy Thanksgiving!")
	} else if (country === "CA") {
		const february = { month: 2, week: 3 }
		if (["AB", "BC", "NB", "ON", "SK"].includes(subdivision)) add(february, "Happy Family Day!")
		if (subdivision === "MB") add(february, "Happy Louis Riel Day!")
		if (subdivision === "NS") add(february, "Happy Heritage Day!")
		if (subdivision === "BC") add({ month: 8, week: 1 }, "Happy British Columbia Day!")
		if (subdivision === "QC") add("06-24", "Bonne fête nationale du Québec !")
		add("07-01", "Happy Canada Day!")
		add({ month: 9, week: 1 }, "Happy Labour Day!")
		add({ month: 10, week: 2 }, "Happy Thanksgiving!")
		add("11-11", "Remembrance Day")
	}
	// Prefer the greeter's own wording and recurring rules on dates it already covers.
	// Keep distinct occasions from the regional calendar that share a day.
	const covered = new Set(entries.map(entry => dateFor(entry.date, year)))
	const calendar = data.regions[region] ?? data.regions[country]
	for (const index of calendar?.[1] ?? []) {
		const [name, date] = data.events[index]
		const day = dateFor(date, year)
		if (!day || covered.has(day) || covered.has(day.slice(-5))) continue
		// The snapshot still uses WA's previous dates for these holidays.
		if (region === "AU-WA" && ["Labor Day", "Labour Day", "King's Birthday", "Western Australia Day"].includes(name)) continue
		add(date, name)
	}
	return entries.sort((a, b) => dateFor(a.date, year).slice(-5).localeCompare(dateFor(b.date, year).slice(-5)))
}

// State-wide rules. Show days and events announced each year can be added as single dates.
function australianHolidays(state, add) {
	if (state === "NT") {
		add({ month: 5, week: 1 }, "Happy May Day!")
		add({ month: 8, week: 1 }, "Happy Picnic Day!")
	} else if (state === "TAS") {
		add({ month: 3, week: 2 }, "Happy Eight Hours Day!")
	} else {
		const labourDay = {
			ACT: { month: 10, week: 1 }, NSW: { month: 10, week: 1 }, SA: { month: 10, week: 1 },
			QLD: { month: 5, week: 1 }, VIC: { month: 3, week: 2 }, WA: { wa: "labour" },
		}
		add(labourDay[state], "Happy Labour Day!")
	}

	const birthday = state === "QLD" ? { month: 10, week: 1 }
		: state === "WA" ? { wa: "birthday" } : { month: 6, week: 2 }
	add(birthday, "King's Birthday")

	if (state === "ACT") {
		add({ month: 3, week: 2 }, "Happy Canberra Day!")
		add({ month: 5, from: 27 }, "Reconciliation Day")
	}
	if (state === "SA") add({ month: 3, week: 2 }, "Adelaide Cup Day")
	if (state === "VIC") add({ month: 11, week: 1, weekday: 2 }, "Melbourne Cup Day")
	if (state === "WA") {
		add({ wa: "state" }, "Happy Western Australia Day!")
		// Proclaimed dates, not a fixed annual rule.
		add("2028-09-25", "Happy Show Day!")
		add("2029-09-24", "Happy Show Day!")
	}
}

// WA changes the dates of these three holidays in 2028. Labour Day moves another week in state election years.
function westernAustralia(holiday, year) {
	if (holiday === "birthday") return year < 2028 ? { month: 9, week: -1 } : { month: 6, week: 2 }
	if (holiday === "state") return year < 2028 ? { month: 6, week: 1 } : { month: 11, week: 2 }
	if (year < 2028) return { month: 3, week: 1 }
	return { month: 3, week: year % 4 === 1 ? 3 : 2 }
}

// Gregorian Easter according to the Meeus/Jones/Butcher algorithm.
function easterSunday(year) {
	const cycle = year % 19
	const century = Math.floor(year / 100)
	const correction = Math.floor((century - Math.floor((century + 8) / 25) + 1) / 3)
	const moon = (19 * cycle + century - Math.floor(century / 4) - correction + 15) % 30
	const remainder = year % 100
	const sunday = (32 + 2 * (century % 4) + 2 * Math.floor(remainder / 4) - moon - remainder % 4) % 7
	const adjustment = Math.floor((cycle + 11 * moon + 22 * sunday) / 451)
	return new Date(year, 2, 22 + moon + sunday - 7 * adjustment)
}

export function dateFor(date, year) {
	if (typeof date === "string") return date
	if (!date || typeof date !== "object") return ""

	if (date.years) return date.years[year] ?? ""
	if (date.wa) date = westernAustralia(date.wa, year)
	let day
	if (Number.isInteger(date.easterOffset)) {
		day = easterSunday(year)
		day.setDate(day.getDate() + date.easterOffset)
	} else {
		// Week 1 starts at the first matching weekday, -1 is the last. Default to Monday.
		const weekday = date.weekday ?? 1
		if (date.week === -1) {
			day = new Date(year, date.month, 0)
			day.setDate(day.getDate() - (day.getDay() - weekday + 7) % 7)
		} else {
			day = new Date(year, date.month - 1, date.from ?? 1)
			day.setDate(day.getDate() + (weekday - day.getDay() + 7) % 7 + 7 * ((date.week ?? 1) - 1))
		}
	}
	return Qt.formatDate(day, "MM-dd")
}
