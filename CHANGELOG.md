# Changelog

Behavioral changes to `MQL5_Library`, newest first. Add an entry for every change that alters how consuming projects behave. Pure refactors and comment/formatting changes do not need one.

Entry format:

```md
## YYYY-MM-DD — <short summary>
- **What:** <behavioral change>
- **Why:** <reason / problem solved>
- **Requested by:** <project and/or `.scratch/<feature-slug>` ticket or issue link>
```

## 2026-12-27 - Fix `Trade`, `TradeBasket` and `HedgeTrade` trade-object model
- **What:** `Trade` now reconciles phase, live TP/SL/volume/average entry from the broker and entries/exits/net P&L from deals on `Update()`, captures `positionID` from deals instead of assuming order ticket equality, supports pending and filled lifecycles through `Close()`/`Cancel()`, resets accumulation on reuse, reverts failed TP/SL modifies, returns `bool` from actions, prevents double exits on final partial close, guards empty `Draw()` data, and no longer silently falls back to a market order when `SetStopOrder` fails. `TradeBasket` stores references to member `Trade` objects, aggregates volume/average/P&L on demand, applies one shared TP/SL to all members, derives status (`None`/`Pending`/`PartialFilled`/`Filled`/`Closed`/`Cancelled`), tracks `lastStatus` for one-shots, and runs close-all (closing filled, cancelling pending) when a member closes; `CloseAll()` returns `bool` without retry. `HedgeTrade` uses one `Init()`-initialised state machine, places the hedge leg only after the initial trade fills at the filled average entry ∓ distance, treats initial TP before hedge fill as a `clean_trade_closed` event, trims the correct leg with capped volume, rebalances at `initialHedgeDistance` from the last exit, and returns `bool` from `Close()`. All classes share one EA-owned `CTrade*`; status vocabulary is `Pending` with `IsOpened()` as alias; `TradeDcaClasses.mqh` removed; `BasketHedgeTrade` status enum renamed only; include guards added.
- **Why:** Fix incorrect status, volume and P&L bookkeeping, wrong-leg trimming and stale state found in the trade-object review, and make the objects a reliable broker-authoritative model for strategies and the GUI.
- **Requested by:** `MQL5_Projects` `.scratch/trade-objects-review` (tickets `01`-`04`).

## 2026-12-27 - Implement `SetPosition(double)` stub on `Container`
- **What:** `Container` now implements `iGuiObject::SetPosition(double _y)` as a silent `return false;` stub, matching `Grid`'s existing stub for the same price-anchor overload. Pixel-positioned composites do not support chart price anchoring.
- **Why:** `SetPosition(double)` was added to `iGuiObject`, leaving `Container` abstract (`cannot instantiate abstract class`) and breaking any consumer that declares a `Container` variable.
- **Requested by:** `MQL5_Projects` `Hedging_DCA` (`Gui.mqh` compile failure; same error surfaced in `TestLibrary`).

## 2026-12-26 - Fix structured logging review findings
- **What:** `run_started` now always carries `tester`/`optimization` booleans and zero `run_stopped` counts/duration; `LogEvent::Int`/`Num`/`Price` accept `includeZero` for fields that must appear even when zero (`tp_changed`/`sl_changed` `old`/`new`, `profit_distance_changed`/`hedge_distance_changed` `old`/`new`, `button_clicked` `return_code`); HedgeTrade distances round to symbol digits; event counts only include events actually written before the file sink failed; Trade `Update()` emits its status transition after `AddExit()`/`CalculatePNL()` and closed outcomes read history deals so `exit_price`/`realized_pnl` are populated; failed close/modify errors include the attempted volume/price; HedgeTrade rollup close P&L uses updated child P&L.
- **Why:** Make Summary leaf/rollup outcomes and zero-valued fields accurate for human and AI analysis.
- **Requested by:** `MQL5_Projects` `.scratch/library-logging` (code review of tickets `01`-`05`).

## 2026-12-26 — Instrument Trade, HedgeTrade, TradeBasket, BasketHedgeTrade, and Gui with structured logging
- **What:** Added structured `Logger` events to `Trade/Trade.mqh` (order/fill/cancel/close events, single status-transition helper, TP/SL changes, entry/exit/partial-close events, operation errors with retcode/description), `HedgeTrade/HedgeTrade.mqh` (opened, hedge order placed, distance changes, trimmed, status transitions, close requested, rollup close, errors), `TradeBasket/TradeBasket.mqh` (trade added/removed at Debug, basket status changes with counts, rollup close, cancel failure), `BasketHedgeTrade/BasketHedgeTrade.mqh` (existing `TransitionToState` only; the incomplete stub was not otherwise changed), and `Gui/*.mqh` (button clicks only when clicked, container collapse without duplicate click, Debug lifecycle events, Error failures). Replaced stray `Print`/`printf`/`Alert` calls with Logger events. Observed Trade closes from `Update()` emit `closed` so Summary mode counts leaf outcomes; `Logger` numeric output now normalises rounded negative zero to `0`.
- **Why:** Record what strategies and GUI objects actually did in comparable JSONL runs without changing trading logic or constructors.
- **Requested by:** `MQL5_Projects` `.scratch/library-logging` (tickets `02-log-trade-and-hedge`, `03-log-baskets`, `04-log-gui`).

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
