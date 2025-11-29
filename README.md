# Tax Planning — Roth Conversion + DAF (2024/2025)

## Overview

- Single-year tax modeling for Roth conversions, DAF gifting, IRMAA, NIIT, and Virginia tax.
- Parameterized by tax year via `R/tax_tables.R` (currently 2024 and 2025 tables).
- Core analysis lives in `roth_daf_model_2025.Rmd` with plots and sweeps.

## What’s New

- Year-aware tax tables (`R/tax_tables.R`) with helpers:
  - `standard_deduction(tax_year, filing_status, age_primary, age_spouse)`
  - `federal_ordinary_tax(tax_year, ordinary_income, filing_status)`
  - `ltcg_tax(tax_year, total_taxable_income, ltcg_amt, filing_status)`
  - `niit_threshold_for(tax_year, filing_status)`
  - `va_standard_deduction_for(tax_year, filing_status)`
- Rmd refactor to pass `tax_year` through the scenario engine and sweeps.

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

## Files of Interest

- `R/tax_tables.R` — tax tables + helpers (year-parameterized)
- `roth_daf_model_2025.Rmd` — scenarios, sweeps, plots
- `tests/testthat/*` — tests and snapshot sanity
- `docs/modeling_context.md` — modeling scope, assumptions, and roadmap

## Roadmap

- Add DAF sweep grid `run_daf_conversion_grid()` + visualization (heatmap/contours).
- Verify IRMAA tables from CMS/SSA and add SINGLE support.
- Multi-year IRA depletion + Roth growth with RMDs.
- Optional Shiny dashboard.
