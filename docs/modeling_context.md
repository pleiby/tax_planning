#### 📘 Modeling Context — Roth Conversion + DAF Planning

**Goal**  
Build a flexible tax modeling engine to analyze Roth conversions, charitable gifting (DAF), and IRMAA impacts — including marginal effective tax rates and IRMAA cliffs — for single-year and multi-year planning.

---

### 🔑 Scope of Tax Modeling

|Component|Status|
|---|---|
|Federal ordinary tax|Implemented (2025 brackets)|
|LTCG tax|Correct stacking logic in place|
|NIIT|Implemented with correct MAGI definition|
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

|Task|Priority|
|---|---|
|Parameterize engine by tax year (2024, 2025+)|High|
|Add realistic RMD modeling|Medium|
|Add multiyear IRA depletion + Roth growth|Medium|
|Add DAF gifting sweep|High|
|Allow tax-exempt interest toggle (IRMAA sensitivity)|High|
|Build Shiny/UI dashboard|Optional|
|Confirm IRMAA thresholds & numbers against official CMS docs|Required|

---

### 🧮 Implementation Review (2025-11-29)

#### What’s Implemented

- Federal ordinary tax via 2025 bracket tables (`federal_brackets_2025`) and `progressive_tax` integrated in scenario engine.
- Long-term capital gains stacking logic (`ltcg_tax_2025`).
- NIIT calculation with filing-status thresholds (`niit_2025`).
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

1. Abstract tax-year tables (`R/tax_tables.R` + `get_tax_tables(year)`).
2. Generalize deduction/bracket functions to accept `tax_year`.
3. Replace IRMAA tables with CMS Part B & D surcharges (MFJ + SINGLE) + projection helper.
4. Implement DAF gift sweep: `run_daf_conversion_grid()` with heatmap/contour plotting.
5. Add RMD + multiyear engine (Uniform Lifetime Table + balance evolution).
6. Vectorize tax-exempt interest to show IRMAA threshold movement.
7. Refine senior bonus phase-out (progressive reduction model).
8. Move tests to structured `testthat` harness; CI-ready.
9. Encode OBBB SALT cap & phase-down logic.
10. Add roxygen docs for all exported functions; optional pkgdown site.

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
