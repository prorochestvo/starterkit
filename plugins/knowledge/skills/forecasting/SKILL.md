---
name: forecasting
description: Time-series forecasting doctrine - baseline-first discipline, data profiling (stationarity, ACF/PACF), model escalation ladder, walk-forward backtesting, metrics (MAE/RMSE/MAPE/MASE/directional accuracy), leakage traps, and Go ecosystem guidance. Load when building, evaluating, or reviewing forecasting or prediction code.
disable-model-invocation: true
---

# Time-series forecasting

General doctrine for each predictor of future values from history. Project specifics (interfaces, schemas, data access) belong in the project's own agent/CLAUDE.md. This skill is the method.

## Doctrine

- **A forecaster without a backtest is incomplete.** Ship prediction code and its validation rig in the same change. An accuracy claim is a number on a named window, not an adjective.
- **Baseline first.** Naive last-value and (if the series has a season) seasonal-naive are the mandatory baselines. Do not ship a model that does not beat `price[t-1]` on the backtest. Many "ML forecasts" in production do not beat it.
- **Interpretable beats clever.** Escalate only on demonstrated failure of the simpler model, with the numbers in the commit body: moving average → linear regression → AR(p) / exponential smoothing → Holt-Winters (trend+season) → gradient boosting on lag features → deep learning (rarely worth it below massive scale).
- **Profile before fitting.** The data justifies the model choice, not ease of implementation.

## Profiling the series

- **Stationarity**: is the mean/variance approximately constant over rolling windows? Trend or seasonality visible? AR-family models assume stationarity. To get it, difference (`y[t]=x[t]-x[t-1]`) and/or log-transform.
- **ACF**: slow decay = trend/non-stationary; sharp cutoff after lag q = MA-friendly. **PACF**: cutoff after lag p = AR(p) candidate. Select the order from the PACF, not from a guess.
- Know the series calendar: weekend/holiday gaps, intraday spikes, regime changes (a rate peg that breaks, a product launch). A model fitted across a regime change describes a series that does not exist.

## Backtesting (it decides forecast quality)

- **Walk-forward only.** Train on `[0..i]`, predict `i+1` (or `i+h`), advance. Random k-fold puts future data into training. Do not use it on time series.
- **Untouched holdout**: keep the most recent window out of all model selection. Repeated tuning against the test window is leakage by iteration.
- **Leakage traps**: features computed over the full series (global mean/std normalization); lag features that read past the cut; local-time timestamps that cross DST; backfilled/revised historical data that did not exist at prediction time.
- **Inverse-transform discipline**: if the series was differenced/logged, reverse the transform before computing metrics. Inverse-transform bugs cause very wrong results such as "MAE = 355.20". Review that step twice.
- Evaluate per horizon (h=1 and h=7 are different problems) and per segment (per currency pair / per product). Aggregates hide the segment where the model fails.

## Metrics (report several; each one alone misleads)

| Metric | Reading | Trap |
|--------|---------|------|
| MAE | same units as the target, most interpretable | scale-bound, cannot compare across series |
| RMSE | penalizes large misses | one spike dominates |
| MAPE | scale-free, comparable across series | very large near zero values, asymmetric |
| MASE | error relative to naive baseline (<1 = beats naive) | needs the naive errors computed on the same window |
| R² | variance captured; <0 = worse than predicting the mean | misleading on trended series |
| Directional accuracy | % of correct up/down calls | ignores magnitude; often the metric that matters for trading-style decisions |

Point forecasts hide uncertainty. When decisions have asymmetric costs, produce intervals or quantiles, not only the point.

## Go ecosystem honesty

- `gonum.org/v1/gonum` (`stat`, `mat`) covers the classical methods: OLS/AR(p) via `mat.Solve` on the lag design matrix, `stat.Mean/Variance/Correlation/RSquaredFrom`. Prefer it to new dependencies.
- `golearn`, `gota`, and most 2015-2018-era Go ML libraries are unmaintained. Do not add them. Go has no production-grade native ARIMA. Ship AR and document the MA gap; do not add a poorly maintained dependency.
- Serious model training in Go is not practical. The pattern that works: train elsewhere (Python) and serve via ONNX runtime in Go, or run a forecasting sidecar. The Go service owns data, backtesting and decisions.
- Anomaly detection is separate from forecasting: a parallel detector, not a `Forecaster` implementation. Cheapest credible start: residual threshold `|observed - predicted| > k·σ` over an existing forecaster.

## Review checklist

- [ ] Backtest ships with the forecaster, is walk-forward, and leaves the holdout untouched.
- [ ] Baselines (naive, seasonal-naive) in the same table; MASE < 1 or the model does not ship.
- [ ] No leakage: features, normalization and lags use only data available at prediction time.
- [ ] Metrics per horizon and per segment; inverse transform verified.
- [ ] Model order/family justified by the profile (stationarity, ACF/PACF), documented in the plan or commit.
- [ ] No new ML dependency where gonum suffices; no unmaintained libraries.
