# Core scenario engine functions extracted from Rmd for reuse in tests

# Silence NSE notes from dplyr/tidyr
utils::globalVariables(c(
  "lower_magi", "conv_at_lower", "roth_conversion", "wages", "pensions",
  "ira_distrib", "other_income", "ltcg", "ss_benefits", "tax_exempt_interest",
  "salt_paid", "mortgage_int", "other_itemized", "cash_charity", "stock_charity",
  "filing_status", "age_primary", "age_spouse", "calc", "total_tax_all", "magi",
  "irmaa_cost"
))

normalize_filing_status <- function(x) {
  x <- trimws(toupper(x))
  valid_filing_status <- c("MFJ", "SINGLE", "MFS", "HOH")
  bad <- setdiff(unique(x), valid_filing_status)
  if (length(bad)) {
    stop("Unsupported filing_status: ", paste(bad, collapse = ", "))
  }
  x
}

taxable_ss <- function(ss_benefits, other_income, filing_status) {
  if (ss_benefits <= 0) return(0)
  provisional <- other_income + 0.5 * ss_benefits
  if (filing_status == "MFJ") {
    base1 <- 32000; base2 <- 44000
  } else if (filing_status == "SINGLE") {
    base1 <- 25000; base2 <- 34000
  } else { base1 <- 0; base2 <- Inf }
  if (provisional <= base1) {
    0
  } else if (provisional <= base2) {
    min(0.5 * (provisional - base1), 0.5 * ss_benefits)
  } else {
    part1 <- 0.85 * (provisional - base2)
    part2 <- min(0.5 * ss_benefits, 0.5 * (base2 - base1))
    min(part1 + part2, 0.85 * ss_benefits)
  }
}

charitable_deduction <- function(agi, cash_gift, stock_gift) {
  ded_cash  <- min(cash_gift, 0.60 * agi)
  ded_stock <- min(stock_gift, 0.30 * agi)
  list(ded_cash = ded_cash, ded_stock = ded_stock, total = ded_cash + ded_stock)
}

va_tax <- function(va_base_income, filing_status, tax_year) {
  va_taxable <- max(0, va_base_income - va_standard_deduction_for(tax_year, filing_status))
  if (va_taxable <= 0) return(0)
  tax <- 0; remaining <- va_taxable
  tier <- min(remaining, 3000); tax <- tax + tier * 0.02; remaining <- remaining - tier; if (remaining <= 0) return(tax)

  tier <- min(remaining, 2000); tax <- tax + tier * 0.03; remaining <- remaining - tier; if (remaining <= 0) return(tax)
  tier <- min(remaining, 12000); tax <- tax + tier * 0.05; remaining <- remaining - tier; if (remaining <= 0) return(tax)
  tax + remaining * 0.0575
}

calc_senior_bonus <- function(agi, filing_status, age_primary, age_spouse) {
  n_65 <- 0L
  if (!is.na(age_primary) && age_primary >= 65) n_65 <- n_65 + 1L
  if (filing_status == "MFJ" && !is.na(age_spouse) && age_spouse >= 65) n_65 <- n_65 + 1L
  if (n_65 == 0) return(0)
  thr <- dplyr::case_match(filing_status,
                           "MFJ" ~ 150000,
                           "SINGLE" ~ 75000,
                           "MFS" ~ 75000,
                           "HOH" ~ 75000,
                           .default = Inf)
  if (agi > thr) return(0)
  6000 * n_65
}

irmaa_base_table_2025 <- function(filing_status) {
  fs <- normalize_filing_status(filing_status)
  if (fs == "MFJ") {
    return(tibble::tribble(
      ~lower_magi, ~upper_magi, ~annual_surcharge_per_person,
      -Inf, 212000, 0,
      212000, 266000, 12 * (74 + 13.70),
      266000, 334000, 12 * (185 + 35.30),
      334000, 400000, 12 * (295.90 + 57.00),
      400000, 750000, 12 * (406.90 + 78.60),
      750000, Inf, 12 * (443.90 + 85.80)
    ))
  }
  stop("IRMAA base table for filing_status ", fs, " (2025) not provided. Supply via irmaa_table param.")
}

irmaa_annual <- function(magi, filing_status, n_beneficiaries = 2, irmaa_table = NULL) {
  if (missing(magi)) return(0)
  table_to_use <- if (is.null(irmaa_table)) irmaa_base_table_2025(filing_status) else irmaa_table
  row <- table_to_use[magi > table_to_use$lower_magi & magi <= table_to_use$upper_magi,]
  if (nrow(row) == 0) return(0)
  n_beneficiaries * row$annual_surcharge_per_person
}

compute_irmaa_cliffs <- function(baseline_magi, max_conversion, irmaa_table = NULL, filing_status = "MFJ") {
  if (is.null(irmaa_table)) {
    irmaa_table <- irmaa_base_table_2025(filing_status)
  }
  irmaa_table %>%
    dplyr::filter(lower_magi > baseline_magi) %>%
    dplyr::mutate(conv_at_lower = lower_magi - baseline_magi) %>%
    dplyr::filter(conv_at_lower > 0, conv_at_lower <= max_conversion) %>%
    dplyr::mutate(conv_k = conv_at_lower / 1000)
}

# Project IRMAA tables forward by inflation
# base_table: tibble with lower_magi, upper_magi, annual_surcharge_per_person
# years: integer number of years to project
# annual_inflation: e.g., 0.03 for 3%
irmaa_project_table <- function(base_table, years = 2, annual_inflation = 0.03) {
  if (years <= 0 || annual_inflation < 0) return(base_table)
  factor <- (1 + annual_inflation) ^ years
  base_table %>%
    dplyr::mutate(
      lower_magi = dplyr::if_else(is.infinite(lower_magi), lower_magi, lower_magi * factor),
      upper_magi = dplyr::if_else(is.infinite(upper_magi), upper_magi, upper_magi * factor)
    )
}

niit_tax <- function(magi, investment_income, filing_status, tax_year) {
  thr <- niit_threshold_for(tax_year, filing_status)
  if (magi <= thr || investment_income <= 0) return(0)
  0.038 * min(investment_income, magi - thr)
}

scenario_tax <- function(
  wages, pensions, ira_distrib, roth_conversion,
  other_income, ltcg, ss_benefits,
  tax_exempt_interest,
  salt_paid, mortgage_int, other_itemized,
  cash_charity, stock_charity,
  filing_status, age_primary, age_spouse,
  tax_year
) {
  non_ss_income <- wages + pensions + ira_distrib + roth_conversion + other_income + ltcg
  ss_taxable <- taxable_ss(ss_benefits, non_ss_income, filing_status)
  agi <- non_ss_income + ss_taxable
  senior_bonus <- calc_senior_bonus(agi, filing_status, age_primary, age_spouse)
  charity <- charitable_deduction(agi, cash_charity, stock_charity)
  itemized_pre_bonus <- salt_paid + mortgage_int + other_itemized + charity$total
  std_ded <- standard_deduction(tax_year, filing_status, age_primary, age_spouse)
  if (itemized_pre_bonus > std_ded) { deduction_type <- "Itemized"; deduction_used <- itemized_pre_bonus } else { deduction_type <- "Standard"; deduction_used <- std_ded }
  deduction_used <- deduction_used + senior_bonus
  taxable_income <- max(0, agi - deduction_used)
  taxable_ordinary <- max(0, taxable_income - ltcg)
  fed_ordinary_tax <- federal_ordinary_tax(tax_year, taxable_ordinary, filing_status)
  fed_ltcg_tax     <- ltcg_tax(tax_year, taxable_income, ltcg, filing_status)
  fed_income_tax   <- fed_ordinary_tax + fed_ltcg_tax
  magi_irmaa <- agi + tax_exempt_interest
  foreign_income_exclusions = 0
  magi_niit <- agi + foreign_income_exclusions
  fed_niit_tax <- niit_tax(magi_niit, ltcg, filing_status, tax_year)
  va_base_income <- agi - ss_taxable
  va_income_tax <- va_tax(va_base_income, filing_status, tax_year)
  irmaa_cost <- irmaa_annual(magi_irmaa, filing_status, n_beneficiaries = 2)
  total_tax_all <- fed_income_tax + fed_niit_tax + va_income_tax + irmaa_cost
  tibble::tibble(
    agi = agi,
    magi = magi_irmaa,
    ss_taxable = ss_taxable,
    deduction_type = deduction_type,
    deduction_used = deduction_used,
    taxable_income = taxable_income,
    fed_income_tax = fed_income_tax,
    niit = fed_niit_tax,
    va_income_tax = va_income_tax,
    irmaa_cost = irmaa_cost,
    total_tax_all = total_tax_all,
    roth_conversion = roth_conversion,
    charity_ded_total = charity$total
  )
}

# Sweep over conversion amounts and compute IRMAA cliffs
run_conversion_sweep <- function(baseline_inputs,
                                 conv_seq,
                                 filing_status,
                                 age_primary,
                                 age_spouse,
                                 tax_year) {
  grid <- tibble::tibble(
    roth_conversion = conv_seq
  ) %>%
    dplyr::mutate(
      wages               = baseline_inputs$wages,
      pensions            = baseline_inputs$pensions,
      ira_distrib         = baseline_inputs$ira_distrib,
      other_income        = baseline_inputs$other_income,
      tax_exempt_interest = baseline_inputs$tax_exempt_interest,
      ltcg                = baseline_inputs$ltcg,
      ss_benefits         = baseline_inputs$ss_benefits,
      salt_paid           = baseline_inputs$salt_paid,
      mortgage_int        = baseline_inputs$mortgage_int,
      other_itemized      = baseline_inputs$other_itemized,
      cash_charity        = baseline_inputs$cash_charity,
      stock_charity       = baseline_inputs$stock_charity,
      filing_status       = filing_status,
      age_primary         = age_primary,
      age_spouse          = age_spouse
    )

  sweep_results <- grid %>%
    dplyr::rowwise() %>%
    dplyr::mutate(
      calc = list(
        scenario_tax(
          wages, pensions, ira_distrib, roth_conversion,
          other_income, ltcg, ss_benefits,
          tax_exempt_interest,
          salt_paid, mortgage_int, other_itemized,
          cash_charity, stock_charity,
          filing_status, age_primary, age_spouse, tax_year
        )
      )
    ) %>%
    dplyr::ungroup() %>%
    dplyr::select(calc) %>%
    tidyr::unnest(calc)

  baseline_row <- sweep_results %>%
    dplyr::filter(roth_conversion == 0) %>%
    dplyr::slice(1)

  baseline_total_tax <- baseline_row$total_tax_all
  baseline_magi      <- baseline_row$magi

  sweep_results <- sweep_results %>%
    dplyr::mutate(
      incremental_tax_vs_baseline = total_tax_all - baseline_total_tax,
      eff_rate_on_conversion = dplyr::if_else(
        roth_conversion > 0,
        incremental_tax_vs_baseline / roth_conversion,
        NA_real_
      ),
      eff_inc_tax_rate_on_conversion = dplyr::if_else(
        roth_conversion > 0,
        (incremental_tax_vs_baseline - irmaa_cost) / roth_conversion,
        NA_real_
      )
    )

  max_conv <- max(sweep_results$roth_conversion, na.rm = TRUE)
  irmaa_cliffs <- compute_irmaa_cliffs(
    baseline_magi = baseline_magi,
    max_conversion = max_conv
  )

  list(
    results      = sweep_results,
    baseline_row = baseline_row,
    irmaa_cliffs = irmaa_cliffs
  )
}
