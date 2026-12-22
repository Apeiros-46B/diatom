// TODO: review
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
	id: root

	readonly property int neutralTemperature: 6500
	readonly property int warmestTemperature: 3000
	readonly property int temperature: state.temperature
	readonly property bool available: temperature > 0
	readonly property real value: available ? state.warmth(temperature) : 0
	readonly property real targetValue: state.target > 0 ? state.warmth(state.target) : value

	function setValue(value: real): void {
		if (!available || !Number.isFinite(value)) return;

		const warmth = Math.max(0, Math.min(1, value));
		state.target = Math.round(neutralTemperature - warmth * (neutralTemperature - warmestTemperature));
		fade.stop();
		settle.restart();
	}

	QtObject {
		id: state

		readonly property string service: "rs.wl-gammarelay"
		readonly property var propertyAddress: [service, "/", "rs.wl.gammarelay", "Temperature"]
		readonly property int fadeDuration: 360
		property int temperature: 0
		property int target: 0
		property int fadeFrom: 0
		property double fadeStarted: 0
		property int lastSent: 0

		function warmth(kelvin: int): real {
			return Math.max(0, Math.min(1, (root.neutralTemperature - kelvin)
				/ (root.neutralTemperature - root.warmestTemperature)));
		}

		function cancelFade(): void {
			settle.stop();
			fade.stop();
			target = 0;
		}
	}

	Timer {
		id: settle
		interval: 120
		onTriggered: {
			state.fadeFrom = root.temperature;
			state.fadeStarted = Date.now();
			state.lastSent = 0;
			fade.start();
		}
	}

	Timer {
		id: fade
		interval: 40
		repeat: true
		onTriggered: {
			if (writer.running) return;

			const progress = Math.min(1, (Date.now() - state.fadeStarted) / state.fadeDuration);
			const kelvin = Math.round(state.fadeFrom + (state.target - state.fadeFrom) * progress);
			if (progress >= 1) stop();
			if (kelvin !== state.lastSent) {
				state.lastSent = kelvin;
				writer.exec(["busctl", "--user", "--timeout=2s", "set-property", ...state.propertyAddress, "q", String(kelvin)]);
			} else if (!running) {
				readback.start();
			}
		}
	}

	Process {
		id: writer
		stderr: StdioCollector { id: writeError }
		onExited: (code, status) => {
			if (code !== 0 || status !== 0) {
				console.warn(writeError.text.trim() || "Could not set display color temperature");
				state.cancelFade();
			}
			if (!fade.running && !settle.running) readback.start();
		}
	}

	Timer {
		id: readback
		interval: 40
		onTriggered: {
			if (reader.running) start();
			else reader.running = true;
		}
	}

	Process {
		id: reader
		command: ["busctl", "--user", "--timeout=2s", "get-property", ...state.propertyAddress]
		stdout: StdioCollector { id: readOutput }
		onExited: (code, status) => {
			const match = /^q (\d+)$/.exec(readOutput.text.trim());
			state.temperature = code === 0 && status === 0 && match ? Number(match[1]) : 0;
			if (!root.available || (!fade.running && !settle.running && !writer.running))
				state.cancelFade();
		}
	}

	Process {
		id: monitor
		command: [
			"busctl", "--user", "--json=short",
			"--match=type='signal',sender='" + state.service + "',path='/',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'",
			"--match=type='signal',sender='org.freedesktop.DBus',member='NameOwnerChanged',arg0='" + state.service + "'",
			"monitor"
		]
		running: true
		onStarted: readback.start()
		stdout: SplitParser {
			onRead: line => {
				const message = JSON.parse(line);
				if (message.member === "NameOwnerChanged") {
					state.cancelFade();
					state.temperature = 0;
					readback.start();
					return;
				}

				const kelvin = message.payload?.data?.[1]?.Temperature?.data;
				if (Number.isInteger(kelvin) && kelvin > 0) state.temperature = kelvin;
			}
		}
		onExited: {
			state.temperature = 0;
			state.cancelFade();
			monitorRetry.start();
		}
	}

	Timer {
		id: monitorRetry
		interval: 2000
		onTriggered: monitor.running = true
	}
}
