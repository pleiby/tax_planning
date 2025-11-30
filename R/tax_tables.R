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

# Public accessor
get_tax_tables <- function(tax_year) {
  if (tax_year == 2025) return(.get_tables_2025())
  if (tax_year == 2024) return(.get_tables_2024())
  stop("Unsupported tax_year: ", tax_year)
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
