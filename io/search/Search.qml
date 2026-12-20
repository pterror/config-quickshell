import QtQuick
import qs

QtObject {
  readonly property var settings: Config.launcher
  readonly property var providers: SearchProviders.providers.filter(provider => provider.enabled)

  property FileSearchProvider files: FileSearchProvider {
    folder: settings.fileFolder
    depth: settings.fileDepth
    showHidden: settings.fileShowHidden
  }
  property CurrencySearch currency: CurrencySearch {}
  property WeatherSearch weather: WeatherSearch { defaultCity: settings.defaultCity }
  property StockSearch stocks: StockSearch { apiKey: settings.stockApiKey.trim() }

  // Basic relevance score for a result's title against the query: an exact prefix
  // match outranks a substring match, an earlier substring position outranks a later
  // one, and among equally-positioned matches a shorter title outranks a longer one.
  // Results whose title doesn't contain the query at all (e.g. matched via a
  // provider's own subtitle/genericName check) still get ranked, just below title
  // matches.
  function relevanceScore(item: var, query: string): real {
    const title = String(item.title ?? "");
    const lowerTitle = title.toLowerCase();
    const lowerQuery = query.toLowerCase();
    const index = lowerTitle.indexOf(lowerQuery);
    if (index === 0) return 20000 - title.length;
    if (index > 0) return 10000 - index * 10 - title.length;
    return -title.length;
  }

  function scopedProviders(query: string): list<var> {
    const [prefix, term] = query.trim().toLowerCase().split(/\s+/, 2);
    return providers.filter(provider => provider.browsePrefixes.includes(prefix)
      || (term && provider.queryPrefixes.includes(prefix)));
  }

  function search(query: string): list<var> {
    query = query.trim();
    if (query.length === 0) {
      const results = [];
      for (const provider of providers) {
        if (provider.showOnEmpty) results.push(...provider.search(""));
      }
      return results.sort((a, b) => a.title.localeCompare(b.title));
    }

    const scoped = scopedProviders(query);
    if (scoped.length > 0) {
      const phrase = query.replace(/^\S+\s*/, "");
      const matches = [];
      for (const provider of scoped) matches.push(...provider.search(phrase));
      if (matches.length > 0) {
        const prefix = phrase.toLowerCase();
        matches.sort((a, b) => Number(b.title.toLowerCase().startsWith(prefix))
          - Number(a.title.toLowerCase().startsWith(prefix)) || a.title.localeCompare(b.title));
        if (!phrase) return matches;
        const actions = matches.filter(result => result.keepOpen);
        return matches.filter(result => !result.keepOpen).slice(0, 50).concat(actions);
      }
      const source = scoped[0].scopeLabel || scoped[0].settingsLabel;
      if (scoped.some(provider => provider.pending)) return [{ title: qsTr("Loading results…"), source }];
      if (scoped.every(provider => provider.failed)) return [{ title: qsTr("Search unavailable"), source }];
      return [];
    }

    for (const provider of providers) {
      if (!provider.exclusive || provider.scopedOnly) continue;
      const matches = provider.search(query);
      if (matches.length > 0) return matches;
    }

    const stock = settings.stockLinks ? LinkSearchProvider.stock(query) : null;
    if (stock) return [stock];

    const results = [];
    const domain = settings.domainLinks ? LinkSearchProvider.domain(query) : null;
    if (domain) results.push(domain);
    for (const provider of providers) {
      if (!provider.exclusive && !provider.scopedOnly) results.push(...provider.search(query));
    }
    if (settings.files && files.query.trim() === query) {
      for (const file of files.results) {
        if (file.execute || results.length === 0) results.push(file);
      }
    }
    results.sort((a, b) => relevanceScore(b, query) - relevanceScore(a, query));
    if (settings.domainLinks && settings.domainSuggestions) {
      for (const suggestion of LinkSearchProvider.domainSuggestions(query)) results.push(suggestion);
    }
    return results;
  }
}
