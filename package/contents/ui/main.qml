import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents

Item {
    id: root

    // ── Config ──
    readonly property string fromCurrency: plasmoid.configuration.fromCurrency || "USD"
    readonly property string toCurrency: plasmoid.configuration.toCurrency || "RUB"
    readonly property int refreshMinutes: plasmoid.configuration.refreshMinutes || 30
    readonly property int chartDays: plasmoid.configuration.chartDays || 30
    property int bgOpacity: plasmoid.configuration.bgOpacity

    // ── CBR currency code mapping (for XML_dynamic.asp) ──
    readonly property var cbrCodes: ({
        "AUD": "R01010", "GBP": "R01035", "HUF": "R01135", "DKK": "R01215",
        "USD": "R01235", "EUR": "R01239", "INR": "R01270", "KZT": "R01335",
        "CAD": "R01350", "KGS": "R01370", "CNY": "R01375", "MDL": "R01500",
        "NOK": "R01535", "PLN": "R01565", "RON": "R01585F", "SGD": "R01625",
        "TJS": "R01670", "TRY": "R01700J", "TMT": "R01710A", "UZS": "R01717",
        "UAH": "R01720", "CZK": "R01760", "SEK": "R01770", "CHF": "R01775",
        "ZAR": "R01810", "KRW": "R01815", "JPY": "R01820", "BYN": "R01090B",
        "BGN": "R01100", "BRL": "R01115"
    })

    // Whether one of the currencies is RUB — determines API choice
    readonly property bool useCbr: fromCurrency === "RUB" || toCurrency === "RUB"
    // The non-RUB currency when using CBR
    readonly property string cbrForeignCurrency: fromCurrency === "RUB" ? toCurrency : fromCurrency

    // ── State ──
    property real currentRate: 0
    property string rateDate: ""
    property var chartData: []       // [{date, rate}]
    property real chartMin: 0
    property real chartMax: 0
    property bool loading: true
    property bool hasError: false
    property string errorMsg: ""

    // ── Hover state ──
    property int hoveredIndex: -1

    // ── Layout ──
    Layout.minimumWidth: 220
    Layout.minimumHeight: 120
    Layout.preferredWidth: 360
    Layout.preferredHeight: 200

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // ── Custom translucent background ──
    Rectangle {
        anchors.fill: parent
        radius: 8
        color: PlasmaCore.Theme.backgroundColor
        opacity: plasmoid.configuration.bgOpacity / 100
    }

    // ── Period tabs ──
    readonly property var periods: [
        { label: "1W", days: 7 },
        { label: "1M", days: 30 },
        { label: "3M", days: 90 },
        { label: "1Y", days: 365 }
    ]
    property int selectedPeriodIndex: 1  // default 1M

    // ── Main layout ──
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 4

        // Top row: rate info + period tabs
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Left: rate display
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 1
                PlasmaComponents.Label {
                    text: root.loading ? "..." : (root.hasError ? "Error" : "1" + root.fromCurrency + " = " + root.currentRate.toFixed(2) + " " + root.toCurrency)
                    font.pixelSize: Math.max(14, root.height * 0.1)
                    font.bold: true
                }
                PlasmaComponents.Label {
                    text: root.rateDate
                    opacity: 0.4
                    font.pixelSize: Math.max(9, root.height * 0.055)
                }
            }

            Item { Layout.fillWidth: true }

            // Right: period selector tabs
            Row {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 7
                spacing: 2
                Repeater {
                    model: root.periods
                    delegate: Rectangle {
                        width: Math.max(28, root.width * 0.07)
                        height: Math.max(20, root.height * 0.1)
                        radius: height / 2
                        color: index === root.selectedPeriodIndex
                            ? PlasmaCore.Theme.highlightColor
                            : "transparent"
                        border.color: index === root.selectedPeriodIndex
                            ? "transparent"
                            : PlasmaCore.Theme.textColor
                        border.width: index === root.selectedPeriodIndex ? 0 : 1
                        opacity: index === root.selectedPeriodIndex ? 1.0 : 0.3

                        PlasmaComponents.Label {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.pixelSize: Math.max(9, root.height * 0.05)
                            font.bold: index === root.selectedPeriodIndex
                            color: index === root.selectedPeriodIndex
                                ? PlasmaCore.Theme.highlightedTextColor
                                : PlasmaCore.Theme.textColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedPeriodIndex = index;
                                plasmoid.configuration.chartDays = modelData.days;
                                root.fetchData();
                            }
                        }
                    }
                }
            }
        }

        // ── Chart area ──
        Item {
            id: chartArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 60

            Canvas {
                id: chartCanvas
                anchors.fill: parent

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    if (root.chartData.length < 2) return;

                    var padding = { top: 20, bottom: 18, left: 10, right: 10 };
                    var w = width - padding.left - padding.right;
                    var h = height - padding.top - padding.bottom;
                    var range = root.chartMax - root.chartMin;
                    if (range === 0) range = 1;

                    var n = root.chartData.length;

                    function xFor(i) { return padding.left + (i / (n - 1)) * w; }
                    function yFor(rate) { return padding.top + h - ((rate - root.chartMin) / range) * h; }

                    // Weekend vertical lines (only for 1W and 1M)
                    if (root.chartDays <= 30) {
                        ctx.strokeStyle = "#e91e78";
                        ctx.globalAlpha = 0.25;
                        ctx.lineWidth = 2;
                        for (var wi = 0; wi < n; wi++) {
                            var dp = root.chartData[wi].date.split("-");
                            var dayOfWeek = new Date(parseInt(dp[0]), parseInt(dp[1]) - 1, parseInt(dp[2])).getDay();
                            if (dayOfWeek === 0 || dayOfWeek === 6) {
                                var wx = xFor(wi);
                                ctx.beginPath();
                                ctx.moveTo(wx, padding.top);
                                ctx.lineTo(wx, height - padding.bottom);
                                ctx.stroke();
                            }
                        }
                        ctx.globalAlpha = 1.0;
                    }

                    // Gradient fill under line
                    var gradient = ctx.createLinearGradient(0, padding.top, 0, height - padding.bottom);
                    var lineColor = root.chartData[n-1].rate >= root.chartData[0].rate
                        ? "#4ade80" : "#f87171";
                    gradient.addColorStop(0, Qt.rgba(
                        lineColor === "#4ade80" ? 0.29 : 0.97,
                        lineColor === "#4ade80" ? 0.87 : 0.44,
                        lineColor === "#4ade80" ? 0.50 : 0.44,
                        0.25));
                    gradient.addColorStop(1, Qt.rgba(0, 0, 0, 0));

                    // Fill area
                    ctx.beginPath();
                    ctx.moveTo(xFor(0), yFor(root.chartData[0].rate));
                    for (var i = 1; i < n; i++) {
                        ctx.lineTo(xFor(i), yFor(root.chartData[i].rate));
                    }
                    ctx.lineTo(xFor(n-1), height - padding.bottom);
                    ctx.lineTo(xFor(0), height - padding.bottom);
                    ctx.closePath();
                    ctx.fillStyle = gradient;
                    ctx.fill();

                    // Line
                    ctx.beginPath();
                    ctx.moveTo(xFor(0), yFor(root.chartData[0].rate));
                    for (var j = 1; j < n; j++) {
                        ctx.lineTo(xFor(j), yFor(root.chartData[j].rate));
                    }
                    ctx.strokeStyle = lineColor;
                    ctx.lineWidth = 2;
                    ctx.lineJoin = "round";
                    ctx.stroke();

                    // Current value dot (last point)
                    ctx.beginPath();
                    ctx.arc(xFor(n-1), yFor(root.chartData[n-1].rate), 4, 0, Math.PI * 2);
                    ctx.fillStyle = lineColor;
                    ctx.fill();

                    // Y-axis labels (min/max)
                    ctx.font = Math.max(9, root.height * 0.045) + "px sans-serif";
                    ctx.fillStyle = PlasmaCore.Theme.textColor;
                    ctx.globalAlpha = 0.5;
                    ctx.textAlign = "right";
                    ctx.fillText(root.chartMax.toFixed(1), width - 2, padding.top - 5);
                    ctx.fillText(root.chartMin.toFixed(1), width - 2, height - padding.bottom - 5);
                    ctx.globalAlpha = 1.0;

                    // X-axis date labels
                    var labelCount = Math.max(2, Math.min(5, Math.floor(w / 70)));
                    ctx.font = Math.max(8, root.height * 0.04) + "px sans-serif";
                    ctx.fillStyle = PlasmaCore.Theme.textColor;
                    ctx.globalAlpha = 0.4;
                    ctx.textAlign = "center";
                    for (var li = 0; li < labelCount; li++) {
                        var idx = Math.round(li * (n - 1) / (labelCount - 1));
                        var dateStr = root.chartData[idx].date;
                        var parts = dateStr.split("-");
                        var months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"];
                        var label = months[parseInt(parts[1]) - 1] + " " + parseInt(parts[2]);
                        ctx.fillText(label, xFor(idx), height - padding.bottom + 14);
                    }
                    ctx.globalAlpha = 1.0;

                    // ── Hover crosshair ──
                    if (root.hoveredIndex >= 0 && root.hoveredIndex < n) {
                        var hx = xFor(root.hoveredIndex);
                        var hy = yFor(root.chartData[root.hoveredIndex].rate);

                        // Vertical dashed line
                        ctx.beginPath();
                        ctx.setLineDash([3, 3]);
                        ctx.moveTo(hx, padding.top);
                        ctx.lineTo(hx, height - padding.bottom);
                        ctx.strokeStyle = PlasmaCore.Theme.textColor;
                        ctx.globalAlpha = 0.3;
                        ctx.lineWidth = 1;
                        ctx.stroke();
                        ctx.setLineDash([]);
                        ctx.globalAlpha = 1.0;

                        // Dot on the line
                        ctx.beginPath();
                        ctx.arc(hx, hy, 5, 0, Math.PI * 2);
                        ctx.fillStyle = lineColor;
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(hx, hy, 3, 0, Math.PI * 2);
                        ctx.fillStyle = PlasmaCore.Theme.backgroundColor;
                        ctx.fill();
                    }
                }
            }

            // Hover tooltip label
            Rectangle {
                id: hoverTooltip
                visible: root.hoveredIndex >= 0 && root.chartData.length > 0
                color: PlasmaCore.Theme.backgroundColor
                border.color: PlasmaCore.Theme.textColor
                border.width: 1
                opacity: 0.9
                radius: 4
                width: tooltipText.width + 12
                height: tooltipText.height + 6

                property real targetX: {
                    if (root.hoveredIndex < 0 || root.chartData.length < 2) return 0;
                    var padding = 10;
                    var w = chartArea.width - padding * 2;
                    var n = root.chartData.length;
                    return padding + (root.hoveredIndex / (n - 1)) * w;
                }

                x: Math.max(0, Math.min(targetX - width / 2, chartArea.width - width))
                y: 2

                PlasmaComponents.Label {
                    id: tooltipText
                    anchors.centerIn: parent
                    font.pixelSize: Math.max(10, root.height * 0.055)
                    font.bold: true
                    text: {
                        if (root.hoveredIndex < 0 || root.hoveredIndex >= root.chartData.length) return "";
                        var d = root.chartData[root.hoveredIndex];
                        var parts = d.date.split("-");
                        var months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"];
                        var days = ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"];
                        var dow = new Date(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2])).getDay();
                        return d.rate.toFixed(2) + "  " + days[dow] + ", " + months[parseInt(parts[1]) - 1] + " " + parseInt(parts[2]);
                    }
                }
            }

            // Mouse area for hover interaction
            MouseArea {
                id: chartMouse
                anchors.fill: parent
                hoverEnabled: true
                z: 100

                onMouseXChanged: {
                    if (!containsMouse) return;
                    if (root.chartData.length < 2) return;
                    var padding = 10;
                    var w = chartArea.width - padding * 2;
                    var n = root.chartData.length;
                    var relX = mouseX - padding;
                    var idx = Math.round((relX / w) * (n - 1));
                    root.hoveredIndex = Math.max(0, Math.min(n - 1, idx));
                    chartCanvas.requestPaint();
                }

                onContainsMouseChanged: {
                    if (!containsMouse) {
                        root.hoveredIndex = -1;
                        chartCanvas.requestPaint();
                    }
                }
            }
        }
    }

    // ── Data fetching ──
    function fetchData() {
        root.loading = true;
        root.hasError = false;
        if (useCbr) {
            fetchCbrRate();
            fetchCbrTimeseries();
        } else {
            fetchFrankfurterRate();
            fetchFrankfurterTimeseries();
        }
    }

    // ── CBR API (for RUB pairs) ──
    function fetchCbrRate() {
        var xhr = new XMLHttpRequest();
        xhr.open("GET", "https://www.cbr-xml-daily.ru/daily_json.js");
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status === 200) {
                try {
                    var data = JSON.parse(xhr.responseText);
                    var cur = data.Valute[cbrForeignCurrency];
                    if (!cur) {
                        root.hasError = true;
                        root.errorMsg = cbrForeignCurrency + " not found";
                        root.loading = false;
                        return;
                    }
                    // CBR gives rate per Nominal units (e.g. 100 JPY = X RUB)
                    var ratePerUnit = cur.Value / cur.Nominal;

                    if (toCurrency === "RUB") {
                        root.currentRate = ratePerUnit;
                    } else {
                        root.currentRate = 1.0 / ratePerUnit;
                    }

                    var dateStr = data.Date.substring(0, 10);
                    root.rateDate = formatDate(dateStr);
                    root.loading = false;
                } catch(e) {
                    root.hasError = true;
                    root.errorMsg = "Parse error";
                    root.loading = false;
                }
            } else {
                root.hasError = true;
                root.errorMsg = "HTTP " + xhr.status;
                root.loading = false;
            }
        };
        xhr.send();
    }

    function fetchCbrTimeseries() {
        var cbrCode = cbrCodes[cbrForeignCurrency];
        if (!cbrCode) return;

        var end = new Date();
        var start = new Date();
        start.setDate(start.getDate() - chartDays);

        var startStr = padZ(start.getDate()) + "/" + padZ(start.getMonth()+1) + "/" + start.getFullYear();
        var endStr = padZ(end.getDate()) + "/" + padZ(end.getMonth()+1) + "/" + end.getFullYear();

        var url = "https://www.cbr.ru/scripts/XML_dynamic.asp?date_req1=" + startStr
                  + "&date_req2=" + endStr + "&VAL_NM_RQ=" + cbrCode;

        var xhr = new XMLHttpRequest();
        xhr.open("GET", url);
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status === 200) {
                try {
                    parseCbrXml(xhr.responseText);
                } catch(e) {
                    console.log("CBR XML parse error:", e);
                }
            }
        };
        xhr.send();
    }

    function parseCbrXml(xmlText) {
        var points = [];
        var min = Infinity, max = -Infinity;

        var recordRe = /<Record Date="(\d{2})\.(\d{2})\.(\d{4})"[^>]*>[\s\S]*?<Nominal>(\d+[\.,]?\d*)<\/Nominal>[\s\S]*?<Value>([\d,]+\.?\d*)<\/Value>[\s\S]*?<\/Record>/g;
        var match;
        while ((match = recordRe.exec(xmlText)) !== null) {
            var day = match[1], month = match[2], year = match[3];
            var nominal = parseFloat(match[4].replace(",", "."));
            var value = parseFloat(match[5].replace(",", "."));
            var ratePerUnit = value / nominal;

            var rate;
            if (toCurrency === "RUB") {
                rate = ratePerUnit;
            } else {
                rate = 1.0 / ratePerUnit;
            }

            var dateStr = year + "-" + month + "-" + day;
            points.push({ date: dateStr, rate: rate });
            if (rate < min) min = rate;
            if (rate > max) max = rate;
        }

        if (points.length < 2) return;

        points.sort(function(a, b) { return a.date < b.date ? -1 : 1; });
        points = fillMissingDates(points);

        min = Infinity; max = -Infinity;
        for (var fi = 0; fi < points.length; fi++) {
            if (points[fi].rate < min) min = points[fi].rate;
            if (points[fi].rate > max) max = points[fi].rate;
        }
        var rangePad = (max - min) * 0.1;
        root.chartMin = min - rangePad;
        root.chartMax = max + rangePad;
        root.chartData = points;
        chartCanvas.requestPaint();
    }

    // ── Frankfurter API (for non-RUB pairs) ──
    function fetchFrankfurterRate() {
        var xhr = new XMLHttpRequest();
        var url = "https://api.frankfurter.app/latest?from=" + fromCurrency + "&to=" + toCurrency;
        xhr.open("GET", url);
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status === 200) {
                try {
                    var data = JSON.parse(xhr.responseText);
                    root.currentRate = data.rates[toCurrency];
                    root.rateDate = formatDate(data.date);
                    root.loading = false;
                } catch(e) {
                    root.hasError = true;
                    root.errorMsg = "Parse error";
                    root.loading = false;
                }
            } else {
                root.hasError = true;
                root.errorMsg = "HTTP " + xhr.status;
                root.loading = false;
            }
        };
        xhr.send();
    }

    function fetchFrankfurterTimeseries() {
        var xhr = new XMLHttpRequest();
        var end = new Date();
        var start = new Date();
        start.setDate(start.getDate() - chartDays);
        var url = "https://api.frankfurter.app/" + dateToStr(start) + ".." + dateToStr(end)
                  + "?from=" + fromCurrency + "&to=" + toCurrency;
        xhr.open("GET", url);
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status === 200) {
                try {
                    var data = JSON.parse(xhr.responseText);
                    var points = [];
                    var dates = Object.keys(data.rates).sort();
                    var min = Infinity, max = -Infinity;
                    for (var i = 0; i < dates.length; i++) {
                        var rate = data.rates[dates[i]][toCurrency];
                        points.push({ date: dates[i], rate: rate });
                        if (rate < min) min = rate;
                        if (rate > max) max = rate;
                    }
                    points = root.fillMissingDates(points);
                    min = Infinity; max = -Infinity;
                    for (var fi = 0; fi < points.length; fi++) {
                        if (points[fi].rate < min) min = points[fi].rate;
                        if (points[fi].rate > max) max = points[fi].rate;
                    }
                    var rangePad = (max - min) * 0.1;
                    root.chartMin = min - rangePad;
                    root.chartMax = max + rangePad;
                    root.chartData = points;
                    chartCanvas.requestPaint();
                } catch(e) {
                    console.log("Chart parse error:", e);
                }
            }
        };
        xhr.send();
    }

    // ── Helpers ──
    function formatDate(dateStr) {
        var parts = dateStr.split("-");
        var months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"];
        return months[parseInt(parts[1]) - 1] + " " + parseInt(parts[2]) + ", " + parts[0];
    }

    function dateToStr(d) {
        return d.getFullYear() + "-" + padZ(d.getMonth()+1) + "-" + padZ(d.getDate());
    }

    function padZ(n) { return (n < 10 ? "0" : "") + n; }

    // Fill missing dates (weekends/holidays) by carrying forward the last known rate
    function fillMissingDates(points) {
        if (points.length < 2) return points;
        var byDate = {};
        for (var i = 0; i < points.length; i++)
            byDate[points[i].date] = points[i].rate;

        var filled = [];
        var startParts = points[0].date.split("-");
        var d = new Date(parseInt(startParts[0]), parseInt(startParts[1]) - 1, parseInt(startParts[2]));
        var endParts = points[points.length - 1].date.split("-");
        var end = new Date(parseInt(endParts[0]), parseInt(endParts[1]) - 1, parseInt(endParts[2]));
        var lastRate = points[0].rate;

        while (d <= end) {
            var key = dateToStr(d);
            if (byDate[key] !== undefined) lastRate = byDate[key];
            filled.push({ date: key, rate: lastRate });
            d.setDate(d.getDate() + 1);
        }
        return filled;
    }

    // ── Refresh timer ──
    Timer {
        interval: root.refreshMinutes * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.fetchData()
    }

    // ── Repaint on resize ──
    onWidthChanged: chartCanvas.requestPaint()
    onHeightChanged: chartCanvas.requestPaint()

    // ── Re-fetch when config changes (skip during init) ──
    property bool initialized: false
    onFromCurrencyChanged: if (initialized) fetchData()
    onToCurrencyChanged: if (initialized) fetchData()
    onChartDaysChanged: if (initialized) fetchData()

    // ── Initial load ──
    Component.onCompleted: {
        root.fetchData();
        root.initialized = true;
    }
}
