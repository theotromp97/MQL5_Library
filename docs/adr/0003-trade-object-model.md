# Trade objects model broker state explicitly and share one `CTrade`

`Trade`, `TradeBasket`, and `HedgeTrade` wrap live broker positions and orders. We keep a single EA-owned `CTrade*` shared by pointer across all objects instead of each class owning a `CTrade` value member, because a by-value manager separates `ResultRetcode()`/result fields from the operation that actually failed and makes error correlation ambiguous.

## Decisions

- **Hedging accounts only.** Each `Trade` maps one order/position lifecycle and captures `positionID` from deal history (`DEAL_POSITION_ID`) rather than assuming `order ticket == position ID`. Netting accounts are out of scope.
- **Broker is authoritative on `Update()`.** Phase, live TP/SL, volume, average entry and external cancels/modifies/SL-TP hits come from the terminal; entries, exits (both `DEAL_ENTRY_OUT` and `DEAL_ENTRY_OUT_BY`) and net P&L come from deal history. `Update()` is `void`; actions return `bool`.
- **Full fills assumed, partial closes supported.** Pending order volume is not counted as filled volume. A partially closed `Trade` stays `Filled` until its volume reaches zero; exits are recorded by deal ticket so the final partial close is not double-counted.
- **Composite status is derived, never stored as source of truth.** `TradeBasket` and `HedgeTrade` recompute status from member states. `TradeBasket::Update()` never auto-closes; when a member closes (for example a shared TP/SL hit), the basket explicitly closes filled members and cancels pending ones. `HedgeTrade` places its hedge only after the initial trade fills and rebalances at `initialHedgeDistance` from the last exit after a trim.
- **No automatic retry on failed closes.** `Close()`/`CloseAll()` act once, return `false` on failure, and leave status recomputed from actual member states so the caller can retry. Automatic retry is a future TODO.
- **v1 manages only objects created in the current run.** There is no restart/attach-to-existing-position feature.
- **Vocabulary rename `Open` -> `Pending`.** Status values use `Pending` (`IsPending()` primary, `IsOpened()` forwarding alias), while action method names (`Enter`, `Open`, `Start`) are unchanged.

## Considered Options

- **Per-object `CTrade` copies**: rejected because result state and retcode cannot be attributed to the failing object and EA-level settings drift.
- **`Update()` auto-closes baskets**: rejected because closing is a strategy decision and silent broker actions surprise callers; explicit `CloseAll()` keeps control with the strategy/GUI.
- **Store computed basket/hedge status as source of truth**: rejected because it diverges from broker reality after external actions or partial closes.
