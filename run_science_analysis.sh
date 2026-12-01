#!/usr/bin/env bash
# Build the common sample, prepare covariates, estimate forests for the ten PVs,
# pool results, and generate figures.
set -e
cd "$(dirname "$0")"
export SCIENCE_NUM_THREADS="${SCIENCE_NUM_THREADS:-16}"
mkdir -p artifacts/science

# Build the common sample from the raw questionnaires; if a common analysis dataset
# already exists, start from covariate preparation.
unset SCIENCE_PV_OUTCOME
if [[ ! -f artifacts/science/analysis_data.rds ]]; then
  Rscript --vanilla R/01_extract_data.R
fi
Rscript --vanilla R/02_prepare_sample.R
Rscript --vanilla -e 'library(dplyr); library(haven); library(grf); library(ggplot2); writeLines(capture.output(sessionInfo()), "artifacts/science/session_info.txt")'

# Each PV uses the same prepared sample. After each estimation, summarize the results
# and release the forest files.
for pv in {1..10}; do
  export SCIENCE_PV_OUTCOME="PV${pv}SCIE"
  Rscript --vanilla R/03_fit_forest.R
  Rscript --vanilla R/04_summarize_pv.R
  rm artifacts/science/"$SCIENCE_PV_OUTCOME"/full_forest.rds \
     artifacts/science/"$SCIENCE_PV_OUTCOME"/evaluation_forest.rds
done

unset SCIENCE_PV_OUTCOME
Rscript --vanilla R/05_pool_pvs.R
Rscript --vanilla R/06_plot_results.R
echo "Analysis complete"
