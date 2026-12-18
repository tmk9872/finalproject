# Final Project 2: Correlates of Depressive Symptoms in NHANES

## Background and research question

Mental health is shaped by a range of behavioral, socioeconomic, and
demographic factors. Previous studies have identified associations
between depression and sleep duration ([Zhai et al.
2015](#ref-Zhai2015)), physical activity ([Schuch et al.
2018](#ref-Schuch2018)), and socioeconomic circumstances ([Ridley et al.
2020](#ref-Ridley2020)). These factors may also be related to one
another.

I am interested in whether sleep duration, physical activity, and income
remain associated with depressive symptoms when considered together in a
regression model, using the NHANES dataset.

**Research question:** Among adults in the NHANES dataset, how are sleep
duration, recreational physical activity, and household income relative
to the poverty threshold associated with self-reported depressive
symptoms after accounting for demographic characteristics?

Note that the goal of this analysis is not to identify causal
determinants of depression or develop a clinically validated prediction
model, but rather to examine relationships among the available variables
and illustrate the importance of model specification.

## Data Preparation

The data are from the National Health and Nutrition Examination Survey
(NHANES) ([National Center for Health Statistics,
n.d.](#ref-CDCNHANES)), as provided in the `NHANES` R package. The
dataset contains 10,000 resampled observations from the 2009–2012 survey
cycles and was adapted for educational purposes. This analysis focuses
on adults aged 20 years or older.

``` r

library(tidyverse)

nhanes <- NHANES::NHANES

#rename gender to sex, if it's gender
if (!"Sex" %in% names(nhanes)) {
  nhanes <- nhanes |> rename(Sex = Gender)
}

adults <- nhanes |>
  filter(Age >= 20)

dim(nhanes)
```

    [1] 10000    77

``` r

dim(adults)
```

    [1] 7235   77

### Outcome and Main Predictors

The primary outcome is `Depressed`, which records the frequency of
feeling down, depressed, or hopeless over the previous two weeks. The
actual dataset contains three observed categories: None, Several, and
Most. A binary outcome is constructed comparing any reported symptoms
(Several or Most) with None. This is a measure of one depressive
symptom, not a diagnosis of depression.

``` r

adults |> count(Depressed)
```

      Depressed    n
    1      None 5061
    2   Several  976
    3      Most  404
    4      <NA>  794

``` r

adults <- adults |>
  mutate(
    depressed_any = case_when(
      Depressed == "None" ~ 0L,
      Depressed %in% c("Several", "Most") ~ 1L,
      TRUE ~ NA_integer_
    ),
    active = case_when(
      PhysActive == "Yes" ~ 1L,
      PhysActive == "No" ~ 0L,
      TRUE ~ NA_integer_
    ),
    sleep_c = SleepHrsNight - 7,
    age_c = Age - 45,
    across(c(Sex, Education, Race1), factor)
  )
```

The three main predictors are:

- `SleepHrsNight`: usual hours of sleep on weekdays or workdays. Sleep
  is centered at seven hours for subsequent nonlinear regression.
- `PhysActive`: whether the participant reports moderate- or
  vigorous-intensity recreational physical activity.
- `Poverty`: family income relative to the poverty threshold (a value of
  one corresponds to the threshold). The ratio is capped at five in the
  dataset.

Age, sex, education, and race/ethnicity (`Race1`) are included as
demographic adjustment variables. Age is centered at 45 years for
subsequent regression.

## Exploratory Data Analysis

### Missing Data

Before exploring the relationships between the outcome and predictors,
the extent of missingness is examined among all adults aged 20 years or
older.

``` r

core_vars <- c("SleepHrsNight", "PhysActive", "Poverty",
               "Age", "Sex", "Education", "Race1")

adults |>
  select(Depressed, all_of(core_vars)) |>
  summarize(across(everything(), ~sum(is.na(.x)))) |>
  pivot_longer(everything(), names_to = "Variable", values_to = "Missing") |>
  mutate(Percent = 100 * Missing / nrow(adults)) |>
  arrange(desc(Missing))
```

    # A tibble: 8 × 3
      Variable      Missing Percent
      <chr>           <int>   <dbl>
    1 Depressed         794  11.0
    2 Poverty           537   7.42
    3 SleepHrsNight      17   0.235
    4 Education          14   0.194
    5 PhysActive          0   0
    6 Age                 0   0
    7 Sex                 0   0
    8 Race1               0   0    

Missingness is concentrated in the outcome and income-to-poverty ratio.
To understand how this affects the analytical sample, observations are
classified based on whether the outcome, any of the predictors, or both
are missing.

``` r

adults <- adults |>
  mutate(
    missing_outcome = is.na(depressed_any),
    missing_predictors = if_any(all_of(core_vars), is.na),
    missing_group = case_when(
      missing_outcome & missing_predictors ~ "Both",
      missing_outcome ~ "Outcome only",
      missing_predictors ~ "Predictors only",
      TRUE ~ "Complete"
    )
  )

adults |>
  count(missing_group) |>
  mutate(Percent = 100 * n / sum(n)) |>
  knitr::kable(digits = 1,
               col.names = c("Missing data", "Observations", "%"))
```

| Missing data    | Observations |    % |
|:----------------|-------------:|-----:|
| Both            |          127 |  1.8 |
| Complete        |         6004 | 83.0 |
| Outcome only    |          667 |  9.2 |
| Predictors only |          437 |  6.0 |

Approximately 11% of adult observations have a missing outcome, and 7.8%
have at least one missing predictor, with overlap between these groups.
Complete-case analysis retains approximately 83% of the adult
observations.

To assess potential selection bias, the characteristics of observations
with and without a recorded depressive symptom outcome are compared.
Among observations with a recorded outcome, symptom prevalence is also
compared by whether the predictors are complete.

| Missing outcome |    N | Mean age | Mean income-to-poverty ratio | Mean sleep hours |
|:----------------|-----:|---------:|-----------------------------:|-----------------:|
| FALSE           | 6441 |    47.50 |                         2.99 |             6.90 |
| TRUE            |  794 |    44.51 |                         2.53 |             6.79 |

| Missing predictors |    N | Symptoms (%) |
|:-------------------|-----:|-------------:|
| FALSE              | 6004 |         21.1 |
| TRUE               |  437 |         26.3 |

Observations with missing outcomes are generally younger and have lower
recorded income-to-poverty ratios. Also, among observations with a
recorded outcome, symptom prevalence is higher among those excluded for
missing predictors (approximately 26%, compared with 21% among complete
cases). This suggests that complete cases may not be a random subset of
the available observations.

For simplicity, a complete-case approach is retained, and this is
acknowledged as a limitation.

``` r

analysis_data <- adults |>
  filter(!missing_outcome, !missing_predictors) |>
  droplevels()
```

### Depressive Symptom Frequency

| Depressed |    n | Percent |
|:----------|-----:|--------:|
| None      | 4739 |    78.9 |
| Several   |  903 |    15.0 |
| Most      |  362 |     6.0 |

Approximately 21% of complete-case observations report feeling down,
depressed, or hopeless at least several days during the reference
period.

### Depressive Symptoms by Sleep Duration, Physical Activity, and Income

The proportion of observations reporting depressive symptoms is examined
across the three main predictors. Sleep duration and income are
categorized for visualization only; continuous measurements are retained
for regression analysis.

![](project2_files/figure-html/unnamed-chunk-8-1.png)

![](project2_files/figure-html/unnamed-chunk-8-2.png)

![](project2_files/figure-html/unnamed-chunk-8-3.png)

Both short sleep duration and long sleep duration are associated with a
higher prevalence of depressive symptoms, suggesting that the
relationship may not be linear.

Individuals reporting recreational physical activity exhibit lower
symptom prevalence. A clear socioeconomic association is also observed:
approximately 35% of observations below the poverty threshold report
depressive symptoms, compared with 14% among those at or above four
times the poverty threshold.

These comparisons are unadjusted, and the three predictors may be
related to one another.

## Logistic Regression Analysis

### Unadjusted and Multivariable Logistic Regression

First, separate logistic regression models are fitted for each of the
three main predictors. The predictors are then included together in a
multivariable model, followed by adjustment for demographic
characteristics.

``` r

model_sleep <- glm(depressed_any ~ sleep_c, data = analysis_data,
                   family = binomial)
model_active <- glm(depressed_any ~ active, data = analysis_data,
                    family = binomial)
model_poverty <- glm(depressed_any ~ Poverty, data = analysis_data,
                     family = binomial)

model_mutual <- glm(depressed_any ~ sleep_c + active + Poverty,
                     data = analysis_data, family = binomial)

model_demo <- glm(depressed_any ~ sleep_c + active + Poverty +
                    age_c + Sex + Education + Race1,
                  data = analysis_data, family = binomial)
```

| Predictor | Unadjusted | Mutually adjusted | Demographically adjusted |
|:---|:---|:---|:---|
| Sleep (per hour) | 0.81 (0.78, 0.85) | 0.84 (0.80, 0.88) | 0.83 (0.79, 0.87) |
| Physically active (vs. inactive) | 0.61 (0.54, 0.70) | 0.74 (0.65, 0.84) | 0.75 (0.66, 0.87) |
| Income-to-poverty ratio (per unit) | 0.76 (0.73, 0.79) | 0.78 (0.75, 0.81) | 0.80 (0.76, 0.83) |

![](project2_files/figure-html/unnamed-chunk-10-1.png)

All three predictors remain negatively associated with depressive
symptoms after adjustment. The association with physical activity
exhibits the most attenuation, suggesting that part of the crude
association overlaps with other measured characteristics.

### Examination of Nonlinear Relationships

The logistic regression models above assume a linear relationship
between each continuous predictor and the log odds of reporting
depressive symptoms. However, the exploratory analysis suggests that
this assumption may not be appropriate for sleep duration.

A quadratic term and a natural cubic spline are considered for sleep
duration. Model fit is compared using the Akaike Information Criterion
(AIC) and, for nested models, the likelihood ratio test.

``` r

model_quad <- update(model_demo, . ~ . + I(sleep_c^2))
model_spline <- update(model_demo,
                       . ~ . - sleep_c + splines::ns(sleep_c, df = 4))

AIC(model_demo, model_quad, model_spline)
```

                 df      AIC
    model_demo   14 5877.643
    model_quad   15 5859.359
    model_spline 17 5855.819

``` r

anova(model_demo, model_quad, test = "Chisq")
```

    Analysis of Deviance Table

    Model 1: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1
    Model 2: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2)
      Resid. Df Resid. Dev Df Deviance  Pr(>Chi)
    1      5990     5849.6
    2      5989     5829.4  1   20.284 6.675e-06 ***
    ---
    Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1

The quadratic specification improves model fit substantially compared
with the linear specification. Although a spline allows greater
flexibility, a quadratic term is retained for its relative simplicity
and interpretability.

The linear logit assumption is also examined for age and
income-to-poverty ratio by adding quadratic terms individually.

``` r

model_age <- update(model_quad, . ~ . + I(age_c^2))
model_poverty_quad <- update(model_age, . ~ . + I(Poverty^2))

anova(model_quad, model_age, test = "Chisq")
```

    Analysis of Deviance Table

    Model 1: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2)
    Model 2: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2) + I(age_c^2)
      Resid. Df Resid. Dev Df Deviance  Pr(>Chi)
    1      5989     5829.4
    2      5988     5797.7  1   31.689 1.809e-08 ***
    ---
    Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1

``` r

anova(model_age, model_poverty_quad, test = "Chisq")
```

    Analysis of Deviance Table

    Model 1: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2) + I(age_c^2)
    Model 2: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2) + I(age_c^2) + I(Poverty^2)
      Resid. Df Resid. Dev Df Deviance Pr(>Chi)
    1      5988     5797.7
    2      5987     5796.3  1   1.3976   0.2371

A quadratic term for age improves fit and is retained for subsequent
analyses. In contrast, the quadratic income term provides little
additional improvement, and income is retained as a linear predictor on
the logit scale.

### Consideration for Additional Features

The models above account for a relatively limited set of
characteristics. Other social and health-related variables in the NHANES
dataset may be associated with both depressive symptoms and the three
main predictors. To explore whether the original estimates are sensitive
to additional adjustment, the following candidate variables are
considered: marital status, employment status, BMI, diabetes status,
smoking status, and survey cycle.

Rather than creating separate analyses for each variable, forward
stepwise selection is used to illustrate an approach to variable
selection. The main predictors, demographic adjustment variables, and
quadratic terms for sleep and age are retained in all models.

Note that variables such as `SleepTrouble`, `LittleInterest`, and
`DaysMentHlthBad` are not included as candidates because of their close
relationship to the outcome or to the sleep exposure.

Smoking status is constructed from `Smoke100` and `SmokeNow`. The latter
is only asked of participants reporting at least 100 lifetime
cigarettes, so missingness for participants below this threshold
reflects the questionnaire structure rather than an unavailable smoking
status.

``` r

expanded_candidates <- analysis_data |>
  mutate(
    SmokingStatus = case_when(
      Smoke100 == "No" ~ "Never or fewer than 100 cigarettes",
      Smoke100 == "Yes" & SmokeNow == "No" ~ "Former",
      Smoke100 == "Yes" & SmokeNow == "Yes" ~ "Current",
      TRUE ~ NA_character_
    ),
    across(c(MaritalStatus, Work, Diabetes, SmokingStatus, SurveyYr), factor)
  )

candidate_vars <- c("MaritalStatus", "Work", "BMI", "Diabetes",
                    "SmokingStatus", "SurveyYr")

expanded_candidates |>
  summarize(across(all_of(candidate_vars), ~sum(is.na(.x)))) |>
  pivot_longer(everything(), names_to = "Variable", values_to = "Missing")
```

    # A tibble: 6 × 2
      Variable      Missing
      <chr>           <int>
    1 MaritalStatus       2
    2 Work                0
    3 BMI                41
    4 Diabetes            0
    5 SmokingStatus       0
    6 SurveyYr            0

``` r

# All selection models must be compared on the same observations.
expanded_data <- expanded_candidates |>
  drop_na(all_of(candidate_vars)) |>
  droplevels()

nrow(expanded_data)
```

    [1] 5961

Only 43 additional observations are excluded relative to the initial
complete-case sample.

``` r

model_base <- glm(formula(model_age), data = expanded_data,
                  family = binomial)

model_full <- update(model_base,
                     . ~ . + MaritalStatus + Work + BMI + Diabetes +
                       SmokingStatus + SurveyYr)

model_selected <- step(
  model_base,
  scope = list(lower = formula(model_base), upper = formula(model_full)),
  direction = "forward",
  trace = 0
)

model_selected$anova |>
  as.data.frame() |>
  select(Step, Df, AIC) |>
  mutate(Step = if_else(is.na(Step) | Step == "", "Starting model", Step)) |>
  knitr::kable(digits = 2)
```

| Step             |  Df |     AIC |
|:-----------------|----:|--------:|
| Starting model   |  NA | 5791.75 |
| \+ MaritalStatus |  -5 | 5690.75 |
| \+ Work          |  -2 | 5640.00 |
| \+ SmokingStatus |  -2 | 5626.17 |
| \+ BMI           |  -1 | 5623.81 |
| \+ SurveyYr      |  -1 | 5623.20 |
| \+ Diabetes      |  -1 | 5623.08 |

Marital status and employment status provide the largest improvements in
model fit, followed by smoking status. BMI, survey cycle, and diabetes
contribute considerably smaller improvements. Under this procedure, all
six candidate variables are retained.

    # A tibble: 2 × 3
      Predictor                          `Starting model`  `All candidates`
      <chr>                              <chr>             <chr>
    1 Physically active (vs. inactive)   0.78 (0.68, 0.89) 0.79 (0.68, 0.91)
    2 Income-to-poverty ratio (per unit) 0.79 (0.75, 0.83) 0.87 (0.82, 0.91)

The estimated association with income attenuates with additional
adjustment, but remains negative. The physical activity association also
remains negative. This highlights that associations can depend on which
social and health characteristics are included in the model.

### Interaction Between Physical Activity and Income

Given the relationship between socioeconomic circumstances and both
physical activity and mental health, an interaction between physical
activity and income-to-poverty ratio is explored.

``` r

model_interaction <- update(model_selected, . ~ . + active:Poverty)

anova(model_selected, model_interaction, test = "Chisq")
```

    Analysis of Deviance Table

    Model 1: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2) + I(age_c^2) + MaritalStatus + Work +
        SmokingStatus + BMI + SurveyYr + Diabetes
    Model 2: depressed_any ~ sleep_c + active + Poverty + age_c + Sex + Education +
        Race1 + I(sleep_c^2) + I(age_c^2) + MaritalStatus + Work +
        SmokingStatus + BMI + SurveyYr + Diabetes + active:Poverty
      Resid. Df Resid. Dev Df Deviance Pr(>Chi)
    1      5933     5567.1
    2      5932     5559.5  1   7.5922 0.005862 **
    ---
    Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1

``` r

AIC(model_selected, model_interaction)
```

                      df      AIC
    model_selected    28 5623.084
    model_interaction 29 5617.492

The interaction improves model fit. The following visualization compares
the conditional odds ratio for activity calculated at selected
income-to-poverty ratios. Its confidence interval accounts for the
covariance between the main activity coefficient and the interaction
coefficient.

![](project2_files/figure-html/unnamed-chunk-17-1.png)

The negative association between physical activity and depressive
symptoms is more pronounced at lower income levels. This suggests that
the behavioral and socioeconomic associations may not operate
independently. Though, this exploratory finding should not be
interpreted as evidence that physical activity interventions are more
effective among lower-income individuals.

### Model Fit

The discrimination and calibration of the final logistic regression
model, including the interaction between physical activity and income,
are examined.

Discrimination is assessed using the area under the ROC curve (AUC),
which measures how well the model distinguishes between individuals with
and without depressive symptoms.

    [1] 0.711

The final model has an AUC of approximately 0.71, indicating moderate
discrimination.

Calibration is assessed by grouping observations into deciles of
predicted probability and comparing the mean predicted probability with
the observed proportion of individuals reporting depressive symptoms.

![](project2_files/figure-html/unnamed-chunk-19-1.png)

The predicted probabilities are generally consistent with the observed
proportions, although some deviations are observed among higher-risk
groups.

Note that both discrimination and calibration are assessed using the
same data on which the model was fitted. Therefore, these results may
lean towards being more optimistic.

## Summary of Findings

This analysis examined the relationship between sleep duration, physical
activity, and income-to-poverty ratio and self-reported depressive
symptoms in the NHANES dataset.

All three predictors exhibited negative associations with depressive
symptoms in the initial logistic regression models. Additional
adjustment for demographic, social, and physical health characteristics
attenuated these associations, particularly for income.

The analysis also identified a nonlinear relationship between sleep
duration and depressive symptoms, illustrating the limitations of
assuming a linear relationship on the logit scale. Furthermore, the
negative association between physical activity and depressive symptoms
was more pronounced at lower income levels.

## Discussion and Limitations

### Methodological Limitations

The findings should be interpreted with several limitations in mind.

- The data are cross-sectional, and the temporal relationships between
  variables cannot be established. Depressive symptoms may influence
  sleep, physical activity, and income rather than only being influenced
  by these factors.
- Complete-case analysis excludes approximately 17% of adult
  observations before additional feature selection. Individuals excluded
  due to missing predictors exhibit higher observed symptom prevalence,
  raising concerns about potential selection bias.
- The outcome captures a single self-reported depressive symptom rather
  than a clinical diagnosis of depression. The predictors also have
  measurement limitations.
- The NHANES dataset used in this analysis was resampled for educational
  purposes and contains repeated participant IDs. Conventional
  statistical inference does not account for this dependence or the
  original complex survey design.

### Comparison with Existing Literature

The observed associations are generally consistent with existing
research.

In a meta-analysis of prospective studies, Zhai et al.
([2015](#ref-Zhai2015)) found elevated depression risk associated with
both short and long sleep duration, consistent with the nonlinear
relationship explored in this analysis.

Similarly, Schuch et al. ([2018](#ref-Schuch2018)) found a negative
association between physical activity and incident depression. The
interaction between physical activity and income identified in this
analysis warrants further investigation but should not be interpreted as
evidence of differences in the effectiveness of physical activity
interventions across income levels.

Finally, Ridley et al. ([2020](#ref-Ridley2020)) reviewed evidence of
bidirectional causal relationships between poverty and mental illness.
The observed association between income and depressive symptoms
highlights the relevance of socioeconomic circumstances to mental
health.

## Conclusion

This project highlights the importance of considering behavioral and
socioeconomic circumstances together when examining mental health
outcomes. It also demonstrates how covariate adjustment, nonlinear
specifications, and interaction terms can influence the interpretation
of relationships in regression models.

Future research incorporating longitudinal data, more comprehensive
measures of depression, and appropriate survey-design methods could
provide a more rigorous assessment of these relationships.

Ultimately, this analysis illustrates the value of examining both
behavioral and socioeconomic correlates of mental health while
recognizing the limitations of observational data.

## References

National Center for Health Statistics. n.d. *National Health and
Nutrition Examination Survey*.
<https://www.cdc.gov/nchs/nhanes/index.html>.

Ridley, Matthew, Gautam Rao, Frank Schilbach, and Vikram Patel. 2020.
“Poverty, Depression, and Anxiety: Causal Evidence and Mechanisms.”
*Science* 370 (6522): eaay0214.
<https://doi.org/10.1126/science.aay0214>.

Schuch, Felipe B., Davy Vancampfort, Joseph Firth, et al. 2018.
“Physical Activity and Incident Depression: A Meta-Analysis of
Prospective Cohort Studies.” *American Journal of Psychiatry* 175 (7):
631–48. <https://doi.org/10.1176/appi.ajp.2018.17111194>.

Zhai, Long, Hua Zhang, and Dongfeng Zhang. 2015. “Sleep Duration and
Depression Among Adults: A Meta-Analysis of Prospective Studies.”
*Depression and Anxiety* 32 (9): 664–70.
<https://doi.org/10.1002/da.22386>.
