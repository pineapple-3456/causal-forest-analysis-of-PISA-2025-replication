## Build a one-row-per-student common sample from the student and school SPSS files.
## All ten PVs use the same students in this sample; the forest estimates and Rubin
## pooling below also use this common sample.

suppressPackageStartupMessages({
  library(dplyr)
  library(haven)
})

source("R/00_config.R")

# haven preserves SPSS value labels and user-defined missing codes as attributes.
# Before modeling, convert missing codes to NA and remove label attributes so that
# numeric matrices do not contain labelled special types.
strip_labels <- function(x) as.vector(zap_labels(zap_missing(x)))

student_columns <- c(
  "CNT", "CNTSCHID", "CNTSTUID", weight_column, treatment_column,
  plausible_value_columns, student_covariate_columns
)
school_columns <- c("CNT", "CNTSCHID", school_covariate_columns)
student_path <- file.path(data_dir, "CY09_MS_STU_PUF.sav")
school_path <- file.path(data_dir, "CY09_MS_SCH_PUF.sav")

# Read only the fields needed for the analysis. School records are then matched to
# student records by country and school ID.
student_data <- read_sav(
  student_path,
  col_select = tidyselect::all_of(student_columns)
)
school_data <- read_sav(
  school_path,
  col_select = tidyselect::all_of(school_columns)
)

student_data <- as.data.frame(lapply(student_data, strip_labels))
school_data <- as.data.frame(lapply(school_data, strip_labels))
# Sample requirements: valid country, school, and student IDs; a positive final student
# weight; a valid response to the growth mindset item; and nonmissing values on all ten
# science PVs. Responses 1/2 are coded as growth mindset (W=1) and 3/4 as fixed mindset
# (W=0). Covariate missingness does not remove students or variables at this step.
student_data <- student_data %>%
  filter(
    !CNT %in% country_exclusions,
    !is.na(CNT), !is.na(CNTSCHID), !is.na(CNTSTUID),
    !is.na(.data[[weight_column]]), .data[[weight_column]] > 0,
    .data[[treatment_column]] %in% 1:4,
    if_all(all_of(plausible_value_columns), ~ !is.na(.x))
  ) %>%
  transmute(
    country = CNT,
    student_id = paste(CNT, CNTSTUID, sep = "_"),
    school_id = paste(CNT, CNTSCHID, sep = "_"),
    W_FSTUWT = .data[[weight_column]],
    W = if_else(.data[[treatment_column]] %in% 1:2, 1, 0),
    across(all_of(plausible_value_columns)),
    across(all_of(student_covariate_columns))
  )

# School IDs are unique only within countries, so the join key includes the country code.
school_data <- school_data %>%
  filter(!CNT %in% country_exclusions, !is.na(CNT), !is.na(CNTSCHID)) %>%
  transmute(
    school_id = paste(CNT, CNTSCHID, sep = "_"),
    across(all_of(school_covariate_columns))
  )

eligible_student_n <- nrow(student_data)
# inner_join keeps only students with a matching school questionnaire. Record the
# count before matching and the number of students lost to the match.
analysis_data <- inner_join(student_data, school_data, by = "school_id")

dir.create(artifact_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(
  list(
    data = analysis_data,
    extraction = list(
      eligible_student_n = eligible_student_n,
      dropped_for_missing_school_questionnaire = eligible_student_n - nrow(analysis_data)
    )
  ),
  analysis_data_path
)
