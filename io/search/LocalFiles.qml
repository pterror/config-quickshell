import QtQuick
import Qt.labs.folderlistmodel
import Quickshell.Io

QtObject {
	id: root

	property Component directoryModel: Component {
		FolderListModel {
			showDotAndDotDot: false
			sortField: FolderListModel.Unsorted
		}
	}

	property Component fileReader: Component {
		FileView {
			signal finished(string content)
			printErrors: false
			onLoaded: finished(text())
			onLoadFailed: finished("")
		}
	}

	function path(path: string, base: string): string {
		const parts = (path.startsWith("/") ? path : base + "/" + path).split("/")
		const result = []
		for (const part of parts) {
			if (part === "..") result.pop()
			else if (part && part !== ".") result.push(part)
		}
		return "/" + result.join("/")
	}

	function url(path: string): string {
		return "file://" + path.split("/").map(encodeURIComponent).join("/")
	}

	function list(folder: string, limit = 40000, fileNames = [], hidden = false): var {
		return new Promise(resolve => {
			const directory = path(folder, "/")
			const prefix = directory === "/" ? directory : directory + "/"
			const model = directoryModel.createObject(root, {
				folder: url(directory),
				nameFilters: fileNames,
				showDirs: fileNames.length === 0,
				showHidden: hidden,
			})
			function finish() {
				if (model.status !== FolderListModel.Ready) return
				const entries = []
				for (let i = 0; i < Math.min(model.count, limit); ++i) {
					const filename = model.get(i, "fileName")
					const itemPath = model.get(i, "filePath")
					// Qt can fall back to another directory when the requested one is absent.
					if (itemPath !== prefix + filename) continue
					entries.push({ name: filename, path: itemPath, directory: model.get(i, "fileIsDir") })
				}
				model.statusChanged.disconnect(finish)
				model.destroy()
				resolve(entries)
			}
			model.statusChanged.connect(finish)
			finish()
		})
	}

	function inBatches(items: var, action: var): var {
		const batches = []
		for (let offset = 0; offset < items.length; offset += 16)
			batches.push(items.slice(offset, offset + 16))
		return batches.reduce((work, batch) => work.then(results =>
			Promise.all(batch.map(action)).then(next => results.concat(next))), Promise.resolve([]))
	}

	function read(file: string): var {
		return new Promise(resolve => {
			const reader = fileReader.createObject(root, { path: file })
			function finish(text) {
				reader.destroy()
				resolve(text)
			}
			reader.finished.connect(finish)
		})
	}
}
