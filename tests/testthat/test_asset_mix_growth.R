context("Asset mix based growth overrides")

source(file.path("..", "..", "R", "tax_tables.R"))
source(file.path("..", "..", "R", "scenario_engine.R"))
source(file.path("..", "..", "R", "multi_year_engine.R"))

baseline_inputs <- list(
  wages = 0,
  pensions = 30000,
  ira_distrib = 0,
  other_income = 0,
  ltcg = 0,
  ss_benefits = 40000,
  tax_exempt_interest = 0,
  salt_paid = 10000,
  mortgage_int = 0,
  other_itemized = 0,
  cash_charity = 2000,
  stock_charity = 0
)

test_that("Applied growth matches weighted expected returns", {
  asset_returns <- c(stocks = 0.08, bonds = 0.03, cash = 0.01)
  trad_mix <- c(stocks = 0.60, bonds = 0.30, cash = 0.10)
  roth_mix <- c(stocks = 0.80, bonds = 0.15, cash = 0.05)
  sim <- simulate_multi_year(
    baseline_inputs = baseline_inputs,
    years = 1,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 500000,
    roth_start = 100000,
    conversion_schedule = c(0),
    growth_trad = 0.05,
    growth_roth = 0.06,
    asset_expected_returns = asset_returns,
    trad_asset_mix = trad_mix,
    roth_asset_mix = roth_mix,
    inflation_rate = NULL,
    fee_rate = NULL
  )
  expected_trad <- sum(trad_mix * asset_returns[names(trad_mix)])
  expected_roth <- sum(roth_mix * asset_returns[names(roth_mix)])
  expect_equal(sim$growth_trad_applied[1], expected_trad)
  expect_equal(sim$growth_roth_applied[1], expected_roth)
  expect_true(sim$growth_trad_applied[1] != 0.05)
  expect_true(sim$growth_roth_applied[1] != 0.06)
})

test_that("Inflation and fee adjustments reduce growth", {
  asset_returns <- c(stocks = 0.08, bonds = 0.04)
  trad_mix <- c(stocks = 0.50, bonds = 0.50)
  roth_mix <- trad_mix
  sim <- simulate_multi_year(
    baseline_inputs = baseline_inputs,
    years = 1,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 100000,
    roth_start = 50000,
    conversion_schedule = c(0),
    asset_expected_returns = asset_returns,
    trad_asset_mix = trad_mix,
    roth_asset_mix = roth_mix,
    inflation_rate = 0.02,
    fee_rate = 0.005
  )
  raw <- sum(trad_mix * asset_returns[names(trad_mix)])
  adjusted <- raw - 0.02 - 0.005
  expect_equal(sim$growth_trad_applied[1], adjusted)
  expect_equal(sim$growth_roth_applied[1], adjusted)
})
