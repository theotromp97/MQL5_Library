# AGENTS.md

## What this repo is

`MQL5_Library` is a shared header-only library for MQL5 trading Expert Advisors (Trade, HedgeTrade, TradeBasket, BasketHedgeTrade, Indicators, Gui). It has no `.ex5` of its own; it is compiled through the projects that include it.

This checkout must stay at `MQL5\Include\MQL5_Library` inside the MetaTrader terminal data folder, because consumers include it as `<MQL5_Library\...>`. The consuming projects live in a separate repo, usually at `..\..\Experts\MQL5_Projects` (`https://github.com/theotromp97/MQL5_Projects`).

## Documentation rules

- **Every behavioral change adds an entry to `CHANGELOG.md`** (newest first). Say what changed, why, and which project/issue requested it, so the reason is visible here without opening the consuming project.
- **Hard-to-reverse design decisions** get a short ADR in `docs/adr/` (create the folder lazily, numbered `0001-slug.md`). Most changes do not need one.
- **Domain language** matches the `GLOSSARY.md` in the consuming projects repo (`..\..\Experts\MQL5_Projects\GLOSSARY.md`). Use its terms (Trade, Hedge Trade, Trade Basket, Signal, Profit Allocator, ...).

## Verification

Changes are validated by compiling a consuming project from the projects repo:

```powershell
cd ..\..\Experts\MQL5_Projects
powershell -File scripts/compile.ps1 -Project TestLibrary
```

Use `TestLibrary` for general library changes, or the requesting project (for example `Backtester`) when the change is specific to it.

## Commits

This is a separate git repository from the consuming projects. Commit library changes here; specs and tickets stay in the projects repo's `.scratch/` tracker.
