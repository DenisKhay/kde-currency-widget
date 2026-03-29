# Currency Rate Widget for KDE Plasma

A lightweight KDE Plasma 5 desktop widget that displays live currency exchange rates with an interactive sparkline chart.

Place multiple instances on your desktop to track different currency pairs at a glance.

<!-- ![Screenshot](screenshot.png) -->

## Features

- **Live exchange rates** with configurable auto-refresh (5 min to 24 hours)
- **Interactive sparkline chart** with hover tooltips showing rate, date, and weekday
- **Period selector** — switch between 1 Week, 1 Month, 3 Months, and 1 Year views
- **Weekend markers** — pink vertical lines highlight weekends on 1W/1M charts
- **Trend coloring** — chart turns green when the rate is up, red when down
- **Dual data sources:**
  - [Central Bank of Russia](https://www.cbr.ru/) for any pair involving RUB
  - [Frankfurter](https://www.frankfurter.app/) (ECB data) for all other pairs
- **Configurable background opacity** — blend with your wallpaper
- **No API keys required**

## Supported Currencies

**RUB pairs:** USD, EUR, GBP, CNY, JPY, CHF, CAD, AUD, KRW, TRY, INR, KZT, BYN, UAH, PLN, CZK, SEK, NOK, DKK, HUF, RON, BGN, BRL, ZAR, SGD, KGS, TJS, TMT, UZS, MDL

**Non-RUB pairs:** All 30+ currencies supported by the ECB — EUR, USD, GBP, JPY, CHF, CAD, AUD, NZD, and more.

## Installation

### From source

```bash
git clone https://github.com/DenisKhay/kde-currency-widget.git
cd kde-currency-widget
plasmapkg2 -i package/
```

### Quick install (no clone)

```bash
curl -L https://github.com/DenisKhay/kde-currency-widget/archive/refs/heads/main.tar.gz | tar xz
plasmapkg2 -i kde-currency-widget-main/package/
rm -rf kde-currency-widget-main
```

After installation:
1. Right-click your desktop -> **Add Widgets...**
2. Search for **Currency Rate**
3. Drag it onto your desktop
4. Right-click the widget -> **Configure...** to set your currency pair

### Update

```bash
cd kde-currency-widget
git pull
plasmapkg2 -u package/
```

Then restart Plasma shell to reload running widgets:
```bash
kquitapp5 plasmashell && kstart5 plasmashell
```

### Uninstall

```bash
plasmapkg2 -r org.kde.plasma.currencyrate
```

## Configuration

Right-click the widget -> **Configure...** to access:

| Setting | Description | Default |
|---------|-------------|---------|
| From currency | Source currency code (e.g. `USD`) | `USD` |
| To currency | Target currency code (e.g. `RUB`) | `RUB` |
| Refresh interval | How often to fetch new rates (minutes) | `30` |
| Chart period | Sparkline time range | `1 Month` |
| Background opacity | Widget background transparency (0-100%) | `55%` |

## Requirements

- KDE Plasma 5.x (tested on 5.27)
- Internet connection for fetching rates

## Data Sources

Exchange rates are provided by:
- **[cbr-xml-daily.ru](https://www.cbr-xml-daily.ru/)** — Central Bank of Russia daily rates (for RUB pairs)
- **[frankfurter.app](https://www.frankfurter.app/)** — European Central Bank reference rates (for non-RUB pairs)

ECB publishes rates once per day around 16:00 CET on business days. Weekend and holiday rates carry forward from the last business day.

## License

GPL-3.0
