# Log composite objects and their nested Trades at every level

Composite classes such as `HedgeTrade`, `TradeBasket`, and `BasketHedgeTrade` contain child `Trade` objects. We log both levels: every object emits an event only when its own state actually changes, and parent events carry the child ticket IDs they know about (`initial_ticket`, `hedge_ticket`) instead of suppressing child events. This keeps the full picture — strategy-level state transitions alongside the trade mechanics that caused them — without logging duplicate status lines for one change. In Summary mode only leaf closed Trades count as outcomes; composite close events are flagged `rollup: true` so an AI does not double-count them.

## Considered Options

- **Suppress child Trade logging when nested**: rejected because it hides entry/exit mechanics and makes standalone versus nested behaviour inconsistent.
- **Log parent only**: rejected because parent status is derived and cannot explain failed or partial child actions.
- **Log both without correlation**: rejected because two Trades inside one `HedgeTrade` would be indistinguishable; ticket correlation fields fix this without back-references.
