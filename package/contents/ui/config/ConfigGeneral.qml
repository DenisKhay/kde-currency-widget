import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.4 as Kirigami

Kirigami.FormLayout {
    id: configPage

    property alias cfg_fromCurrency: fromField.text
    property alias cfg_toCurrency: toField.text
    property alias cfg_refreshMinutes: refreshSpinBox.value
    property alias cfg_chartDays: chartDaysCombo.currentValue
    property alias cfg_bgOpacity: opacitySlider.value

    TextField {
        id: fromField
        Kirigami.FormData.label: "From currency:"
        placeholderText: "USD"
    }

    TextField {
        id: toField
        Kirigami.FormData.label: "To currency:"
        placeholderText: "RUB"
    }

    SpinBox {
        id: refreshSpinBox
        Kirigami.FormData.label: "Refresh interval (min):"
        from: 5
        to: 1440
        value: 30
    }

    ComboBox {
        id: chartDaysCombo
        Kirigami.FormData.label: "Chart period:"
        model: [
            { text: "1 Week", value: 7 },
            { text: "1 Month", value: 30 },
            { text: "3 Months", value: 90 },
            { text: "1 Year", value: 365 }
        ]
        textRole: "text"
        valueRole: "value"

        Component.onCompleted: {
            for (var i = 0; i < model.length; i++) {
                if (model[i].value === cfg_chartDays) {
                    currentIndex = i;
                    break;
                }
            }
        }
    }

    RowLayout {
        Kirigami.FormData.label: "Background opacity:"
        spacing: 8

        Slider {
            id: opacitySlider
            from: 0
            to: 100
            stepSize: 5
            value: 55
            Layout.fillWidth: true
        }

        Label {
            text: opacitySlider.value + "%"
            Layout.minimumWidth: 40
        }
    }
}
