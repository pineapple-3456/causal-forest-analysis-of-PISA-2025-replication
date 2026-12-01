## This file records the research design shared by the ten science plausible values (PVs).
## The country exclusion list comes from docs/country_exclusion.csv: a country or economy
## is excluded if at least two candidate covariates have a within-country nonmissing rate
## below 50%. The list is fixed for this replication. All 21 prespecified student- and
## school-level covariates enter the analysis.

# Seed 42 is used for the school split, prediction forests, causal forests, and ranking evaluation.
data_dir <- Sys.getenv("SCIENCE_DATA_DIR", "data")
forest_num_threads <- as.integer(Sys.getenv("SCIENCE_NUM_THREADS", "16"))
country_exclusions <- c("BEL", "CAN", "CRI", "DEU", "DNK", "FRA", "GBR", "HKG", "JPN", "LVA", "NLD", "NOR", "QKI", "SGP", "SWE")

country_column <- "country"
student_id_column <- "student_id"
school_id_column <- "school_id"
weight_column <- "W_FSTUWT"
treatment_column <- "ST420Q01DA"
plausible_value_columns <- paste0("PV", 1:10, "SCIE")
# No single PV is specified when extracting the sample or pooling results;
# the driver script sets it when estimating each PV.
outcome_column <- Sys.getenv("SCIENCE_PV_OUTCOME", "")

# The two sets of variables are read from the student and school questionnaires,
# respectively; see the variable dictionary for definitions.
student_covariate_columns <- c(
  "HOMEPOS", "HISEI", "PAREDINT", "ST004D01T", "AGE", "GRADE",
  "FAMSUP", "REPEAT", "TEACHSUP", "FEELSAFE", "BULLIED"
)
school_covariate_columns <- c(
  "SC428Q06DA", "EDUSHORT", "STAFFSHORT", "NEGSCLIM", "SC212Q02JA",
  "SC401Q01DA", "SCTRAIN", "EDULEAD", "FREESCIE", "ALLACTIV"
)
covariate_columns <- c(student_covariate_columns, school_covariate_columns)
# Four categorical variables use 0/1 dummy coding; the remaining variables are centered within country.
categorical_covariate_columns <- c("ST004D01T", "REPEAT", "SC212Q02JA", "SC401Q01DA")
centered_covariate_columns <- setdiff(covariate_columns, categorical_covariate_columns)
student_centered_covariate_columns <- intersect(centered_covariate_columns, student_covariate_columns)
school_centered_covariate_columns <- intersect(centered_covariate_columns, school_covariate_columns)

# English labels are used in the final covariate coverage and variable importance tables.
covariate_labels <- c(
  HOMEPOS = "Home possessions",
  HISEI = "Parental occupational status",
  PAREDINT = "Parental education in years",
  ST004D01T = "Student gender",
  AGE = "Student age",
  GRADE = "Grade",
  FAMSUP = "Students' perceived family support",
  REPEAT = "Grade repetition",
  TEACHSUP = "Science teacher support",
  FEELSAFE = "Feeling safe at school",
  SC428Q06DA = "School support for disadvantaged students",
  EDUSHORT = "Shortage of school materials",
  STAFFSHORT = "Shortage of school staff",
  NEGSCLIM = "Negative school climate",
  SC212Q02JA = "Homework help from school staff",
  SC401Q01DA = "Extra science lessons at school",
  BULLIED = "Students' experience of bullying",
  SCTRAIN = "Science teacher training",
  EDULEAD = "School leadership",
  FREESCIE = "Student choice in science studies",
  ALLACTIV = "School extracurricular activities"
)

nuisance_num_trees <- 500L
causal_num_trees <- 2000L
rate_bootstrap_repetitions <- 500L
training_fraction <- 0.70
tune_parameters <- "all"
toc_q <- seq(0.1, 1, by = 0.1)

# One analysis dataset is shared by all PVs; models and tables for each PV
# are stored in a subdirectory named after the PV.
run_name <- "science"
artifact_dir <- file.path("artifacts", run_name)
result_dir <- file.path("results", run_name)
pv_artifact_dir <- if (nzchar(outcome_column)) file.path(artifact_dir, outcome_column) else artifact_dir
pv_result_dir <- if (nzchar(outcome_column)) file.path(result_dir, outcome_column) else result_dir
analysis_data_path <- file.path(artifact_dir, "analysis_data.rds")
prepared_sample_path <- file.path(artifact_dir, "prepared_sample.rds")
forest_predictions_path <- file.path(pv_artifact_dir, "forest_predictions.rds")
student_cate_path <- file.path(pv_artifact_dir, "student_cate.rds")
full_forest_path <- file.path(pv_artifact_dir, "full_forest.rds")
evaluation_forest_path <- file.path(pv_artifact_dir, "evaluation_forest.rds")
results_path <- file.path(pv_artifact_dir, "results.rds")
