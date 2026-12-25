import QtQuick
import Quickshell
import Quickshell.Io
import qs

Scope {
	id: root
	property int count: 32
	property int noiseReduction: 60
	property string channels: "mono" // or stereo
	property string monoOption: "average" // or left or right
	property var config: ({
		general: { bars: count },
		smoothing: { noise_reduction: noiseReduction },
		output: {
			method: "raw",
			// Process output is decoded as UTF-8, which corrupts binary values above 127.
			data_format: "ascii",
			ascii_max_range: 1000,
			channels: channels,
			mono_option: monoOption,
		}
	})
	property list<real> values: Array(count).fill(0.0) // 0 <= value <= 1

	onConfigChanged: {
		process.running = false
		process.running = true
	}

	Process {
		id: process
		stdinEnabled: true
		command: ["cava", "-p", "/dev/stdin"]
		onExited: {
			stdinEnabled = true
			values = Array(count).fill(0)
			restartTimer.start()
		}
		onStarted: {
			const iniParts = []
			for (const k in config) {
				if (typeof config[k] !== "object") {
					write(k + "=" + config[k] + "\n")
					continue
				}
				write("[" + k + "]\n")
				const obj = config[k]
				for (const k2 in obj) {
					write(k2 + "=" + obj[k2] + "\n")
				}
			}
			stdinEnabled = false
		}
		stdout: SplitParser {
			onRead: data => {
				// Every bar ends in ";", so a whole frame splits into bars + 1 parts.
				const parts = data.split(";")
				if (parts.length !== config.general.bars + 1) return
				parts.pop()
				values = parts.map(part => part / config.output.ascii_max_range)
			}
		}
	}

	// cava exits when PipeWire goes away.
	Timer {
		id: restartTimer
		interval: 1000
		onTriggered: process.running = true
	}
}
