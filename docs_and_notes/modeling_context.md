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

## 📝 Code Quality Standards

### Liberal Inline Comments Required

**All code must include extensive explanatory comments** to make the tax and investment logic transparent and maintainable:

1. **Tax Logic Comments**: Explain every tax calculation with references to IRS publications, tax law, or planning rationale
   - Example: "Tax logic: RMDs are taxable distributions and cannot be converted to Roth"
   - Include AGI/MAGI impacts, bracket interactions, IRMAA cliffs

2. **Investment Logic Comments**: Document portfolio modeling assumptions and rationale
   - Example: "Investment logic: Annual account growth modeled as weighted average of asset-class returns"
   - Explain inflation adjustments, fee drag, real vs nominal returns

3. **Financial Planning Context**: Clarify why each step matters for retirement planning
   - Example: "Financial note: Roth conversions move dollars from tax-deferred to tax-free"
   - Explain conversion timing, withdrawal ordering, RMD minimization strategies

4. **Section Headers**: Use clear numbered section headers with descriptive labels
   - Example: "# 1. RMD Computation" or "# 3. Tax Scenarios"

5. **Inline Clarifications**: Add comments for non-obvious calculations
   - Explain variable names, edge cases, boundary conditions
   - Document simplifying assumptions and limitations

**Anti-pattern**: Removing comments during refactoring to "clean up" code. Comments are features, not clutter.

**Rationale**: This is tax and financial planning software where correctness is paramount. Liberal comments enable:
- Verification against IRS publications and tax law
- Understanding trade-offs in planning strategies  
- Auditing calculations for edge cases
- Onboarding contributors without domain expertise
- Catching bugs through explicit documentation of intent

### Docstrings and Examples

- Every exported function must have complete roxygen2 documentation
- Include @param descriptions for all arguments with units and constraints
- Provide @examples showing realistic use cases
- Document @return structure with all column names and meanings
- Add @details explaining calculation methods and assumptions

---

### 📈 Conversion Sweep Features

- Run simulations across Roth conversion amounts

- Detect precise conversion amounts where IRMAA tiers start

- Visualize effective tax rate vs conversion

- Graph total tax + IRMAA cost

- Shows how “DAF gift offsets conversion”

---

#### Roadmap: Targeted Development Steps

Priority sequence reflecting completed foundational work and upcoming strategic capabilities.

|Step|Task|Status|Phase|
|----|----|------|-----|
|1|Abstract tax-year tables (R/tax_tables.R + get_tax_tables(year))|✅ Done|Foundation|
|2|Generalize deduction/bracket functions to accept tax_year|✅ Done|Foundation|
|3|Replace IRMAA tables with CMS Part B & D surcharges (MFJ + SINGLE) + projection helper|✅ Done|Foundation|
|4|Implement DAF gift sweep: run_daf_conversion_grid() with heatmap/contour plotting|✅ Done|Foundation|
|5|Add RMD + multiyear engine (Uniform Lifetime Table + balance evolution)|✅ Done|Foundation|
|6|Add 2026+ tax brackets and inflation projection for future years|✅ Done|Foundation|
|7|Complete roxygen2 docs for all R/ modules|✅ Done|Foundation|
|8|IRA differential growth assumptions per asset mix (Phase 1: deterministic + Phase 2: glide paths)|✅ Done|Portfolio|
|9|Withdrawal strategy abstractions (fixed %, guardrails, RMD-only, floor-ceiling, tax-aware)|🔄 In-Progress|Portfolio|
|10|Retirement success metrics (probability of ruin, sustainable spend, tax drag, IRMAA exposure)|Planned|Analytics|
|11|Strategy optimizer (minimize cumulative tax or IRMAA exposure)|Planned|Analytics|
|12|Export comparison CSV for external validation|✅ Done|Tooling|
|13|Alternative Minimum Tax (AMT) calculation with exemption phase-out|Planned|Tax|
|14|Vectorize tax-exempt interest to show IRMAA threshold movement|Planned|Tax|
|15|Refine senior bonus phase-out (progressive reduction model)|Planned|Tax|
|16|Move tests to structured testthat harness; CI-ready|✅ Done|Quality|
|17|Encode OBBB SALT cap & phase-down logic (currently simple input)|Planned|Tax|
|18|Add tax table metadata and data integrity controls|✅ Done|Quality|
|19|Portfolio helper module with asset table (expected_return, volatility, beta)|Planned|Portfolio|
|20|Monte Carlo stochastic returns with correlation matrices and seed control|Planned|Portfolio|
|21|Dedicated analytic workbook refactor (roth_daf_model_2025.Rmd as primary analysis hub)|✅ Done|Tooling|
|22|High quality user interface (Shiny) allowing experimentation with full scenario analysis capabilities|Planned|Interface|
|23|Address linter warnings and VSCode Problems diagnostics (routine quality maintenance)|Recurring|Quality|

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

See consolidated **Roadmap: Targeted Development Steps** table above (Steps 9-22).

**Key near-term priorities:**
- Tax-aware withdrawal ordering (Step 9)
- Bracket threshold annotation helpers (enabling Steps 9, 11, 14)
- Expanded income classes (LTCG, tax-exempt interest) to trigger NIIT/IRMAA in diagnostics (Step 14)
- Conversion optimizer stub (Step 11)
- Analysis workbook refactor (Step 21)
- Shiny interface (Step 22)

Deprecated old inline list; see roadmap table for authoritative sequence and status.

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

---

### 🧭 Current Working TODOs (Dec 2025)

Active development tasks extracted from roadmap. Updated dynamically; mirror of agent task list.

|ID|Task|Purpose|Roadmap Step|Status|
|--|----|-------|------------|------|
|1|Refactor `roth_daf_model_2025.Rmd`|Primary analytic workbook (parameters + scenarios + diagnostics) separate from vignette|Step 21|✅ Done|
|2|Annotate bracket thresholds|Helper `get_bracket_breakpoints()` + `get_irmaa_cliffs()` returning edges; overlay on plots|Enables 9,11,14|✅ Done|
|3|Expand income classes in sweeps|Include LTCG + tax-exempt interest to trigger NIIT/IRMAA; comparative effective rate charts|Step 14|Not Started|
|4|Tax-aware withdrawal ordering|Prototype heuristic `tax_aware_withdrawals()` evaluating marginal + IRMAA impact|Step 9|Not Started|
|5|Stub `optimize_conversion_schedule()`|Placeholder + interface docs for future lifetime tax optimization|Step 11|Not Started|
|6|Scaffold minimal Shiny app|Interactive exploration: conversion sweep, SS torpedo, multi-curve, export|Step 22|Not Started|
|7|Address linter/VSCode Problems|Scan and resolve formatting + substantive diagnostics (701 currently flagged)|Step 23|Recurring|

**Recent completions (Dec 2025):**
- **MAGI disambiguation**: Eliminated ambiguous `magi` field; `scenario_tax()` now returns explicit `magi_irmaa` and `magi_niit` columns
- **Bracket helpers module**: New `R/bracket_helpers.R` with five functions:
  - `get_bracket_breakpoints()`: Returns ordinary income bracket edges
  - `get_irmaa_cliffs()`: Returns IRMAA MAGI tiers with annual costs
  - `get_niit_threshold()`: Returns NIIT MAGI threshold
  - `annotate_brackets()`: Overlays grey dashed lines on ggplot at bracket transitions
  - `annotate_irmaa_cliffs()`: Overlays red dotted lines at IRMAA cliffs
- **Analysis workbook**: Refactored `roth_daf_model_2025.Rmd` with Parameter Control Block pattern, bracket-annotated sweep plots, SS torpedo diagnostics, multi-year comparisons, DAF grid heatmap
- **DAF heatmap enhancement**: `plot_daf_offset_heatmap()` now uses diverging red-white-blue gradient (white = break-even) with optional `show_baseline_contour` for zero-tax-change overlay
- **Export improvements**: `export_multi_year()` auto-creates `results/` directory, auto-timestamps filenames, prints confirmation messages
- **Dev workflow docs**: Added Development Workflow section to README.md documenting `devtools::document()`, `devtools::test()`, `devtools::install()` sequence

**Sequencing rationale:**
- Analysis Rmd refactor first → prevents duplicated vignette logic, stable execution canvas.
- Bracket helper next → enables tax-aware ordering and optimizer.
- Income class expansion → enriches dataset for optimizer + success metrics.
- Tax-aware ordering → leverages bracket helper, precedes optimizer.
- Optimizer stub → defines interface before implementation.
- Shiny last → wraps stable functions, reduces UI churn.

**Notes:**
- Mark in-progress when starting; completed when merged/documented.
- Optimizer and tax-aware ordering depend on bracket helper completion.
- Shiny scaffold reads existing engine functions; no logic duplication.

---

### 📅 Future Strategic Planning Capabilities

Long-horizon and scenario-specific enhancements identified from real-world use cases.

#### Lifetime Horizons & Legacy Evaluation

**Problem**: 10-year simulations inadequate for full lifecycle planning. Terminal values (age 90–95) needed for:
- Legacy planning: assessing bequests to heirs (Roth conversion benefits accruing post-death)
- Tax arbitrage validation: ensuring conversion strategy works across full retirement arc
- Net asset value: reporting both gross balances and tax-adjusted net worth at terminal age

**Proposed enhancements:**
1. Extend `simulate_multi_year` default horizon to age 95 or user-specified terminal age
2. Add terminal summary metrics:
   - `gross_terminal_value`: sum of all account balances at T
   - `effective_terminal_value`: gross minus embedded tax liabilities (traditional IRA × marginal rate estimate)
   - `roth_terminal_pct`: share of terminal value in tax-free accounts
3. Legacy-aware effective rate calculation: discount future heir tax benefits back to present

**Use case**: "At age 95, $2M remains: $1.5M Roth, $500K traditional. Heirs inherit Roth tax-free; traditional faces ordinary income tax at heir's bracket. Effective legacy value = $1.5M + $500K × (1 - heir_marginal_rate)."

#### Tax Rate Arbitrage Scenarios

**Problem**: Core Roth conversion logic is arbitrage across tax rates over time. Major life events shift marginal rates but aren't currently modeled.

**Key scenarios to support:**

1. **Survivor Tax Penalty**
   - One spouse dies; filing status changes MFJ → SINGLE
   - Standard deduction halved; bracket thresholds compressed
   - IRMAA thresholds drop (e.g., MFJ $212k → SINGLE $106k tier 1)
   - Conversion window narrows; importance of early conversions rises
   - Implementation: `simulate_survivor_scenario(survivor_age, death_year, ...)`

2. **Tax Code Changes**
   - TCJA sunset (2026): brackets revert to pre-2017 levels
   - Federal rate increases/decreases from policy changes
   - Implementation: `tax_year_override` allowing custom rate schedules or bracket multipliers

3. **Jurisdiction Changes**
   - State residency change (VA → FL/TX zero income tax, or CA/NY higher tax)
   - International moves (higher foreign tax rates)
   - Implementation: `state_tax_schedule` parameter accepting custom state tax functions

4. **Income Cliff Scenarios**
   - Pension ends at age X; ordinary income drops sharply → conversion window opens
   - Social Security delay (age 62 vs 70); provisional income timing
   - Implementation: parameterize `baseline_inputs` as year-indexed list

5. **Health Event / Long-Term Care**
   - Large medical deductions (itemized spike) → conversion opportunity
   - Nursing home costs triggering high withdrawals
   - Implementation: `extraordinary_itemized_schedule` parameter

**Design approach:**
- Scenario factory functions: `create_survivor_scenario()`, `create_state_change_scenario()`
- Comparative runner: `compare_tax_regime_scenarios()` showing conversion NPV across regimes
- Visualization: multi-curve effective rate plots overlaying baseline + shock scenarios

**Outputs:**
- Conversion NPV sensitivity to rate changes
- Optimal conversion timing relative to anticipated tax regime shifts
- Break-even analysis: "conversion profitable if heir bracket > X%"

**Roadmap placement:**
- Add to **Phase 7** (Reporting/Dashboard) or new **Phase 8** (Lifecycle & Scenario Planning)
- Depends on: optimizer (Step 11), tax-aware withdrawals (Step 9), terminal metrics
- Estimated scope: 2–3 week sprint (scenario factory + tests + Rmd examples)

---
