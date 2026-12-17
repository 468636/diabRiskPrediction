# diabRiskPrediction

## Overview

`diabRiskPrediction` is an R package that predicts reported diabetes
status (reported diagnosed diabetes vs. no diabetes/prediabetes) from
CDC BRFSS 2015 health indicators. It wraps the final **XGBoost Model C**
tidymodels workflow developed for the BIO215 capstone project, which is
also used by the companion Shiny web application.

The package exposes one prediction function: it takes a `data.frame` of
features and returns the predicted class label together with the
positive-class probability. The decision cutoff (0.235) was selected by
maximising pooled out-of-fold F1.

## Installation

Install the package directly from GitHub with `remotes`:

    if (!requireNamespace("remotes", quietly = TRUE)) {
      install.packages("remotes")
    }

    remotes::install_github("468636/diabRiskPrediction")

R version 4.5 or later is recommended for compatibility with the bundled
model and its dependencies.

## Usage

Load the package and the bundled workflow:

    library(diabRiskPrediction)

    model <- load_diabetes_model()

The package ships an example feature table for testing:

    example_df <- read.csv(
      system.file("extdata", "example_input.csv",
                  package = "diabRiskPrediction"),
      stringsAsFactors = FALSE
    )

    results <- predict_diabetes(model, example_df)
    head(results)

The package also ships the expected outputs for this example table in
`inst/extdata/expected_predictions.csv` (positive-class probability and
the threshold-based class) for interface testing.

The returned table adds two columns:

-   `predicted_diabetes_prob`: predicted probability of the diabetes
    positive class;
-   `predicted_diabetes_status`: predicted class, either
    `"Reported diabetes"` or
    `"No reported diabetes (incl. prediabetes)"`. The positive class is
    reported diagnosed diabetes (BRFSS label 2); labels 0 and 1 (no
    diabetes and prediabetes) form the negative class.

## Features Used

The final Model C workflow retains 18 predictors. Three original BRFSS
columns (`CholCheck`, `AnyHealthcare`, `NoDocbcCost`) are not used by
the model; they are filled with 0 automatically when absent.

<table>
<colgroup>
<col style="width: 50%" />
<col style="width: 50%" />
</colgroup>
<thead>
<tr class="header">
<th>Feature</th>
<th>Description</th>
</tr>
</thead>
<tbody>
<tr class="odd">
<td><code>Age</code></td>
<td>Age category (1 = 18–24 … 13 = 80 or older)</td>
</tr>
<tr class="even">
<td><code>Sex</code></td>
<td>0 = female; 1 = male</td>
</tr>
<tr class="odd">
<td><code>Education</code></td>
<td>Education level category (1–6)</td>
</tr>
<tr class="even">
<td><code>Income</code></td>
<td>Income category (1 = less than $10k … 8 = $75k or more)</td>
</tr>
<tr class="odd">
<td><code>BMI</code></td>
<td>Body Mass Index (positive numeric value; recorded as an integer in BRFSS)</td>
</tr>
<tr class="even">
<td><code>HighBP</code></td>
<td>0 = no high blood pressure; 1 = high blood pressure</td>
</tr>
<tr class="odd">
<td><code>HighChol</code></td>
<td>0 = no high cholesterol; 1 = high cholesterol</td>
</tr>
<tr class="even">
<td><code>Stroke</code></td>
<td>1 = ever told had a stroke; 0 = otherwise</td>
</tr>
<tr class="odd">
<td><code>HeartDiseaseorAttack</code></td>
<td>1 = coronary heart disease or myocardial infarction; 0 = otherwise</td>
</tr>
<tr class="even">
<td><code>GenHlth</code></td>
<td>General health rating (1 = excellent to 5 = poor)</td>
</tr>
<tr class="odd">
<td><code>MentHlth</code></td>
<td>Days of poor mental health in past 30 days (0–30)</td>
</tr>
<tr class="even">
<td><code>PhysHlth</code></td>
<td>Days of poor physical health in past 30 days (0–30)</td>
</tr>
<tr class="odd">
<td><code>Smoker</code></td>
<td>1 = smoked at least 100 cigarettes in lifetime; 0 = otherwise</td>
</tr>
<tr class="even">
<td><code>PhysActivity</code></td>
<td>1 = physical activity in past 30 days (excluding job); 0 = otherwise</td>
</tr>
<tr class="odd">
<td><code>Fruits</code></td>
<td>1 = consumes fruit at least once daily; 0 = otherwise</td>
</tr>
<tr class="even">
<td><code>Veggies</code></td>
<td>1 = consumes vegetables at least once daily; 0 = otherwise</td>
</tr>
<tr class="odd">
<td><code>HvyAlcoholConsump</code></td>
<td>1 = heavy alcohol consumption; 0 = otherwise</td>
</tr>
<tr class="even">
<td><code>DiffWalk</code></td>
<td>1 = serious difficulty walking or climbing stairs; 0 = otherwise</td>
</tr>
</tbody>
</table>

## Model Performance

The final model is XGBoost Model C, evaluated on a held-out 20% test set
(50,737 records; 7,070 positives, 13.93%). The classification cutoff
0.235 maximised pooled out-of-fold F1.

<table>
<thead>
<tr class="header">
<th>Metric</th>
<th style="text-align: right;">Value</th>
</tr>
</thead>
<tbody>
<tr class="odd">
<td>AUROC</td>
<td style="text-align: right;">0.829</td>
</tr>
<tr class="even">
<td>AUPRC</td>
<td style="text-align: right;">0.432</td>
</tr>
<tr class="odd">
<td>Accuracy</td>
<td style="text-align: right;">0.812</td>
</tr>
<tr class="even">
<td>Sensitivity</td>
<td style="text-align: right;">0.607</td>
</tr>
<tr class="odd">
<td>Specificity</td>
<td style="text-align: right;">0.845</td>
</tr>
<tr class="even">
<td>F1</td>
<td style="text-align: right;">0.474</td>
</tr>
</tbody>
</table>

**ROC curve**

![ROC curve](man/figures/roc_curve.png)

**Precision–recall curve**

![PRC curve](man/figures/pr_curve.png)

**XGBoost feature importance (gain)**

![Feature importance](man/figures/feature_importance.png)

**SHAP global summary**

![SHAP summary](man/figures/shap_summary.png)

### Model comparison (5-fold cross-validation)

Nested feature sets: Model A (demographics + BMI), Model B (A +
cardiovascular history), Model C (B + health/lifestyle variables). Each
set was fitted with both logistic regression and XGBoost.

<table>
<thead>
<tr class="header">
<th>Algorithm</th>
<th>Model</th>
<th style="text-align: right;">AUROC</th>
<th style="text-align: right;">AUPRC</th>
</tr>
</thead>
<tbody>
<tr class="odd">
<td>Logistic regression</td>
<td>A</td>
<td style="text-align: right;">0.7619</td>
<td style="text-align: right;">0.3145</td>
</tr>
<tr class="even">
<td>Logistic regression</td>
<td>B</td>
<td style="text-align: right;">0.7985</td>
<td style="text-align: right;">0.3686</td>
</tr>
<tr class="odd">
<td>Logistic regression</td>
<td>C</td>
<td style="text-align: right;">0.8207</td>
<td style="text-align: right;">0.4034</td>
</tr>
<tr class="even">
<td>XGBoost</td>
<td>A</td>
<td style="text-align: right;">0.7725</td>
<td style="text-align: right;">0.3433</td>
</tr>
<tr class="odd">
<td>XGBoost</td>
<td>B</td>
<td style="text-align: right;">0.8068</td>
<td style="text-align: right;">0.3972</td>
</tr>
<tr class="even">
<td>XGBoost</td>
<td>C</td>
<td style="text-align: right;">0.8290</td>
<td style="text-align: right;">0.4325</td>
</tr>
</tbody>
</table>

Adding cardiovascular indicators (B − A) raised AUPRC by about 0.054 and
improved in all 5 paired folds, supporting their incremental predictive
value.

## Dataset

Source: CDC Diabetes Health Indicators, BRFSS 2015, via Kaggle:
<https://www.kaggle.com/datasets/alexteboul/diabetes-health-indicators-dataset>

## Links

-   Shiny application:
    <https://yuehanhu0717.shinyapps.io/cardiometabolic-health-explorer/>
-   This repository: <https://github.com/468636/diabRiskPrediction>

## License

This package is released under the MIT License.
