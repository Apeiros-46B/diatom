import QtQuick
import Quickshell
import Niri

import Style
import "./widgets"

PanelWindow {
	id: root

	required property Niri niri
	required property ShellScreen output

	screen: output

	anchors {
		right: true
		top: true
		bottom: true
	}
	implicitWidth: Style.bar.thickness
	color: Style.bg

	Column {
		anchors.bottom: parent.bottom
		spacing: Style.bar.adjacentSpacing

		Display {}
	}
}
