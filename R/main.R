## diabRiskPrediction: binary prediction of diabetes status from CDC BRFSS indicators
##
## This file contains the package source code only. All testing and
## installation commands are kept outside the package directory.

#' @importFrom stats predict
#' @import workflows parsnip recipes hardhat xgboost
NULL


#' Predictor columns used by the final Model C workflow
#'
#' Character vector of the 18 features retained by the final XGBoost Model C
#' workflow, in training order. Three original BRFSS columns
#' (`CholCheck`, `AnyHealthcare`, `NoDocbcCost`) are not used by the model but
#' must still be present (filled with 0) when calling the workflow's forge step.
#'
#' @keywords internal
diabetes_features <- function() {
  c(
    "Age", "Sex", "Education", "Income", "BMI",
    "HighBP", "HighChol", "Stroke", "HeartDiseaseorAttack",
    "GenHlth", "MentHlth", "PhysHlth",
    "Smoker", "PhysActivity", "Fruits", "Veggies",
    "HvyAlcoholConsump", "DiffWalk"
  )
}

#' Original BRFSS columns retained but not used by the final model
#'
#' These columns are required by the workflow blueprint during preprocessing
#' (`forge`) but are not predictors; they are filled with 0 if absent.
#'
#' @keywords internal
placeholder_columns <- function() {
  c("CholCheck", "AnyHealthcare", "NoDocbcCost")
}


#' Load the bundled pre-trained diabetes workflow
#'
#' Read the fitted tidymodels workflow (final XGBoost Model C) stored in
#' `inst/extdata/diabetes_fit.rds`. This is the same trained model deployed in
#' the companion Shiny application.
#'
#' @return A fitted tidymodels `workflow` object whose prediction returns the
#'   positive-class probability and the threshold-based class.
#' @export
#'
#' @examples
#' \dontrun{
#' model <- load_diabetes_model()
#' }
load_diabetes_model <- function() {
  rds_path <- system.file("extdata", "diabetes_fit.rds",
                          package = "diabRiskPrediction")
  if (!file.exists(rds_path)) {
    stop("Bundled model file 'diabetes_fit.rds' is missing from the package.")
  }
  readRDS(rds_path)
}


#' Load the bundled classification threshold
#'
#' Read the decision threshold stored in `inst/extdata/best_threshold.rds`,
#' selected by maximising pooled out-of-fold F1 (0.235).
#'
#' @return Numeric threshold in `[0, 1]`.
#' @keywords internal
load_threshold <- function() {
  rds_path <- system.file("extdata", "best_threshold.rds",
                          package = "diabRiskPrediction")
  if (!file.exists(rds_path)) return(0.235)
  as.numeric(readRDS(rds_path))
}


#' Predict diabetes status from a feature table
#'
#' Apply the bundled final XGBoost Model C workflow to a data frame of BRFSS
#' health indicators. The positive class corresponds to reported diabetes
#' (original BRFSS label 2); prediabetes and no-diabetes records are the
#' negative class. Predictions use the F1-maximising cutoff (0.235), not the
#' default 0.5.
#'
#' @param model A fitted tidymodels workflow loaded via
#'   `load_diabetes_model()`.
#' @param feature_df A data frame containing the 18 predictor columns listed in
#'   the package documentation. Values must be numeric survey codes in their
#'   valid ranges (see the feature table in the README). The three placeholder
#'   columns may be omitted; they are filled with 0 automatically.
#' @param positive_threshold Numeric cutoff on the predicted positive-class
#'   probability in `[0, 1]`. Defaults to the bundled F1-maximising threshold
#'   (0.235).
#'
#' @return The input `feature_df` with two added columns:
#'   `predicted_diabetes_prob` (numeric, probability in `[0, 1]` of the
#'   diabetes positive class) and `predicted_diabetes_status`
#'   (`"No diabetes"` or `"Prediabetes or diabetes"`, assigned when the
#'   probability reaches `positive_threshold`).
#'
#' @export
#'
#' @examples
#' \dontrun{
#' model <- load_diabetes_model()
#' example_df <- read.csv(
#'   system.file("extdata", "example_input.csv",
#'               package = "diabRiskPrediction"),
#'   stringsAsFactors = FALSE
#' )
#' predict_diabetes(model, example_df)
#' }
predict_diabetes <- function(model, feature_df,
                              positive_threshold = load_threshold()) {
  required <- diabetes_features()
  missing <- setdiff(required, colnames(feature_df))
  if (length(missing) > 0) {
    stop("Missing required feature columns: ",
         paste(missing, collapse = ", "))
  }

  newdata <- as.data.frame(feature_df, stringsAsFactors = FALSE)
  for (col in placeholder_columns()) {
    if (!col %in% colnames(newdata)) newdata[[col]] <- 0
  }

  prob_tbl <- predict(model, new_data = newdata, type = "prob")
  prob_col <- grep("^\\.pred_1$", colnames(prob_tbl), value = TRUE)
  if (length(prob_col) == 0) prob_col <- colnames(prob_tbl)[1]
  prob_positive <- as.numeric(prob_tbl[[prob_col]])

  feature_df$predicted_diabetes_prob <- prob_positive
  feature_df$predicted_diabetes_status <- ifelse(
    prob_positive >= positive_threshold,
    "Prediabetes or diabetes",
    "No diabetes"
  )
  return(feature_df)
}
