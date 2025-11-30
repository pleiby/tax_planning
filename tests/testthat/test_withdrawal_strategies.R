context("Withdrawal strategies helpers")

source(file.path("..", "..", "R", "tax_tables.R"))
source(file.path("..", "..", "R", "scenario_engine.R"))
source(file.path("..", "..", "R", "multi_year_engine.R"))
source(file.path("..", "..", "R", "withdrawal_strategies.R"))

test_that("fixed_percentage_spend scales with balance", {
  expect_equal(fixed_percentage_spend(100000, 0.04), 4000)
})

test_that("floor_ceiling_spend returns midpoint within band", {
  x <- floor_ceiling_spend(50000, inflation_rate = 0.02, floor_pct = -0.10, ceil_pct = 0.10)
  base <- 50000 * 1.02
  lower <- base * 0.90
  upper <- base * 1.10
  expect_equal(x, (lower + upper) / 2)
})

test_that("rmd_only_withdrawal calls compute_rmd_factor", {
  amt <- rmd_only_withdrawal(500000, 73)
  expect_true(amt > 0)
})

test_that("guardrails adjustment reacts to bands", {
  adj1 <- compute_guardrails_adjustment(current_balance = 800000, start_balance = 1000000,
                                       lower_band = -0.20, upper_band = 0.20,
                                       cut_pct = 0.10, raise_pct = 0.10)
  adj2 <- compute_guardrails_adjustment(current_balance = 1200000, start_balance = 1000000,
                                       lower_band = -0.20, upper_band = 0.20,
                                       cut_pct = 0.10, raise_pct = 0.10)
  expect_equal(adj1, 0.90)
  expect_equal(adj2, 1.10)
})

test_that("naive withdrawal order sequences accounts", {
  w <- naive_withdrawal_order(target_spend = 10000,
                              taxable_balance = 6000,
                              trad_balance = 20000,
                              roth_balance = 5000,
                              rmd = 3000)
  expect_equal(w$taxable, 6000)
  expect_equal(w$trad_rmd, 3000)
  # Remaining is 10000-6000=4000; trad_extra should take up to remaining after RMD context
  expect_true(w$trad_extra >= 1000) # At least the remainder after RMD context
  # Roth fills final gap
  expect_true(w$roth >= 0)
})
