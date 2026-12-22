pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Niri

import Shell

ShellRoot {
	Niri {
		id: niriInstance
		Component.onCompleted: {
			connect()
			niriInstance.workspaces.maxCount = 10
		}

		onConnected: console.log("Connected to niri")
		onErrorOccurred: function(err) {
			console.error("Niri error:", err);
		}
	}

	Bars {
		niri: niriInstance
	}
}
