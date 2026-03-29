# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

A KDE Plasma 5 desktop widget (plasmoid) that shows a currency exchange rate with a sparkline chart. Each widget instance is configured for one currency pair (e.g., USD→RUB). Targets Plasma 5.27 on Kubuntu 24.04.

## Dev Commands

```bash
# Install widget for testing
plasmapkg2 -i package/

# Reinstall after changes
plasmapkg2 -u package/

# Remove widget
plasmapkg2 -r org.kde.plasma.currencyrate

# Quick test in a standalone window (no need to add to desktop)
plasmawindowed org.kde.plasma.currencyrate

# View QML errors
journalctl --user -b -t plasmashell | tail -50
```

## Architecture

Single-file QML plasmoid — all widget logic lives in `package/contents/ui/main.qml`.

### Dual API Strategy

The widget uses two different APIs depending on the currency pair:
- **RUB pairs** → Central Bank of Russia (`cbr-xml-daily.ru` for latest rate, `cbr.ru/scripts/XML_dynamic.asp` for timeseries). CBR returns XML with rates per Nominal units (e.g. 100 JPY = X RUB), which must be divided by Nominal.
- **Non-RUB pairs** → `api.frankfurter.app` (ECB data, JSON). Free, no API key.

The `useCbr` property auto-selects the API based on whether `fromCurrency` or `toCurrency` is "RUB".

### Config Binding

Config values are defined in `main.xml` (schema) → exposed via `plasmoid.configuration.*` in QML. The config UI (`ConfigGeneral.qml`) binds via `cfg_*` property aliases. Changes to currency or chart period trigger automatic re-fetch.

### Chart

Canvas-based sparkline drawn in the `onPaint` handler. Green if rate went up over the period, red if down. Supports hover interaction with crosshair and tooltip. Period tabs (1W/1M/3M/1Y) switch chart range inline.
