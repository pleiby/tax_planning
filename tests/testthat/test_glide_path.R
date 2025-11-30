context("Glide path mixes adjust applied growth")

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

test_that("Year-indexed mixes change growth over time", {
  asset_returns <- c(stocks = 0.08, bonds = 0.03, cash = 0.01)
  trad_schedule <- list(
    c(stocks = 0.60, bonds = 0.30, cash = 0.10),
    c(stocks = 0.50, bonds = 0.40, cash = 0.10),
    c(stocks = 0.45, bonds = 0.45, cash = 0.10)
  )
  roth_schedule <- trad_schedule
  sim <- simulate_multi_year(
    baseline_inputs = baseline_inputs,
    years = 3,
    start_year = 2025,
    filing_status = "MFJ",
    age_primary = 72,
    age_spouse = 70,
    trad_ira_start = 300000,
    roth_start = 50000,
    conversion_schedule = c(0,0,0),
    asset_expected_returns = asset_returns,
    trad_mix_schedule = trad_schedule,
    roth_mix_schedule = roth_schedule
  )
  # Applied growth should differ across years due to schedule
  expect_false(sim$growth_trad_applied[1] == sim$growth_trad_applied[2])
  expect_false(sim$growth_trad_applied[2] == sim$growth_trad_applied[3])
  expect_false(sim$growth_roth_applied[1] == sim$growth_roth_applied[2])
})
