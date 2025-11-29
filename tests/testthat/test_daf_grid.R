context("DAF grid behavior")

test_that("DAF avoided gains and incremental tax behave monotonically", {
  # Adjust path because testthat runs with wd = tests/testthat
  source(file.path("..", "..", "R", "tax_tables.R"))
  source(file.path("..", "..", "R", "scenario_engine.R"))
  source(file.path("..", "..", "R", "daf.R"))

  baseline_inputs <- list(
    wages = 0,
    pensions = 90000,
    ira_distrib = 0,
    other_income = 0,
    ltcg = 0,
    ss_benefits = 45000,
    tax_exempt_interest = 0,
    salt_paid = 15000,
    mortgage_int = 8000,
    other_itemized = 0,
    cash_charity = 5000,
    stock_charity = 0
  )

  conv_seq <- c(50000, 100000)
  daf_cash_seq <- c(0, 5000)
  daf_stock_fmv_seq <- c(0, 25000, 50000)
  daf_stock_basis <- 10000
  filing_status <- "MFJ"
  age_primary <- 70
  age_spouse <- 70
  tax_year <- 2025

  df <- run_daf_conversion_grid(
    baseline_inputs = baseline_inputs,
    conv_seq = conv_seq,
    daf_cash_seq = daf_cash_seq,
    daf_stock_fmv_seq = daf_stock_fmv_seq,
    daf_stock_basis = daf_stock_basis,
    filing_status = filing_status,
    age_primary = age_primary,
    age_spouse = age_spouse,
    tax_year = tax_year
  )

  # For fixed conversion & cash gift, avoided_fed_ltcg should not decrease as FMV increases
  monotone_check <- df %>%
    dplyr::group_by(roth_conversion, daf_cash) %>%
    dplyr::arrange(daf_stock_fmv) %>%
    dplyr::summarise(non_decreasing = all(diff(avoided_fed_ltcg) >= -1e-8), .groups = "drop")
  expect_true(all(monotone_check$non_decreasing))

  # Incremental tax vs baseline should weakly decrease (more offset) as stock FMV rises for fixed conversion
  offset_check <- df %>%
    dplyr::group_by(roth_conversion, daf_cash) %>%
    dplyr::arrange(daf_stock_fmv) %>%
    dplyr::summarise(non_increasing = all(diff(incremental_tax_vs_baseline) <= 1e-8), .groups = "drop")
  expect_true(all(offset_check$non_increasing))

  # Effective rate bounds sanity
  eff_rates <- df %>% dplyr::filter(roth_conversion > 0) %>% dplyr::pull(eff_rate_on_conversion)
  eff_rates <- eff_rates[!is.na(eff_rates)]
  expect_true(all(eff_rates >= 0))
  expect_true(all(eff_rates <= 0.7))  # generous upper bound
})
