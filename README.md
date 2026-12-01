# Replication Package

**When Does a Growth Mindset Matter Most for Students' Science Achievement? A Causal Forest Analysis of PISA 2025**

This package contains the R code for the analyses in the manuscript. It does not include PISA data or analysis outputs.

## Data

Download the PISA 2025 SPSS public-use files from the OECD PISA 2025 Database:

<https://www.oecd.org/en/data/datasets/pisa-2025-database.html>

Place the files in `data/`:

- `CY09_MS_STU_PUF.sav` (student questionnaire)
- `CY09_MS_SCH_PUF.sav` (school questionnaire)

The code expects these exact file names. The analysis excludes 15 countries or economies (BEL, CAN, CRI, DEU, DNK, FRA, GBR, HKG, JPN, LVA, NLD, NOR, QKI, SGP, SWE) because at least two of the 21 covariates have a within-country nonmissing rate below 50%. Variable definitions and coding are in `docs/covariates.md`.

## Software

The published results were generated with R 4.1.2 and dplyr 1.2.1, haven 2.5.5, grf 2.6.1, tidyselect 1.2.1, and ggplot2 4.0.3. Figure generation additionally requires patchwork. Use `grf` 2.6.1 for closest reproduction.

## Run

```bash
Rscript -e 'install.packages(c("dplyr", "haven", "grf", "tidyselect", "ggplot2", "patchwork"))'
bash run_science_analysis.sh
```

The driver uses 16 threads by default; set `SCIENCE_NUM_THREADS` to change this. To read data from another directory, set `SCIENCE_DATA_DIR`. Outputs are written to `results/science/` and intermediate objects to `artifacts/science/`; both are generated at run time and are not included. Delete `artifacts/` for a clean rebuild.

## Design

The analysis uses the ten PISA 2025 science plausible values, 21 student- and school-level covariates, and a common sample of 489,647 students in 18,901 schools across 69 countries or economies. Within each country or economy, 70% of schools are randomly assigned to training and 30% to test. Two 500-tree nuisance forests residualize the outcome and treatment; a 2,000-tree honest causal forest estimates effects with final student weights and school clustering. The best linear projection uses complete cases with school-clustered HC3 standard errors and Bonferroni correction across the 21 covariates. Results are pooled across the ten PVs using Rubin's rules; AUTOC and TOC use 500 bootstrap repetitions. All random steps use seed 42.

## Files

```text
README.md
run_science_analysis.sh
R/00_config.R ... R/06_plot_results.R
docs/covariates.md
data/                  # PISA files, downloaded by the researcher
```