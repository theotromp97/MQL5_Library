# Changelog

Behavioral changes to `MQL5_Library`, newest first. Add an entry for every change that alters how consuming projects behave. Pure refactors and comment/formatting changes do not need one.

Entry format:

```md
## YYYY-MM-DD — <short summary>
- **What:** <behavioral change>
- **Why:** <reason / problem solved>
- **Requested by:** <project and/or `.scratch/<feature-slug>` ticket or issue link>
```

## 2026-12-26 — Add structured logging core (`Logger`)
- **What:** Added `Logging/Logger.mqh` (`CLogger Logger`) with readable JSONL events, `Error`/`Warn`/`Info`/`Debug` levels, `Full`/`Summary` modes, lazy initialisation, per-run `current.jsonl`/`runs.jsonl`/`runs\<run_id>.jsonl` artifacts under `FILE_COMMON\Logs\MQL5_Library\<Program>\`, run parameters, optional archive, retention pruning, optional console echo, and non-fatal file failures. Existing library classes do not call it yet.
- **Why:** Give humans and AI a structured record of strategy behaviour and comparable run outcomes without changing library class constructors.
- **Requested by:** `MQL5_Projects` `.scratch/library-logging` (ticket `01-logger-core`).

## Current state (2026-12-26)

Baseline summary of the existing modules before this changelog started; older history is in git.

- **Trade** (`Trade/`): wraps a single CTrade position with direction, volume, entries, exits, take profit, stop loss, status tracking (open/filled/closed/cancelled), and P&L calculation.
- **HedgeTrade** (`HedgeTrade/`): a Trade that opens an opposing hedge when price moves against it, with configurable hedge and profit distances and hedge state tracking.
- **TradeBasket** (`TradeBasket/`): groups several Trades in one direction into a basket with aggregate volume, average entry, and basket status tracking; includes DCA class scaffolding.
- **BasketHedgeTrade** (`BasketHedgeTrade/`): combines a DCA TradeBasket with a protective hedge trade — hedge trigger distance, hedge profit target, manual DCA add and force hedge.
- **Indicators** (`Indicators/`): signal helpers for entry/trend indicators (RSI, Bollinger Bands, engulfing, Ergodic TSI, SuperTrend, ADX) returning long/short/none signals.
- **Gui** (`Gui/`): immediate-mode GUI object hierarchy — BaseGui, GuiObject/GuiTextObject, Button, Input, Label, Grid, Container, HLine, Arrow, Rectangle, ObjectStyle, TextStyle, plus array helpers.
- **HelpFunctions** (`HelpFunctions.mqh`): generic array utilities (AddArray, RemoveFromArray, SwapArray).
