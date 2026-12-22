pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
	id: root

	readonly property real value: state.level
	readonly property bool available: state.device !== ""
	signal writeFailed(string message)

	function setValue(value: real): void {
		if (!root.available || !Number.isFinite(value)) return;

		state.pendingValue = Math.max(0, Math.min(1, value));
		state.writePendingValue();
	}

	QtObject {
		id: state

		property string device: ""
		property int maximum: 0
		property real level: 0
		property real pendingValue: -1

		function writePendingValue(): void {
			if (writer.running || pendingValue < 0 || !root.available) return;

			const rawValue = Math.round(pendingValue * maximum);
			pendingValue = -1;
			writer.exec(["brightnessctl", "-q", "-c", "backlight", "-d", device, "set", String(rawValue)]);
		}
	}

	Component.onCompleted: readDelay.start()

	Timer {
		id: readDelay
		interval: 40
		onTriggered: {
			if (reader.running) start();
			else reader.running = true;
		}
	}

	Process {
		id: reader
		command: ["brightnessctl", "-m", "-c", "backlight", "info"]
		stdout: StdioCollector { id: readOutput }

		onExited: (exitCode, exitStatus) => {
			const fields = readOutput.text.trim().split(",");
			const current = Number(fields[2]);
			const maximum = Number(fields[4]);
			if (exitCode !== 0 || exitStatus !== 0 || fields.length !== 5
			    || !fields[0] || fields[1] !== "backlight"
			    || !Number.isInteger(current) || !Number.isInteger(maximum)
			    || current < 0 || current > maximum || maximum <= 0) {
				state.device = "";
				state.maximum = 0;
				state.level = 0;
				state.pendingValue = -1;
				return;
			}

			if (state.device !== fields[0]) state.pendingValue = -1;
			state.maximum = maximum;
			state.level = current / maximum;
			state.device = fields[0];
		}
	}

	Process {
		id: writer
		stderr: StdioCollector { id: writeError }

		onExited: (exitCode, exitStatus) => {
			if (exitCode !== 0 || exitStatus !== 0) {
				const message = writeError.text.trim() || "brightnessctl could not set the backlight";
				console.warn(message);
				root.writeFailed(message);
			}
			readDelay.start();
			Qt.callLater(state.writePendingValue);
		}
	}

	Process {
		id: monitor
		command: ["udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
		running: true
		onStarted: readDelay.start()
		onExited: monitorRetry.start()

		stdout: SplitParser {
			onRead: line => {
				if (/^UDEV\s+\[[^\]]+\]\s+(add|change|remove)\s+.+\(backlight\)\s*$/.test(line))
					readDelay.start();
			}
		}
	}

	Timer {
		id: monitorRetry
		interval: 2000
		onTriggered: monitor.running = true
	}
}
