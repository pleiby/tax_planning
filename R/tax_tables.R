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
  # 2026 tax year — PROVISIONAL values
  # Source: IRS Newsroom, "IRS releases tax inflation adjustments for tax year 2026
  # including amendments from the One Big Beautiful Bill", Oct 9, 2025.
  # Use these values until the formal Revenue Procedure is published; update when finalized.
  # Standard deduction (provisional): MFJ 32,300; Single/MFS 16,150; HOH 24,250
  # Additional over 65 (provisional): MFJ each 1,650; Single/HoH/MFS 2,050
  # Ordinary income brackets reflect ~2.8% inflation adjustment (provisional thresholds).
  # LTCG brackets (provisional): MFJ 0% up to 99,700; 15% up to 619,375; SINGLE 0% up to 49,850; 15% up to 550,100
  list(
    standard_deduction = list(
      base = list(MFJ = 32300, SINGLE = 16150, MFS = 16150, HOH = 24250),
      add65 = list(MFJ = 1650, SINGLE = 2050, MFS = 1650, HOH = 2050)
    ),
    niit_threshold = list(MFJ = 250000, SINGLE = 200000, MFS = 125000, HOH = 200000), # Not inflation-adjusted
    ordinary_brackets = list(
      MFJ = data.frame(
        lower = c(0,     24526,  99726, 212501, 405901, 515451, 773001),
        upper = c(24525, 99725, 212500, 405900, 515450, 773000, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      ),
      SINGLE = data.frame(
        lower = c(0,     12276,  49851, 106276, 202926, 257651, 644226),
        upper = c(12275, 49850, 106275, 202925, 257650, 644225, Inf),
        rate  = c(0.10, 0.12, 0.22, 0.24, 0.32, 0.35, 0.37)
      )
    ),
    ltcg_brackets = list(
      MFJ = data.frame(
        lower = c(0, 99701, 619376),
        upper = c(99700, 619375, Inf),
        rate  = c(0.00, 0.15, 0.20)
      ),
      SINGLE = data.frame(
        lower = c(0, 49851, 550101),
        upper = c(49850, 550100, Inf),
        rate  = c(0.00, 0.15, 0.20)
      )
    ),
    va_standard_deduction = list(MFJ = 18000, SINGLE = 9000) # Estimated VA deduction
  )
}

.get_tables_2025 <- function() {
  list(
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

# Public accessor with inflation projection for years beyond 2026
get_tax_tables <- function(tax_year, default_inflation_rate = 0.028) {
  if (tax_year == 2026) return(.get_tables_2026())
  if (tax_year == 2025) return(.get_tables_2025())
  if (tax_year == 2024) return(.get_tables_2024())
  
  # For years > 2026, project from 2026 tables using default inflation rate
  if (tax_year > 2026) {
    base <- .get_tables_2026()
    years_forward <- tax_year - 2026
    return(inflate_tax_tables(base, default_inflation_rate, years_forward))
  }
  
  stop("Unsupported tax_year: ", tax_year, " (only 2024, 2025, 2026+ supported)")
}

# --- Parameterized helpers ---------------------------------------------------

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

niit_threshold_for <- function(tax_year, filing_status) {
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  thr <- tt$niit_threshold[[fs]]
  if (is.null(thr)) stop("NIIT threshold not found for ", fs, " in tax_year ", tax_year)
  thr
}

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

federal_ordinary_tax <- function(tax_year, ordinary_income, filing_status) {
  if (ordinary_income <= 0) return(0)
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  brackets <- tt$ordinary_brackets[[fs]]
  progressive_tax(ordinary_income, brackets)
}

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

va_standard_deduction_for <- function(tax_year, filing_status) {
  fs <- normalize_filing_status(filing_status)
  tt <- get_tax_tables(tax_year)
  val <- tt$va_standard_deduction[[fs]]
  if (is.null(val)) stop("VA standard deduction not found for ", fs, " in tax_year ", tax_year)
  val
}
