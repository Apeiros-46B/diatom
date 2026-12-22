import QtQuick

import Models
import Style
import Widgets

Column {
	width: Style.bar.thickness
	spacing: Style.bar.innerSpacing

	Slider {
		width: parent.width
		height: Style.brightness.halfHeight
		visible: Brightness.available
		vertical: true
		value: Brightness.value
		fillColor: Style.brightness.fillBrightness
		trackColor: Style.brightness.track
		onMoved: value => Brightness.setValue(value)
	}

	Slider {
		id: warmthSlider

		width: parent.width
		height: Style.brightness.halfHeight
		visible: ColorTemperature.available
		vertical: true
		value: ColorTemperature.targetValue
		fillColor: Qt.tint(
			Style.brightness.fillTemperatureNeutral,
			Qt.alpha(Style.brightness.fillTemperature, warmthSlider.value)
		)
		trackColor: Style.brightness.track
		onMoved: value => ColorTemperature.setValue(value)
	}
}
