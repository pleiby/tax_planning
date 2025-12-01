# 📘 Modeling Context — Roth Conversion + DAF Planning

**Goal**  
Build a flexible tax modeling engine to analyze Roth conversions, charitable gifting (DAF), and IRMAA impacts — including marginal effective tax rates and IRMAA cliffs — for single-year and multi-year planning.

---

### 🔑 Scope of Tax Modeling

|Component|Status|
|---|---|
|Federal ordinary tax|Implemented (2024/2025/2026 provisional)|
|LTCG tax|Correct stacking logic in place|
|NIIT|Implemented with correct MAGI definition|
|Alternative Minimum Tax (AMT)|Planned|
|Virginia state tax|Implemented using bracket logic|
|Social Security taxation|Using provisional income (Pub 915-like)|
|Standard vs itemized|Correct, includes senior bonus deduction|
|Charitable deduction limits|60% cash / 30% appreciated property|
|IRMAA|Correct MAGI (AGI + tax-exempt interest); tiered annual cost|
|Effective tax rate on conversion|Computed relative to baseline|
|MAGI tracking|Tracks both IRMAA MAGI and NIIT MAGI separately|

---

### 📉 Correct MAGI Definitions

|MAGI Type|Formula|
|---|---|
|**IRMAA MAGI**|AGI + _tax-exempt interest_|
|**NIIT MAGI**|AGI + _excluded foreign earned income (Form 2555)_|
|**General MAGI (for Roth/DAF/etc.)**|Often AGI plus various add-backs depending on context|

---

### 🧪 Tests Implemented

In `test_harness.R`:

- IRMAA tier lookup (MAGI ↦ surcharge)

- NIIT threshold and rate application

- VA state bracket tests

- Taxable Social Security progression test

- Effective marginal tax rate visualization

- Conversion sweep runs correctly with IRMAA cliff overlays

---

### 📈 Conversion Sweep Features

- Run simulations across Roth conversion amounts

- Detect precise conversion amounts where IRMAA tiers start

- Visualize effective tax rate vs conversion

- Graph total tax + IRMAA cost

- Shows how “DAF gift offsets conversion”

---

### ⚙️ Next Steps (Planned)

|Task|Priority|Status|
|---|---|---|
|Parameterize engine by tax year (2024, 2025+)|High|✅ Done (2024/2025)|
|Add realistic RMD modeling|Medium|✅ Done|
|Add multiyear IRA depletion + Roth growth|Medium|✅ Done|
|Add 2026+ tax brackets with inflation projection|High|Pending|
|Add DAF gifting sweep|High|✅ Done|
|Allow tax-exempt interest toggle (IRMAA sensitivity)|High|Planned|
|IRA differential growth by asset mix|Medium|Planned|
|Strategy optimizer (minimize tax/IRMAA)|Medium|Planned|
|Export CSV for commercial software validation|Medium|Planned|
|Build Shiny/UI dashboard|Optional|Future|
|Confirm IRMAA thresholds & numbers against official CMS docs|Required|Partial (MFJ only)|

---

### 🧮 Implementation Review (2025-11-29)

#### What’s Implemented

- Federal ordinary tax via 2025 bracket tables (`federal_brackets_2025`) and `progressive_tax` integrated in scenario engine.
- Long-term capital gains stacking logic (`ltcg_tax_2025`).
- NIIT calculation with filing-status thresholds (`niit_tax`).
- Virginia bracket logic excluding Social Security from base (`va_tax`).
- Social Security taxable portion (Pub 915 style) via `taxable_ss`.
- Standard vs itemized deduction selection including age add-on; senior bonus applied post selection.
- Charitable deduction cap logic (60% cash / 30% stock) via `charitable_deduction`.
- IRMAA MAGI tracking (`magi_irmaa`) and surcharge lookup (`irmaa_annual`, `compute_irmaa_cliffs`).
- NIIT MAGI tracking placeholder (`magi_niit`).
- Conversion sweep (`run_conversion_sweep`) computing incremental/effective marginal rates.
- Visualization of effective tax rate and total tax vs IRMAA (`plot_eff_rate_with_irmaa`, `plot_total_tax_and_irmaa`).
- Embedded sanity test chunk (`unit_tests`) covering IRMAA tiers, NIIT threshold, VA brackets, SS taxation.

#### Partial / Simplified

- Senior bonus deduction phase-out: crude full-or-zero rule (no gradual taper).
- IRMAA table MFJ-only; SINGLE not implemented; data needs CMS verification.
- NIIT MAGI foreign exclusion hard-coded to zero.
- Virginia retirement subtraction / age-specific adjustments not modeled.
- Filing-status support uneven (IRMAA MFJ-only logic).
- DAF modeling limited to single gift scenario (no sweep grid).

#### Missing vs Planned Next Steps

- Year parameterization (currently hard-coded 2025 values).
- RMD modeling & IRA depletion dynamics.
- Multi-year Roth growth + depletion loop.
- DAF gifting sweep (2D grid: conversion x gift).
- Verified CMS IRMAA data + inflation projection utility.
- Tax-exempt interest sensitivity sweep (vectorized runs).
- Externalized automated tests (`testthat`) instead of Rmd chunk.
- SALT deduction phase-out / OBBB logic (simple input only now).

#### Targeted Next Steps

1. ✅ Abstract tax-year tables (`R/tax_tables.R` + `get_tax_tables(year)`).
2. ✅ Generalize deduction/bracket functions to accept `tax_year`.
3. ✅ Replace IRMAA tables with CMS Part B & D surcharges (MFJ + SINGLE) + projection helper.
4. ✅ Implement DAF gift sweep: `run_daf_conversion_grid()` with heatmap/contour plotting.
5. ✅ Add RMD + multiyear engine (Uniform Lifetime Table + balance evolution).
6. ✅ Add 2026+ tax brackets and inflation projection for future years.
7. ✅ Complete roxygen2 docs for all R/ modules.
8. ✅ IRA differential growth assumptions per asset mix (Phase 1: deterministic + Phase 2: glide paths).
9. 🔄 Withdrawal strategy abstractions (fixed %, guardrails, RMD-only, floor-ceiling, tax-aware).
10. 🔄 Retirement success metrics (probability of ruin, sustainable spend, tax drag, IRMAA exposure).
11. 🔄 Strategy optimizer (minimize cumulative tax or IRMAA exposure).
12. 🔄 Export comparison CSV for external validation.
13. 🔄 Alternative Minimum Tax (AMT) calculation with exemption phase-out.
14. Vectorize tax-exempt interest to show IRMAA threshold movement.
15. Refine senior bonus phase-out (progressive reduction model).
16. ✅ Move tests to structured `testthat` harness; CI-ready.
17. Encode OBBB SALT cap & phase-down logic (currently simple input).
18. ✅ Add tax table metadata and data integrity controls.
19. 🔄 Portfolio helper module with asset table (expected_return, volatility, beta).
20. 🔄 Monte Carlo stochastic returns with correlation matrices and seed control.

---

### 📊 Multi-Year Analysis (Implemented)

#### Status: ✅ Operational (commit 92a54c7)

The multi-year simulation engine (`R/multi_year_engine.R`) provides comprehensive modeling of Roth conversion strategies over time.

#### Features

- **RMD Modeling** (`compute_rmd_factor`)
  - Uniform Lifetime Table (ages 73-100) per IRS Pub. 590-B
  - Automatic calculation when age_primary >= rmd_age (default 73)
  - RMD amount excluded from conversion-eligible balance

- **Multi-Year Simulation** (`simulate_multi_year`)
  - Year-by-year traditional and Roth IRA balance tracking
  - Planned Roth conversion schedule with balance constraints
  - RMD distribution (taxable, cannot be converted)
  - Differential growth rates (traditional vs Roth)
  - Incremental tax calculation (with vs without conversion)
  - Effective tax rate per conversion amount

- **Order of Operations (per year)**
  1. Determine RMD if age_primary >= rmd_age
  2. Apply RMD (taxable) distribution
  3. Apply planned Roth conversion from remaining balance
  4. Compute taxes via `scenario_tax` for both scenarios
  5. Grow remaining traditional and Roth IRA balances

#### Test Coverage

- ✅ 140 tests passing across all modules
- `test_multi_year.R`: IRA depletion, RMD onset at age 73, effective tax rate
- `test_asset_mix_growth.R`: Weighted returns, inflation/fee adjustments
- `test_glide_path.R`: Year-indexed mixes change applied growth

#### Asset Mix & Glide Path Features (Phase 1 & 2)

- ✅ **Deterministic Asset Mix Growth**
  - Optional `asset_expected_returns`, `trad_asset_mix`, `roth_asset_mix` parameters
  - Weighted average growth derived from asset class expected returns
  - Optional `inflation_rate` and `fee_rate` adjustments for real net returns
  - Applied rates recorded in `growth_trad_applied`, `growth_roth_applied` columns

- ✅ **Glide Path Support**
  - `trad_mix_schedule`, `roth_mix_schedule` for year-indexed time-varying allocations
  - Automatic de-risking or rebalancing patterns over simulation horizon
  - Liberal inline comments explaining tax and investment logic

#### Next Enhancements

1. Withdrawal strategy abstractions (Phase 3)
2. Retirement success metrics (Phase 5)
3. Strategy optimizer (minimize cumulative tax or IRMAA) (Phase 6)
4. CSV export for commercial software validation
5. Monte Carlo stochastic returns (Phase 4)

---

### 📐 Integrated Tax + Investment Planning Roadmap

The tax engine increasingly interfaces with investment and retirement planning decisions (asset allocation, withdrawal sequencing, guardrails). A phased approach ensures correctness and extensibility.

#### Phase Overview

| Phase | Focus | Deliverables |
|-------|-------|--------------|
|1|Deterministic asset-mix growth|`simulate_multi_year` asset mix + expected returns; per-year applied growth columns|
|2|Glide path / dynamic allocation|Time-varying mixes (list or function); validation tests for weight evolution|
|3|Withdrawal strategy abstractions|Strategy interface (fixed %, guardrails, floor/ceiling, RMD-only, tax-aware ordering)|
|4|Monte Carlo returns|Asset table with expected_return, volatility, correlation; multi-path simulation; seed control|
|5|Success metrics|Probability of depletion, sustainable real spend, cumulative tax drag, IRMAA tier exposure|
|6|Optimizer layer|Search / heuristic or dynamic programming minimizing composite objective (tax + risk + IRMAA) |
|7|Reporting / Dashboard|HTML/Shiny summary with charts (spend trajectory, balances, tax breakdown, risk bands)|

#### Core Design Principles

- Separation of concerns: portfolio evolution calculates growth; tax engine remains purely income→tax.
- Deterministic first, then stochastic (enforce identical outputs for seed=123 across runs).
- Backward compatibility: default arguments reproduce legacy scalar growth behavior.
- Transparency: record applied growth rates and mixes directly in yearly output.
- Composability: each year’s result is an immutable record (avoid hidden global state).
- Auditability: attach metadata (version, seed, inflation assumptions) to multi-path summaries.

#### Portfolio Modeling (Future)

`portfolio_state` (list or S3): balances, asset_mix, expected_return, volatility (optional), beta (optional), expense_ratio.

`portfolio_params` will eventually include:

- `assets` tibble: asset, expected_return, volatility, beta, expense_ratio
- `correlation_matrix`: symmetric matrix for multivariate shocks
- `mode`: "deterministic" | "stochastic"
- `inflation_rate`, `fee_rate`

Helper: `derive_growth_rate(mix, assets, inflation_rate=NULL, fee_rate=NULL)` returns net annual growth.

#### Withdrawal Strategy Abstractions (Planned)

`withdraw_strategy(year_index, portfolio_state, context)` → list(trad_withdraw, roth_withdraw, taxable_withdraw, notes)

Strategies:

- Fixed percentage (e.g. 4% of total start-of-year balance)
- Guardrails (Guyton-Klinger style with upper/lower bands)
- Floor/Ceiling inflation-adjusted targets
- RMD-only baseline
- Tax-aware ordering (optimize marginal tax + IRMAA cliff avoidance)

#### Success Metrics (Phase 5)

| Metric | Definition |
|--------|------------|
|Probability of ruin|Share of Monte Carlo paths with balances below threshold before horizon|
|Cumulative tax drag|Sum of taxes / sum of gross withdrawals|
|Sustainable real spend|Median (and p10/p90) inflation-adjusted after-tax spend trajectory|
|IRMAA exposure|Distribution of years in each surcharge tier|
|Effective conversion tax|Incremental tax / conversion amount averaged across years|

#### Optimization Concepts (Phase 6)

Objective candidates: minimize present value of taxes + weighted IRMAA costs – risk penalties, subject to spend floor.
Potential methods: grid search for small schedules; heuristic local search; dynamic programming (state: age, balances, tax bracket).

#### Performance & Caching

- Memoize tax results for identical income vectors (conversion / RMD permutations) in Monte Carlo loops.
- Precompute bracket threshold inflation paths.
- Vectorize IRMAA cliff detection.

#### Data Contracts (Draft)

- `TaxScenarioInput`: wages, pensions, ira_distrib, roth_conversion, etc.
- `PortfolioState`: trad_balance, roth_balance, asset_mix_trad, asset_mix_roth.
- `WithdrawalDecision`: amounts + rationale.
- `YearResult`: union of tax + portfolio + withdrawal + metadata.
- `SimulationSummary`: aggregate metrics + metadata + seed.

---

### ✅ Phase 1 & 2 Implementation Status

**Phase 1: Deterministic Asset-Mix Growth (commit e1d00b3)**

Deterministic asset-mix growth added to `simulate_multi_year` via optional arguments:

- `asset_expected_returns`, `trad_asset_mix`, `roth_asset_mix`, `inflation_rate`, `fee_rate`

Outputs now include applied rate columns: `growth_trad_applied`, `growth_roth_applied`.
Backward compatible (legacy scalar rates used when mixes absent).

**Phase 2: Glide Path Support (commit d353832)**

Time-varying asset allocations implemented via:

- `trad_mix_schedule`, `roth_mix_schedule` (list of year-indexed mixes)
- Liberal inline comments explaining tax and investment logic throughout
- Test coverage: 140 tests passing including glide path validation

Next incremental step: Phase 3 withdrawal strategy abstractions (fixed %, guardrails, RMD-only, floor-ceiling, tax-aware ordering).

---

### 🛡️ Data Integrity & Provenance Controls

The following safeguards reduce risk of incorrect or stale tax inputs:

- **Year Metadata**: Each tax table list includes `metadata` (year, source_url, publication_date, source_type, provisional flag, notes). Retrieve via `tax_table_metadata(year)`.
- **Provisional Isolation**: Years marked `provisional = TRUE` (2025, 2026) require explicit opt-in (`use_provisional = TRUE`). Disabling provisional mode inflates from the latest authoritative base (2024) instead of using provisional values.
- **Inflation Projection Transparency**: Future-year projections record `projected_from`, `inflation_rate`, and `projection_method` for audit.
- **Structural Tests**: Validate monotonic bracket ordering and non-overlap across filing statuses (ordinary & LTCG).
- **Cross-Year Inflation Sanity**: Ensures projected standard deduction and first bracket edges follow uniform inflation within rounding tolerance; NIIT thresholds verified constant.
- **Staleness Guard**: Fails tests if provisional tables exceed aging threshold (currently 450 days) without authoritative Rev. Proc replacement.
- **Fallback Safety**: Automatic inflation projection prevents silent failure when authoritative data missing.
- **Planned Hardening**: Ingestion script for parsing official IRS Rev. Proc tables; reduce staleness threshold once ingestion automated.

Usage recommendation: Include `tax_table_metadata()` snapshots alongside scenario outputs for external validation or audit trails.

---

### 🔗 Sources to include later

|Type|Source|
|---|---|
|IRMAA thresholds and surcharges|CMS.gov / SSA Medicare Premiums document|
|2024–2025 Federal tax brackets|IRS Rev. Proc. 23-34|
|VA state tax rules|Virginia Dept. of Taxation|
|Social Security taxation|IRS Pub 915|
|NIIT rules|IRS §1411 regulations|

---

Testing and usage instructions: see the project `README.md`.
