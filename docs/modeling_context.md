#### 📘 Modeling Context — Roth Conversion + DAF Planning

**Goal**  
Build a flexible tax modeling engine to analyze Roth conversions, charitable gifting (DAF), and IRMAA impacts — including marginal effective tax rates and IRMAA cliffs — for single-year and multi-year planning.

---

### 🔑 Scope of Tax Modeling

|Component|Status|
|---|---|
|Federal ordinary tax|Implemented (2025 brackets)|
|LTCG tax|Correct stacking logic in place|
|NIIT|Implemented with correct MAGI definition|
|Virginia state tax|Implemented using bracket logic|
|Social Security taxation|Using provisional income (Pub 915-like)|
|Standard vs itemized|Correct, includes senior bonus deduction|
|Charitable deduction limits|60% cash / 30% appreciated property|
|IRMAA|Correct MAGI (AGI + tax-exempt interest); tiered annual cost|
|Effective tax rate on conversion|Computed relative to baseline|
|MAGI tracking|Tracks both IRMAA MAGI and NIIT MAGI separately|

---

### 📉 Correct MAGI Definitions

|MAGI Type|Formula|
|---|---|
|**IRMAA MAGI**|AGI + _tax-exempt interest_|
|**NIIT MAGI**|AGI + _excluded foreign earned income (Form 2555)_|
|**General MAGI (for Roth/DAF/etc.)**|Often AGI plus various add-backs depending on context|

---

### 🧪 Tests Implemented

In `test_harness.R`:

- IRMAA tier lookup (MAGI ↦ surcharge)
    
- NIIT threshold and rate application
    
- VA state bracket tests
    
- Taxable Social Security progression test
    
- Effective marginal tax rate visualization
    
- Conversion sweep runs correctly with IRMAA cliff overlays
    

---

### 📈 Conversion Sweep Features

- Run simulations across Roth conversion amounts
    
- Detect precise conversion amounts where IRMAA tiers start
    
- Visualize effective tax rate vs conversion
    
- Graph total tax + IRMAA cost
    
- Shows how “DAF gift offsets conversion”
    

---

### ⚙️ Next Steps (Planned)

|Task|Priority|
|---|---|
|Parameterize engine by tax year (2024, 2025+)|High|
|Add realistic RMD modeling|Medium|
|Add multiyear IRA depletion + Roth growth|Medium|
|Add DAF gifting sweep|High|
|Allow tax-exempt interest toggle (IRMAA sensitivity)|High|
|Build Shiny/UI dashboard|Optional|
|Confirm IRMAA thresholds & numbers against official CMS docs|Required|

---

### 🔗 Sources to include later

|Type|Source|
|---|---|
|IRMAA thresholds and surcharges|CMS.gov / SSA Medicare Premiums document|
|2024–2025 Federal tax brackets|IRS Rev. Proc. 23-34|
|VA state tax rules|Virginia Dept. of Taxation|
|Social Security taxation|IRS Pub 915|
|NIIT rules|