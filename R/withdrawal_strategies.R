#' Withdrawal Strategy Helpers
#'
#' Provides simple, well-commented withdrawal strategy functions to generate
#' annual spending plans and account-specific withdrawals. These helpers are
#' designed to be composed with the tax engine and portfolio evolution while
#' keeping responsibilities separated.
#'
#' Notes on planning logic:
#' - Fixed-percentage spending (e.g., "4% rule") scales with portfolio size.
#' - Guardrails (Guyton-Klinger) only adjust spending when portfolio deviates
#'   beyond bands, aiming to reduce sequence-of-returns risk.
#' - Floor/Ceiling enforces inflation-adjusted bounds for spending stability.
#' - RMD-only strategy uses statutory required distributions as a baseline.
#' - Tax-aware ordering (future) will choose account withdrawal order to manage
#'   marginal tax and IRMAA cliffs.
#'
#' None of these functions constitute financial advice; they are educational
#' modeling tools with simplified logic.
#'
#' @param total_balance Start-of-year combined balance across accounts
#' @param rate Fixed percentage (e.g., 0.04 for 4%)
#' @return Planned withdrawal amount for the year
#' @export
fixed_percentage_spend <- function(total_balance, rate = 0.04) {
  # Spending scales with portfolio size; simple and transparent.
  if (is.na(total_balance) || total_balance < 0) stop("Invalid total_balance")
  if (rate < 0) stop("rate must be non-negative")
  total_balance * rate
}

#' Floor/Ceiling spending rule
#' @description Maintains spending within inflation-adjusted bounds.
#' @param last_spend Prior-year spending amount
#' @param inflation_rate Annual inflation (e.g., 0.02)
#' @param floor_pct Lower bound as % change vs inflation-adjusted last spend (e.g., -0.03)
#' @param ceil_pct Upper bound as % change (e.g., +0.05)
#' @return Target spend for the year subject to bounds
#' @export
floor_ceiling_spend <- function(last_spend, inflation_rate = 0.02,
                                floor_pct = -0.03, ceil_pct = 0.05) {
  if (last_spend < 0) stop("last_spend must be non-negative")
  base <- last_spend * (1 + inflation_rate)
  lower <- base * (1 + floor_pct)
  upper <- base * (1 + ceil_pct)
  # For now return mid-point within band; later can integrate signals.
  (lower + upper) / 2
}

#' RMD-only baseline withdrawal
#' @description Uses computed RMD as the withdrawal amount; ignores discretionary spending.
#' @param trad_ira_balance Prior-year end traditional IRA balance
#' @param age Age of account owner
#' @return RMD amount
#' @export
rmd_only_withdrawal <- function(trad_ira_balance, age) {
  if (trad_ira_balance <= 0) return(0)
  factor <- compute_rmd_factor(age = age)
  trad_ira_balance / factor
}

#' Guardrails adjustment signal
#' @description Produces a simple adjustment factor based on portfolio drawdown vs threshold bands.
#' @param current_balance Current total balance
#' @param start_balance Starting (reference) balance
#' @param lower_band Drawdown fraction triggering cut (e.g., -0.20)
#' @param upper_band Growth fraction triggering raise (e.g., +0.20)
#' @param cut_pct Reduce spend by this fraction when below lower_band (e.g., 0.10)
#' @param raise_pct Increase spend by this fraction when above upper_band (e.g., 0.10)
#' @return Multiplicative adjustment (e.g., 0.9, 1.0, 1.1)
#' @export
compute_guardrails_adjustment <- function(current_balance, start_balance,
                                          lower_band = -0.20, upper_band = 0.20,
                                          cut_pct = 0.10, raise_pct = 0.10) {
  if (start_balance <= 0) return(1.0)
  change <- (current_balance - start_balance) / start_balance
  if (change <= lower_band) return(1 - cut_pct)
  if (change >= upper_band) return(1 + raise_pct)
  1.0
}

#' Simple tax-agnostic ordering of withdrawals
#' @description Placeholder function: withdraw from taxable first, then trad IRA (up to RMD), then Roth.
#' Real implementation will optimize marginal tax/IRMAA exposure.
#' @param target_spend After-tax target spending amount
#' @param taxable_balance Current taxable account balance
#' @param trad_balance Current traditional IRA balance
#' @param roth_balance Current Roth IRA balance
#' @param rmd Amount of RMD for the year (if applicable)
#' @return List of withdrawals per account
#' @export
naive_withdrawal_order <- function(target_spend,
                                   taxable_balance,
                                   trad_balance,
                                   roth_balance,
                                   rmd = 0) {
  # Withdraw taxable first (may generate realized gains; tax not modeled here).
  take_taxable <- min(target_spend, max(0, taxable_balance))
  remaining <- target_spend - take_taxable
  # Next, RMD from traditional (already required); then additional trad up to remaining.
  take_trad_rmd <- min(rmd, max(0, trad_balance))
  trad_after_rmd <- trad_balance - take_trad_rmd
  take_trad_extra <- min(max(0, remaining - 0), max(0, trad_after_rmd))
  remaining2 <- remaining - take_trad_extra
  # Finally, tap Roth for residual.
  take_roth <- min(max(0, remaining2), max(0, roth_balance))
  list(taxable = take_taxable,
       trad_rmd = take_trad_rmd,
       trad_extra = take_trad_extra,
       roth = take_roth)
}
