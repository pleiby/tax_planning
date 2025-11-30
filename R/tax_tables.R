# Tax tables and parameterized helpers for multi-year support
# Provides: get_tax_tables(year), and thin wrappers to compute
# standard deduction, NIIT thresholds, ordinary/LTCG brackets-driven taxes.

# Normalize filing status to internal codes
normalize_filing_status <- function(x) {
  x <- trimws(toupper(x))
  valid <- c("MFJ", "SINGLE", "MFS", "HOH")
  bad <- setdiff(unique(x), valid)
  if (length(bad)) stop("Unsupported filing_status in normalize_filing_status: ", paste(bad, collapse = ", "))
  x
}

# --- Tax table repository ----------------------------------------------------
# Extend these with authoritative sources as you add years.

.get_tables_2026 <- function() {
  # 2026 tax year — PROVISIONAL (Newsroom IR-2025-103, Oct 9 2025)
  # Source URL: https://www.irs.gov/newsroom/irs-releases-tax-inflation-adjustments-for-tax-year-2026-including-amendments-from-the-one-big-beautiful-bill
  # Standard deduction: MFJ 32,200; SINGLE/MFS 16,100; HOH 24,150
  # Add'l over 65: MFJ each 1,650; SINGLE/HOH/MFS 2,050
  # Marginal thresholds (top remains 37% > 768,700 MFJ / > 640,600 SINGLE):
  # MFJ: 10% 0–24,800; 12% >24,800–100,800; 22% >100,800–211,400; 24% >211,400–403,550; 32% >403,550–512,450; 35% >512,450–768,700; 37% >768,700
  # SINGLE: 10% 0–12,400; 12% >12,400–50,400; 22% >50,400–105,700; 24% >105,700–201,775; 32% >201,775–256,225; 35% >256,225–640,600; 37% >640,600
  # Converted to inclusive lower/upper bounds (progressive_tax expects +1 offset logic):
  list(
    metadata = list(
      tax_year = 2026,
      source_url = "https://www.irs.gov/newsroom/irs-releases-tax-inflation-adjustments-for-tax-year-2026-including-amendments-from-the-one-big-beautiful-bill",
      publication_date = as.Date("2025-10-09"),
      source_type = "newsroom",
      provisional = TRUE,
      notes = "Await formal Revenue Procedure; thresholds based on IR-2025-103 wording."
    ),
    standard_deduction = list(
      base = list(MFJ = 32200, SINGLE = 16100, MFS = 16100, HOH = 24150),
      add65 = list(MFJ = 1650, SINGLE = 2050, MFS = 1650, HOH = 2050)
    ),
    niit_threshold = list(MFJ = 250000, SINGLE = 200000, MFS = 125000, HOH = 200000), # Statutory flat
    ordinary_brackets = list(
      MFJ = data.frame(
        lower = c(0,      24801, 100801, 211401, 403551, 512451, 768701),
        upper = c(24800, 100800, 211400, 403550, 512450, 768700, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      ),
      SINGLE = data.frame(
        lower = c(0,     12401,  50401, 105701, 201776, 256226, 640601),
        upper = c(12400, 50400, 105700, 201775, 256225, 640600, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      )
    ),
    # LTCG thresholds for 2026 not explicitly in excerpt; keep provisional inflation from 2025 as placeholder
    ltcg_brackets = {
      lt_2025 <- .get_tables_2025()$ltcg_brackets
      inflate_brackets <- function(df) {
        # Simple approximate inflation using ratio of MFJ first ordinary bracket upper between 2025->2026
        infl <- (24800)/(23850) # approx 4.0% including OBBB adjustments
        df$lower <- round(df$lower * infl)
        df$upper <- ifelse(is.finite(df$upper), round(df$upper * infl), Inf)
        df
      }
      list(
        MFJ = inflate_brackets(lt_2025$MFJ),
        SINGLE = inflate_brackets(lt_2025$SINGLE)
      )
    },
    va_standard_deduction = list(MFJ = 18000, SINGLE = 9000) # Placeholder; confirm against VA release
  )
}

.get_tables_2025 <- function() {
  list(
    metadata = list(
      tax_year = 2025,
      source_url = "(OBBB) Internal adjustments – awaiting Rev Proc (example)",
      publication_date = as.Date("2024-11-15"),
      source_type = "internal_compiled",
      provisional = TRUE,
      notes = "2025 values include OBBB adjustments per IRS newsroom; replace with Rev. Proc when published."
    ),
    standard_deduction = list(
      base = list(MFJ = 31500, SINGLE = 15750, MFS = 15750, HOH = 23625),
      add65 = list(MFJ = 1600, SINGLE = 2000, MFS = 1600, HOH = 2000)
    ),
    niit_threshold = list(MFJ = 250000, SINGLE = 200000, MFS = 125000, HOH = 200000),
    ordinary_brackets = list(
      MFJ = data.frame(
        lower = c(0,     23851,  96951, 206701, 394601, 501051, 751601),
        upper = c(23850, 96950, 206700, 394600, 501050, 751600, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      ),
      SINGLE = data.frame(
        lower = c(0,     11926,  48476, 103351, 197301, 250526, 626351),
        upper = c(11925, 48475, 103350, 197300, 250525, 626350, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      )
    ),
    ltcg_brackets = list(
      MFJ = data.frame(
        lower = c(0, 96701, 600051),
        upper = c(96700, 600050, Inf),
        rate  = c(0.00, 0.15, 0.20)
      ),
      SINGLE = data.frame(
        lower = c(0, 48351, 533401),
        upper = c(48350, 533400, Inf),
        rate  = c(0.00, 0.15, 0.20)
      )
    ),
    va_standard_deduction = list(MFJ = 17500, SINGLE = 8750)
  )
}

.get_tables_2024 <- function() {
  # 2024 tax year (IRS Rev. Proc. 2023-34) – authoritative bracket thresholds
  # Standard deduction: MFJ 29,200; Single/MFS 14,600; HOH 21,900
  # Additional over 65: MFJ each 1,550; Single/HoH/MFS 1,950
  # Ordinary income brackets (lower bounds) reflect published ranges.
  # LTCG brackets: MFJ 0% up to 94,050; 15% up to 583,750; SINGLE 0% up to 47,025; 15% up to 518,900.
  # https://www.irs.gov/filing/federal-income-tax-rates-and-brackets
  list(
    metadata = list(
      tax_year = 2024,
      source_url = "https://www.irs.gov/filing/federal-income-tax-rates-and-brackets",
      publication_date = as.Date("2023-11-09"),
      source_type = "rev_proc",
      provisional = FALSE,
      notes = "Authoritative Rev. Proc. 2023-34 thresholds."
    ),
    standard_deduction = list(
      base = list(MFJ = 29200, SINGLE = 14600, MFS = 14600, HOH = 21900),
      add65 = list(MFJ = 1550, SINGLE = 1950, MFS = 1550, HOH = 1950)
    ),
    niit_threshold = list(MFJ = 250000, SINGLE = 200000, MFS = 125000, HOH = 200000),
    ordinary_brackets = list(
      MFJ = data.frame(
        lower = c(0, 22001, 94301, 201051, 383901, 487451, 731201),
        upper = c(22000, 94300, 201050, 383900, 487450, 731200, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      ),
      SINGLE = data.frame(
        lower = c(0, 11601, 47151, 100526, 191951, 243726, 609351),
        upper = c(11600, 47150, 100525, 191950, 243725, 609350, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      )
    ),
    ltcg_brackets = list(
      MFJ = data.frame(
        lower = c(0, 94051, 583751),
        upper = c(94050, 583750, Inf),
        rate  = c(0.00, 0.15, 0.20)
      ),
      SINGLE = data.frame(
        lower = c(0, 47026, 518901),
        upper = c(47025, 518900, Inf),
        rate  = c(0.00, 0.15, 0.20)
      )
    ),
    va_standard_deduction = list(MFJ = 17000, SINGLE = 8500) # Increased VA standard deduction
  )
}

#' Inflate tax table values by a uniform rate
#' 
#' @param base_tables Tax table list from a known year
#' @param inflation_rate Annual inflation rate (e.g., 0.028 for 2.8%)
#' @param years_forward Number of years to project forward
#' @return Inflated tax table list
inflate_tax_tables <- function(base_tables, inflation_rate, years_forward) {
  factor <- (1 + inflation_rate) ^ years_forward
  
  # Helper to inflate bracket boundaries (round to nearest dollar)
  inflate_brackets <- function(df) {
    df$lower <- round(df$lower * factor)
    df$upper <- ifelse(is.finite(df$upper), round(df$upper * factor), Inf)
    df
  }
  
  # Helper to inflate scalar values
  inflate_list <- function(lst) {
    lapply(lst, function(x) if (is.numeric(x)) round(x * factor) else x)
  }
  
  list(
    metadata = modifyList(base_tables$metadata, list(
      projected_from = base_tables$metadata$tax_year,
      tax_year = base_tables$metadata$tax_year + years_forward,
      provisional = TRUE,
      projection_method = "uniform_inflation",
      inflation_rate = inflation_rate,
      notes = paste0("Inflated from ", base_tables$metadata$tax_year, " using rate ", inflation_rate)
    )),
    standard_deduction = list(
      base = inflate_list(base_tables$standard_deduction$base),
      add65 = inflate_list(base_tables$standard_deduction$add65)
    ),
    niit_threshold = base_tables$niit_threshold, # NIIT thresholds are NOT inflation-adjusted by statute
    ordinary_brackets = lapply(base_tables$ordinary_brackets, inflate_brackets),
    ltcg_brackets = lapply(base_tables$ltcg_brackets, inflate_brackets),
    va_standard_deduction = inflate_list(base_tables$va_standard_deduction)
  )
}

#' Retrieve tax tables for a given year
#'
#' Returns the full set of tax parameters for `tax_year`, including
#' standard deductions, ordinary and LTCG brackets, NIIT thresholds,
#' and Virginia standard deduction. For provisional years (2025/2026),
#' set `use_provisional = FALSE` to fall back to inflation-projected
#' authoritative 2024 tables. Years beyond 2026 are projected by uniform
#' inflation from the chosen base.
#'
#' @param tax_year Integer tax year (>= 2024)
#' @param default_inflation_rate Annual inflation rate for projections (default 0.028)
#' @param use_provisional Logical; if FALSE, uses inflation from authoritative base
#' @return A list containing `metadata`, `standard_deduction`, `ordinary_brackets`,
#'   `ltcg_brackets`, `niit_threshold`, and `va_standard_deduction`
#' @export
get_tax_tables <- function(tax_year, default_inflation_rate = 0.028, use_provisional = TRUE) {
  # Authoritative years
  if (tax_year == 2024) return(.get_tables_2024())
  # 2025 & 2026 currently provisional; require opt-in
  if (tax_year %in% c(2025, 2026)) {
    if (!use_provisional) {
      # Fallback: inflate 2024 authoritative forward
      base <- .get_tables_2024()
      years_forward <- tax_year - 2024
      return(inflate_tax_tables(base, default_inflation_rate, years_forward))
    }
    return(if (tax_year == 2025) .get_tables_2025() else .get_tables_2026())
  }
  if (tax_year > 2026) {
    base <- if (use_provisional) .get_tables_2026() else .get_tables_2024()
    years_forward <- tax_year - base$metadata$tax_year
    return(inflate_tax_tables(base, default_inflation_rate, years_forward))
  }
  stop("Unsupported tax_year: ", tax_year, " (supported >= 2024)")
}

#' Retrieve metadata for a tax year
#' @param tax_year Integer tax year
#' @param ... Additional arguments forwarded to `get_tax_tables`
#' @return A metadata list containing provenance information for the tax tables
#' @export
tax_table_metadata <- function(tax_year, ...) {
  tt <- get_tax_tables(tax_year, ...)
  md <- tt$metadata
  if (is.null(md)) stop("Metadata missing for tax_year ", tax_year)
  md
}

# --- Parameterized helpers ---------------------------------------------------

#' Compute standard deduction with age-based additions
#'
#' @param tax_year Integer tax year
#' @param filing_status Filing status code (MFJ, SINGLE, MFS, HOH)
#' @param age_primary Age of primary taxpayer
#' @param age_spouse Age of spouse (NA if not applicable)
#' @return Standard deduction amount for the filing unit
#' @export
standard_deduction <- function(tax_year, filing_status, age_primary, age_spouse = NA) {
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  base <- tt$standard_deduction$base[[fs]]
  add  <- tt$standard_deduction$add65[[fs]]
  n65 <- 0L
  if (!is.na(age_primary) && age_primary >= 65) n65 <- n65 + 1L
  if (fs == "MFJ" && !is.na(age_spouse) && age_spouse >= 65) n65 <- n65 + 1L
  base + n65 * add
}

#' NIIT threshold for filing status and year
#'
#' @param tax_year Integer tax year
#' @param filing_status Filing status code
#' @return NIIT MAGI threshold (statutory, not inflation-adjusted)
#' @export
niit_threshold_for <- function(tax_year, filing_status) {
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  thr <- tt$niit_threshold[[fs]]
  if (is.null(thr)) stop("NIIT threshold not found for ", fs, " in tax_year ", tax_year)
  thr
}

#' Progressive tax calculator for a bracket table
#'
#' @param taxable_income Taxable amount to apply against brackets
#' @param brackets_df Data frame with `lower`, `upper`, and `rate` columns
#' @return Tax computed using inclusive lower bounds and rates
#' @keywords internal
progressive_tax <- function(taxable_income, brackets_df) {
  if (taxable_income <= 0) return(0)
  tax <- 0
  for (i in seq_len(nrow(brackets_df))) {
    lower <- brackets_df$lower[i]
    upper <- brackets_df$upper[i]
    rate  <- brackets_df$rate[i]
    if (taxable_income > lower) {
      taxed <- min(taxable_income, upper) - lower + 1
      taxed <- max(0, taxed)
      tax <- tax + taxed * rate
    }
  }
  tax
}

#' Compute federal ordinary income tax
#'
#' @param tax_year Integer tax year
#' @param ordinary_income Taxable ordinary income (excludes LTCG)
#' @param filing_status Filing status code
#' @return Federal ordinary income tax
#' @export
federal_ordinary_tax <- function(tax_year, ordinary_income, filing_status) {
  if (ordinary_income <= 0) return(0)
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  brackets <- tt$ordinary_brackets[[fs]]
  progressive_tax(ordinary_income, brackets)
}

#' Compute federal long-term capital gains tax with stacking
#'
#' @description Applies LTCG brackets by stacking gains atop ordinary income
#' within total taxable income.
#' @param tax_year Integer tax year
#' @param total_taxable_income Total taxable income (ordinary + LTCG)
#' @param ltcg_amt Long-term capital gains amount
#' @param filing_status Filing status code
#' @return Federal LTCG tax
#' @export
ltcg_tax <- function(tax_year, total_taxable_income, ltcg_amt, filing_status) {
  if (ltcg_amt <= 0) return(0)
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  brackets <- tt$ltcg_brackets[[fs]]
  ordinary_income <- max(0, total_taxable_income - ltcg_amt)
  remaining <- ltcg_amt
  tax <- 0
  for (i in seq_len(nrow(brackets))) {
    lower <- brackets$lower[i]
    upper <- brackets$upper[i]
    rate  <- brackets$rate[i]
    capacity <- max(0, upper - max(lower, ordinary_income) + 1)
    if (ordinary_income >= upper) capacity <- 0
    if (remaining > 0 && capacity > 0) {
      taxed_here <- min(remaining, capacity)
      tax <- tax + taxed_here * rate
      remaining <- remaining - taxed_here
    }
  }
  tax
}

#' Virginia standard deduction for filing status and year
#'
#' @param tax_year Integer tax year
#' @param filing_status Filing status code
#' @return Virginia standard deduction amount
#' @export
va_standard_deduction_for <- function(tax_year, filing_status) {
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  val <- tt$va_standard_deduction[[fs]]
  if (is.null(val)) stop("VA standard deduction not found for ", fs, " in tax_year ", tax_year)
  val
}
