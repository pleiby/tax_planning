# Tax Planning — Roth Conversion + DAF (2024/2025)

## Overview

- Single-year tax modeling for Roth conversions, DAF gifting, IRMAA, NIIT, and Virginia tax.
- Parameterized by tax year via `R/tax_tables.R` (currently 2024 and 2025 tables).
- Core analysis lives in `roth_daf_model_2025.Rmd` with plots and sweeps.
- Functions are modularized in `R/` and sourced by the Rmd and tests.

## What’s New

- Year-aware tax tables (`R/tax_tables.R`) with helpers:
  - `standard_deduction(tax_year, filing_status, age_primary, age_spouse)`
  - `federal_ordinary_tax(tax_year, ordinary_income, filing_status)`
  - `ltcg_tax(tax_year, total_taxable_income, ltcg_amt, filing_status)`
  - `niit_threshold_for(tax_year, filing_status)`
  - `va_standard_deduction_for(tax_year, filing_status)`
- Rmd refactor to pass `tax_year` through the scenario engine and sweeps.
 - 2024 tables upgraded to IRS Rev. Proc. 2023-34 authoritative bracket + LTCG thresholds; VA standard deduction updated (validation vs commercial software planned).

## Run Tests

- Requires `testthat` (auto-installed in the command below).
- Command:

```sh
Rscript -e 'if (!requireNamespace("testthat", quietly=TRUE)) install.packages("testthat"); testthat::test_dir("tests/testthat")'
```

- Tests include:
  - NIIT threshold application (MFJ, 2025)
  - Standard deduction monotonicity with age 65+
  - Ordinary tax monotonicity
  - Basic LTCG stacking non-negativity
  - Simple snapshot sanity for baseline-like scenario

## Knit the R Markdown

- Generates `roth_daf_model_2025.html`:

```sh
Rscript -e 'rmarkdown::render("roth_daf_model_2025.Rmd")'
```

## Code Organization

- `R/tax_tables.R`: Year-parameterized tables and helpers (standard deduction, federal ordinary/LTCG tax, NIIT thresholds, VA deduction).
- `R/scenario_engine.R`: Core tax engine (`scenario_tax`), IRMAA helpers, NIIT/VA computations, and `run_conversion_sweep`.
- `R/daf.R`: Donor-Advised Fund modeling (`run_daf_conversion_grid`) and `plot_daf_offset_heatmap` with avoided embedded gains logic.
- `R/multi_year_engine.R`: Multi-year simulation with RMD modeling (`compute_rmd_factor`, `simulate_multi_year`); tracks IRA depletion, Roth growth, and conversion strategies over time.
- `roth_daf_model_2025.Rmd`: Narrative + demos; sources modules and runs sweeps/plots.
- `tests/testthat/*`: Behavior tests and snapshot sanity (35 tests including multi-year validation).
- `docs/modeling_context.md`: Modeling scope, assumptions, and roadmap.

All R module functions include roxygen2-style documentation. To generate `.Rd` help files for package use:

```r
roxygen2::roxygenise()
```

## Roadmap

### ✅ Completed

- Year-parameterized tax tables (2024, 2025)
- DAF sweep grid with visualization (heatmap)
- Multi-year IRA depletion + Roth growth with RMDs
- Comprehensive test suite (35 tests passing)
- IRMAA base table API with projection helper (MFJ)

### 🔄 In Progress

- Add 2026+ tax brackets (known) with inflation projection for future years
- IRA differential growth assumptions per asset mix
- Strategy optimizer (minimize cumulative tax or IRMAA exposure)
- Export CSV for commercial software validation

### 📋 Planned

- Verify IRMAA tables from CMS/SSA and add SINGLE/MFS/HoH support
- Tax-exempt interest sensitivity analysis
- Optional Shiny dashboard
