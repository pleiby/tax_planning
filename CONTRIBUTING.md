# Contributing to Tax Planning Models

## Code Organization

This project uses a modular R structure:

- **`R/*.R`**: Reusable function modules (sourced by Rmd and tests)
- **`*.Rmd`**: Narrative documents with demos and visualizations
- **`tests/testthat/*.R`**: Automated behavioral tests

## Documentation Standards

### Function Documentation

All exported functions use roxygen2-style comments:

```r
#' Brief function description
#'
#' @param param_name Description of parameter
#' @param another_param Another parameter description
#' @return Description of return value
#' @examples
#' function_name(example_input)
function_name <- function(param_name, another_param) {
  # implementation
}
```

Generate help files with:

```r
roxygen2::roxygenise()
```

### Code Style

- Use `snake_case` for function and variable names
- Prefer explicit `dplyr::` and `tibble::` namespacing in modules
- Add `utils::globalVariables()` for dplyr NSE variables to silence R CMD check notes
- Keep functions focused: one clear responsibility per function

## Testing

### Running Tests

```sh
Rscript -e 'testthat::test_dir("tests/testthat")'
```

### Writing Tests

- **Behavioral tests**: Verify monotonicity, bounds, edge cases
- **Snapshot tests**: Capture known-good numeric outputs for regression detection
- Place tests in `tests/testthat/test_*.R`
- Use descriptive test names: `test_that("NIIT applies only above threshold for MFJ", { ... })`

### Test Coverage

Before submitting changes:

1. Run all tests and ensure they pass
2. Add tests for new tax logic or edge cases
3. Update snapshots if intentional changes affect numeric outputs

## R Markdown Documents

### Structure

- **Setup chunk**: Source all required modules, set knitr options
- **Narrative sections**: Explain tax rules, assumptions, and modeling choices
- **Code chunks**: Demos, parameter definitions, sweeps, and plots
- **Avoid duplication**: Don't redefine functions already in `R/` modules

### Rendering

```sh
Rscript -e 'rmarkdown::render("roth_daf_model_2025.Rmd")'
```

## Adding Tax Years

1. Add new year's tables in `R/tax_tables.R`:

   ```r
   .get_tables_YYYY <- function() {
     list(
       standard_deduction = ...,
       niit_threshold = ...,
       ordinary_brackets = ...,
       ltcg_brackets = ...,
       va_standard_deduction = ...
     )
   }
   ```

2. Update `get_tax_tables()` to recognize the new year

3. Add test cases for new year's thresholds and brackets

4. Document sources (IRS Revenue Procedures, CMS/SSA notices) in comments

## Git Workflow

- Branch from `main` for new features or fixes
- Commit messages: Start with verb ("Add", "Fix", "Update", "Refactor", "Feature")
- Keep commits focused and atomic
- Run tests before pushing

## Questions?

Open an issue or discussion for:

- Clarifying tax rule interpretations
- Proposing new modeling features
- Reporting bugs or unexpected results
