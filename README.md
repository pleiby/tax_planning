# Tax Planning — Roth Conversion + DAF (2024/2025)

## ⚠️ DISCLAIMER

**NOT FINANCIAL, TAX, OR INVESTMENT ADVICE**: This software is provided for educational and research purposes only. The authors are not certified public accountants (CPAs), certified financial planners (CFPs), tax professionals, or investment advisors. This tool does not constitute professional financial, tax, legal, or investment advice.

**No Warranty**: This software is provided "as is" without warranty of any kind, express or implied. Tax laws are complex, subject to change, and may not be accurately reflected in this model. The authors assume no liability for any errors, omissions, or consequences arising from the use of this software.

**Consult Professionals**: Before making any financial, tax, or investment decisions, consult with qualified professionals (CPA, CFP, tax attorney, etc.) who can evaluate your specific circumstances.

**Use at Your Own Risk**: By using this software, you acknowledge that you are solely responsible for any decisions made based on its output.

---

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

## Development Workflow

### Package Development Operations

When modifying R code in `R/`, use these `devtools` operations to keep the package in sync:

```r
# 1. Regenerate documentation and NAMESPACE after changing function signatures or roxygen comments
devtools::document()

# 2. Run test suite to catch regressions (192 tests)
devtools::test()

# 3. Install updated package locally so Rmd scripts see changes
devtools::install()
```

**Typical workflow after editing code:**
```r
devtools::document()  # Update docs
devtools::test()      # Verify no breakage
devtools::install()   # Make changes available to analysis scripts
```

### Run Tests

- Requires `testthat` (auto-installed in the command below).
- Command (standalone):

```sh
Rscript -e 'if (!requireNamespace("testthat", quietly=TRUE)) install.packages("testthat"); testthat::test_dir("tests/testthat")'
```

- Or use devtools:

```r
devtools::test()
```

- Tests include:
  - NIIT threshold application (MFJ, 2025)
  - Standard deduction monotonicity with age 65+
  - Ordinary tax monotonicity
  - Basic LTCG stacking non-negativity
  - Simple snapshot sanity for baseline-like scenario
  - Multi-year engine behavior and withdrawal strategies
  - DAF grid computations
  - Asset mix-based growth rates
  - Tax table metadata validation

### Knit the R Markdown

- Generates `roth_daf_model_2025.html`:

```sh
Rscript -e 'rmarkdown::render("roth_daf_model_2025.Rmd")'
```

**Note:** After changing package functions, run `devtools::install()` first so the Rmd sees the updated code.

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

## Data Integrity & Provenance

To minimize risk of source/data mismatches in tax modeling:

- **Metadata per Year**: Each tax table list now includes `metadata` (year, `source_url`, `publication_date`, `source_type`, `provisional`, `notes`). Access with `tax_table_metadata(year)`. 2024 is authoritative; 2025 & 2026 currently provisional.
- **Provisional Opt-In**: `get_tax_tables(year, use_provisional = FALSE)` falls back to inflation-projected authoritative data (2024 base) if a year is provisional, ensuring reproducible runs without silently adopting provisional values.
- **Uniform Inflation Projection**: Future years (>2026) inflate from 2026 (if provisional enabled) or 2024 (if disabled) using a documented uniform rate (default 2.8%). Projection metadata annotates `projected_from`, `inflation_rate`, and `projection_method`.
- **Structural Validation Tests**: Bracket monotonicity, non-overlap, and metadata presence enforced in `test_tax_table_metadata.R`.
- **Cross-Year Inflation Sanity**: `test_inflation_sanity.R` confirms projected standard deduction and first bracket edges match expected inflation (±1 rounding tolerance) and NIIT thresholds remain flat.
- **Staleness Guard**: `test_provisional_staleness.R` fails if provisional data exceeds a configurable age threshold (currently 450 days) without authoritative replacement.
- **Fallback Safety**: If provisional disabled and no authoritative year exists, inflation projection ensures continuity rather than silent NA or error.
- **Next Hardening Steps**: Planned ingestion script (parse IRS Rev. Proc PDF / structured tables) and tighter staleness threshold once annual update workflow is routine.

Recommended practice: Run full test suite before relying on provisional-year planning outputs and include metadata snapshot with external deliverables.
