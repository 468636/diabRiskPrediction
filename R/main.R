## diabRiskPrediction: binary prediction of diabetes status from CDC health indicators
##
## This file contains the package source code only. All testing and
## installation commands are kept outside the package directory.

#' @importFrom stats predict
NULL


#' Expected predictor columns of the diabetes model
#'
#' Character vector listing the 21 feature columns, in training order, that the
#' bundled model expects. The binary target `Diabetes_binary` is excluded.
#'
#' @keywords internal
diabetes_features <- function() {
  c(
    "HighBP", "HighChol", "CholCheck", "BMI", "Smoker", "Stroke",
    "HeartDiseaseorAttack", "PhysActivity", "Fruits", "Veggies",
    "HvyAlcoholConsump", "AnyHealthcare", "NoDocbcCost", "GenHlth",
    "MentHlth", "PhysHlth", "DiffWalk", "Sex", "Age", "Education", "Income"
  )
}


#' Load the bundled pre-trained diabetes classifier
#'
#' Read the fitted binary classification model stored in
#' `inst/extdata/diabetes_fit.rds`. The object must be the same trained model
#' shipped with the Shiny prediction module.
#'
#' @return A fitted classification model object (e.g. `randomForest` or
#'   `glm`) accepted by [stats::predict].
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
    stop("Bundled model file 'diabetes_fit.rds' is missing from the package. ",
         "Place the trained model in inst/extdata/ before installing.")
  }
  readRDS(rds_path)
}


#' Predict diabetes status from a feature table
#'
#' Apply the package's pre-trained binary classifier to a data frame of CDC
#' health indicators. The function returns the predicted class label
#' (`"No diabetes"` or `"Prediabetes or diabetes"`) as required for a
#' classification deliverable; the positive-class probability is attached as an
#' auxiliary column.
#'
#' @param model A fitted binary classification model loaded via
#'   `load_diabetes_model()`.
#' @param feature_df A data frame containing the 21 predictor columns listed
#'   in the package documentation. No target column is required.
#' @param positive_threshold Numeric threshold in `[0, 1]` on the predicted
#'   positive-class probability above which an individual is called
#'   `"Prediabetes or diabetes"`. Defaults to `0.5`.
#'
#' @return The input `feature_df` with two added columns:
#'   `predicted_diabetes_prob` (numeric, probability of prediabetes/diabetes)
#'   and `predicted_diabetes_status` (`"No diabetes"` or
#'   `"Prediabetes or diabetes"`).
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
predict_diabetes <- function(model, feature_df, positive_threshold = 0.5) {
  required_cols <- diabetes_features()
  missing_cols <- setdiff(required_cols, colnames(feature_df))
  if (length(missing_cols) > 0) {
    stop("Missing required feature columns: ",
         paste(missing_cols, collapse = ", "))
  }

  pred_df <- feature_df[, required_cols, drop = FALSE]

  # NOTE: probability extraction depends on the model family. The block below
  # covers glm (type = "response") and tree/ensemble models with type = "prob".
  # Confirm against the final trained model supplied by the ML modeller.
  prob_positive <- tryCatch(
    as.numeric(predict(model, newdata = pred_df, type = "prob")[, 2]),
    error = function(e) as.numeric(predict(model, newdata = pred_df,
                                          type = "response"))
  )
  feature_df$predicted_diabetes_prob <- prob_positive
  feature_df$predicted_diabetes_status <- ifelse(
    prob_positive >= positive_threshold,
    "Prediabetes or diabetes",
    "No diabetes"
  )
  return(feature_df)
}
