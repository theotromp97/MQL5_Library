# Structured JSONL logging with single-writer artifacts

`MQL5_Library` needs event logging that an AI or human can read cheaply across live runs, backtests, and optimisation sweeps. We use a central static `Logger` in the library, emitting readable compact JSONL (`snake_case`, change-only events, omitted defaults) into per-program files under `FILE_COMMON`: a truncated `current.jsonl` for single-run detail, an append-only `runs.jsonl` index of compact Run Summaries for single-process runs, and per-run `runs\<run_id>.jsonl` files written by optimisation passes so no two writers share a file. Optimisation defaults to Summary mode (errors, closed-trade outcomes, run statistics) to avoid slowing sweeps and drowning the signal, with Full available by override. Logging is on by default, lazy-initialised, and non-fatal to trading.

## Considered Options

- **Print/tester log only**: rejected because platform lines are noisy and hard for tools to parse.
- **One shared file for all runs**: rejected because a truncated stable file loses earlier trials and optimisation agents would race on one file.
- **CSV or `key=value` text**: rejected in favour of JSONL for variable per-event fields and easy machine parsing.
- **Dependency-injected logger objects**: rejected because it would change constructors and every consumer; a static logger keeps zero-change adoption.
- **Always-on full logging in optimisation**: rejected for performance and token-cost reasons; Summary is the default.
