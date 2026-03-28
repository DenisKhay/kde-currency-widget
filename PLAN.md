# KDE Plasma Currency Widget

## Goal

A desktop Plasmoid that shows a currency exchange rate with a sparkline chart.
Each widget instance is configured for one currency pair (e.g., USD→RUB).
Place multiple instances on the desktop for different pairs.

![Reference design](./reference-design.png)

## Environment

- **OS**: Ubuntu 24.04 LTS (Kubuntu)
- **Plasma**: 5.27.12
- **Plasmoid format**: Plasma 5 QML (import org.kde.plasma 2.0)

## Architecture

```
kde-currency-widget/
├── package/
│   ├── metadata.desktop          # Plasmoid metadata (name, icon, id)
│   ├── contents/
│   │   ├── ui/
│   │   │   ├── main.qml          # Main widget UI (rate + sparkline)
│   │   │   └── config/
│   │   │       └── ConfigGeneral.qml  # Settings page (currency pair)
│   │   └── config/
│   │       └── main.xml          # Config schema (fromCurrency, toCurrency, refreshInterval)
├── PLAN.md                       # This file
└── reference-design.png          # Visual reference from Google
```

## API Choice: frankfurter.app

- Free, no API key required
- Powered by ECB (European Central Bank) data
- Supports 30+ currencies including RUB, USD, EUR, CAD, GBP, etc.
- Has `/timeseries` endpoint for the sparkline chart
- Updated daily (ECB publishes rates ~16:00 CET on business days)

### Endpoints

```
# Latest rate
GET https://api.frankfurter.app/latest?from=USD&to=RUB
→ { "amount": 1, "base": "USD", "date": "2026-03-24", "rates": { "RUB": 81.01 } }

# Last 30 days for sparkline
GET https://api.frankfurter.app/2026-02-22..2026-03-24?from=USD&to=RUB
→ { "base": "USD", "start_date": "...", "end_date": "...",
     "rates": { "2026-02-22": { "RUB": 78.5 }, "2026-02-23": { "RUB": 79.1 }, ... } }

# List of supported currencies
GET https://api.frankfurter.app/currencies
→ { "AUD": "Australian Dollar", "CAD": "Canadian Dollar", ... }
```

### Limitation

ECB does not publish rates on weekends/holidays — the API returns the last known rate.
This is fine for a desktop widget (it's what Google shows too).

### Fallback API

If frankfurter.app goes down or drops RUB support:
- **exchangerate.host** — same ECB data, similar API shape, also free/no key

## Implementation Plan

### Phase 1: Boilerplate (~1h)

1. Create `metadata.desktop` with:
   - `X-KDE-PluginInfo-Name=org.kde.plasma.currencyrate`
   - `X-KDE-PluginInfo-Category=Online Services`
   - `X-Plasma-API=declarativeappletscript`
   - `X-Plasma-MainScript=ui/main.qml`
2. Create minimal `main.qml` that shows "Hello World" in a Plasma frame
3. Install with `plasmapkg2 -i package/` and verify it appears in "Add Widgets"

### Phase 2: Fetch & Display Rate (~2h)

1. In `main.qml`, use `XMLHttpRequest` to fetch latest rate from frankfurter.app
2. Display:
   - "1 USD = 81.01 RUB" as the main text
   - Source date below in smaller text
   - Currency names (full, from the `/currencies` endpoint)
3. Add a `Timer` that refreshes every 30 minutes (configurable later)
4. Handle loading/error states (show "..." while loading, "Error" on failure)

### Phase 3: Sparkline Chart (~2-3h)

1. Fetch 30-day timeseries from frankfurter.app
2. Draw sparkline using QML `Canvas`:
   - Normalize values to canvas height
   - Draw polyline path with semi-transparent fill below
   - Show min/max labels
   - Highlight current value with a dot
3. Color: green if rate went up over period, red if down (relative to "to" currency)

### Phase 4: Config Page (~1h)

1. Create `main.xml` config schema with:
   - `fromCurrency` (string, default "USD")
   - `toCurrency` (string, default "RUB")
   - `refreshMinutes` (int, default 30)
   - `chartDays` (int, default 30)
2. Create `ConfigGeneral.qml` with:
   - Two dropdowns populated from `/currencies` endpoint
   - Refresh interval spinner
   - Chart period dropdown (7d / 30d / 90d / 1y)
3. Wire config values to main.qml via `plasmoid.configuration.*`

### Phase 5: Polish (~1-2h)

1. Style to match Plasma theme (use `PlasmaCore.Theme` colors)
2. Handle compact (panel) vs. full (desktop) representation
3. Tooltip on hover showing last update time
4. Proper loading skeleton while fetching
5. Icon for the widget browser

## Dev Workflow

```bash
# Install for testing
cd ~/Projects/kde-currency-widget
plasmapkg2 -i package/

# After changes — reinstall
plasmapkg2 -u package/

# Remove
plasmapkg2 -r org.kde.plasma.currencyrate

# View QML errors
journalctl --user -b -t plasmashell | tail -50

# Quick test without adding to desktop (opens in a window)
plasmawindowed org.kde.plasma.currencyrate
```

## Visual Design (from reference)

The Google widget shows:
- **Top left**: "1 United States Dollar equals" (small text)
- **Main**: "81.01 Russian Ruble" (large bold text)
- **Subtitle**: Date + source
- **Right side**: Sparkline chart with period selector tabs
- **Chart**: Green line with gradient fill, axis labels

For our Plasmoid, simplified:
- **Line 1**: "1 USD =" (small, theme secondary color)
- **Line 2**: "81.01 RUB" (large, theme primary color)
- **Line 3**: "Mar 24, 2026" (small, muted)
- **Right/Below**: Sparkline (auto-sized, theme accent color)
- **No interactive elements** — everything configured via right-click > Configure

## Estimated Total Effort

~6-10 hours for a working widget with chart and config.

## Starting Command

When ready to implement:
```
cd ~/Projects/kde-currency-widget
# Ask Claude to implement Phase 1
```
