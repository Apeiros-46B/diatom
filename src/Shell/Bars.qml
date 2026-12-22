pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Niri

Scope {
	id: bars

	required property Niri niri

	Variants {
		model: Quickshell.screens

		Scope {
			id: root
			property ShellScreen modelData

			LeftBar {
				niri: bars.niri
				output: root.modelData
			}
			RightBar {
				niri: bars.niri
				output: root.modelData
			}
			TopBar {
				niri: bars.niri
				output: root.modelData
			}
		}
	}
}
