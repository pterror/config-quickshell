export function read(storage, name, path, statement) {
	const database = storage.openDatabaseSync(name, "1", "Connection for reading installed games", 1024);
	database.transaction(tx => {
		tx.executeSql("PRAGMA busy_timeout = 100");
		tx.executeSql("PRAGMA query_only = ON");
		tx.executeSql("PRAGMA trusted_schema = OFF");
		tx.executeSql("ATTACH DATABASE ? AS library", [path]);
	});
	try {
		const results = [];
		database.readTransaction(tx => {
			const rows = tx.executeSql(statement.trim()).rows;
			for (let i = 0; i < rows.length; ++i) results.push(rows.item(i));
		});
		return results;
	} finally {
		database.transaction(tx => tx.executeSql("DETACH DATABASE library"));
	}
}
