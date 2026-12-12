# Final Project 1: Firearm Legislation and Suicide Mortality

## Background and research question

*Note the content in this background section is the same as the text in
the proposal page*

Firearms are used in a substantial share of suicide deaths in the United
States, and attempts involving firearms are particularly likely to be
fatal. Previous research has identified associations between firearm
availability and suicide mortality ([RAND Corporation
2018](#ref-RAND2018)). More specifically, research has suggested that
firearm purchase waiting-period laws may be associated with reductions
in firearm suicide mortality, although findings vary across model
specifications ([Luca et al. 2017](#ref-Luca2017)).

I am interested in whether a similar association can be observed when
examining state-level firearm legislation and suicide mortality.
Specifically, I plan to focus on firearm purchase waiting-period laws,
which may influence how readily firearms can be obtained.

**Research question:** Is the presence of a state firearm purchase
waiting-period law associated with lower firearm suicide mortality rates
across U.S. states?

Note that the interpretation of this analysis is expected to be limited
by potential confounding and limited data. The RAND legislation and CDC
mortality datasets do not directly provide several potentially relevant
state-level socioeconomic and contextual variables. While these could
potentially be obtained from additional sources, the scope of the
analysis will focus on the data at hand and will look to highlight the
difficulty of evaluating such relationships using limited observational
data.

## Data Preparation - CDC Mortality Data

First, **CDC mortality data** ([Centers for Disease Control and
Prevention, n.d.](#ref-CDCWONDER)) is prepared. From the CDC Wonder
website, annual state level data on the age-adjusted firearm suicide
death rate per 100,000 people (ICD-10 codes X72–X74) were downloaded as
two separate tsv files.

They were merged into one rda file, encompassing 1999 to 2024. Exact R
code used to pull together the mortality data can be found in
cdcmortality_prep.R in this repository.

## Exploratory Data Analysis / Feature Engineering

``` r

library(tidyverse)
#working directory from vignette folder
load("../data/gunleg.rda") 
load("../data/mortality.rda")
```

### RAND Gun Legislature Data

In this analysis, legislature with Law.Class of “waiting period” will be
the focus.

``` r

gunleg |>
  count(Law.Class, sort = TRUE)
```

                                           Law.Class   n
    1                                    minimum age 378
    2                              background checks 265
    3                           prohibited possessor 243
    4                     firearm sales restrictions 159
    5              carrying a concealed weapon (ccw) 142
    6                                castle doctrine 123
    7                                 waiting period 111
    8                 firearms in college/university  81
    9                  local laws preempted by state  64
    10                            permit to purchase  46
    11                                    open carry  42
    12                                dealer license  41
    13                             child access laws  39
    14 firearm removal at scene of domestic violence  36
    15 required reporting of lost or stolen firearms  34
    16                          untraceable firearms  26
    17                                  registration  23
    18                               gun trafficking  22
    19                      safety training required  16
    20         firearms in K-12 educational settings  11

``` r

waiting_laws <- gunleg |>
  filter(Law.Class == "waiting period")
```

There are three subtypes of waiting periods.

- Waiting Periods (De Facto): An indirect waiting period created by a
  state’s permit-to-purchase or licensing system rather than a
  standalone point-of-sale waiting law.

- General: An explicit, statutory “cooling-off” period enacted by a
  state.

- Federal: Represents the federal baseline rather than an independent
  state-level restriction. Since the National Instant Criminal
  Background Check System (NICS) launched in November 1998, the
  historical 5-day federal Brady waiting period expired. Under current
  federal law, if NICS background check returns an immediate “Proceed”
  response (which happens in a few minutes for roughly 70% to 90% of
  checks), a licensed dealer can transfer the firearm right away in
  absence of stricter state law.

Given the “softness” of federal definition and the analysis goal of
understanding state-level policy variations, this analysis will exclude
federal waiting-period provisions.

``` r

waiting_laws |>
  count(Law.Class.Subtype)
```

                                Law.Class.Subtype  n
    1 Waiting Periods: De facto (permit required) 25
    2                                     federal 38
    3                                     general 48

``` r

# Filtering down to relevant legislatures
waiting_state <- gunleg |>
  filter(
    Law.Class == "waiting period",
    Law.Class.Subtype %in% c(
      "general",
      "Waiting Periods: De facto (permit required)"
    )
  )
```

The following is the state breakdown of historical legislative records -
though further transformation is required to parse out which states had
active waiting period laws in certain years.

``` r

waiting_state |>
  group_by(State) |>
  summarize(
    general = sum(Law.Class.Subtype == "general"),
    defacto = sum(
      Law.Class.Subtype ==
        "Waiting Periods: De facto (permit required)"
    )
  ) |>
  arrange(State)
```

    # A tibble: 28 × 3
       State                general defacto
       <chr>                  <int>   <int>
     1 Alabama                    2       0
     2 California                 4       0
     3 Colorado                   1       0
     4 Connecticut                6       2
     5 District of Columbia       3       2
     6 Florida                    2       0
     7 Hawaii                     3       4
     8 Illinois                   3       2
     9 Indiana                    2       0
    10 Iowa                       0       2
    # ℹ 18 more rows

### Transformation of Legislative Data

The RAND dataset contains historical legislative records rather than
annual indicators of legislative status. To merge this dataset with the
CDC mortality data, it must be transformed into a state-year dataset
indicating whether a waiting-period law was in effect in each state
during each year.

First, the types of legislative changes are examined for each
waiting-period subtype.

``` r

waiting_state |>
  count(Law.Class.Subtype, Type.of.Change)
```

                                Law.Class.Subtype Type.of.Change  n
    1 Waiting Periods: De facto (permit required)      Implement 19
    2 Waiting Periods: De facto (permit required)         Modify  2
    3 Waiting Periods: De facto (permit required)         Repeal  4
    4                                     general      Implement 26
    5                                     general         Modify 14
    6                                     general         Repeal  8

The effective and supersession dates of each legislative provision are
constructed from their respective year, month, and day variables. These
dates will be used to determine the period during which each provision
was in effect.

``` r

waiting_state <- waiting_state |>
  mutate(
    effective_date = lubridate::make_date(
      Effective.Date.Year,
      Effective.Date.Month,
      Effective.Date.Day
    ),
    supersession_date = lubridate::make_date(
      Supersession.Date.Year,
      Supersession.Date.Month,
      Supersession.Date.Day
    )
  )
```

### Construction of State-Year Legislative Indicators

To align the legislative data with the mortality data, a state-year
dataset is constructed covering all 50 U.S. states from 1999 to 2024.
Legislative status is assessed as of December 31 of each year.

``` r

law_panel <- expand_grid(
  state = state.name,
  year = 1999:2024
) |>
  mutate(
    reference_date = lubridate::make_date(year, 12, 31)
  )

head(law_panel)
```

    # A tibble: 6 × 3
      state    year reference_date
      <chr>   <int> <date>
    1 Alabama  1999 1999-12-31
    2 Alabama  2000 2000-12-31
    3 Alabama  2001 2001-12-31
    4 Alabama  2002 2002-12-31
    5 Alabama  2003 2003-12-31
    6 Alabama  2004 2004-12-31    

Legislative records classified as implementations or modifications are
retained as potentially active provisions. Records representing repeals
are excluded.

A provision is considered active if its effective date is on or before
the reference date and its supersession date is either after the
reference date or not recorded.

``` r

active_provisions <- waiting_state |>
  filter(Type.of.Change %in% c("Implement", "Modify"))
```

Separate binary indicators are constructed for general and de facto
waiting periods. A combined indicator captures the presence of either
type of waiting-period law.

``` r

law_panel <- law_panel |>
  rowwise() |>
  mutate(
    waiting_general = as.integer(
      any(
        active_provisions$State == state &
        active_provisions$Law.Class.Subtype == "general" &
        active_provisions$effective_date <= reference_date &
        (
          is.na(active_provisions$supersession_date) |
          active_provisions$supersession_date > reference_date
        )
      )
    ),
    waiting_defacto = as.integer(
      any(
        active_provisions$State == state &
        active_provisions$Law.Class.Subtype ==
          "Waiting Periods: De facto (permit required)" &
        active_provisions$effective_date <= reference_date &
        (
          is.na(active_provisions$supersession_date) |
          active_provisions$supersession_date > reference_date
        )
      )
    ),
    waiting_any = as.integer(
      waiting_general == 1 | waiting_defacto == 1
    )
  ) |>
  ungroup() |>
  select(-reference_date)

head(law_panel)
```

    # A tibble: 6 × 5
      state    year waiting_general waiting_defacto waiting_any
      <chr>   <int>           <int>           <int>       <int>
    1 Alabama  1999               1               0           1
    2 Alabama  2000               0               0           0
    3 Alabama  2001               0               0           0
    4 Alabama  2002               0               0           0
    5 Alabama  2003               0               0           0
    6 Alabama  2004               0               0           0

The following visualization illustrates the number of states with each
type of waiting-period law over the study period.

![](project1_files/figure-html/unnamed-chunk-10-1.png)

### Merging Mortality and Legislative Data

The CDC mortality data and transformed RAND legislative data are merged
by state and year, resulting in a longitudinal dataset covering all 50
U.S. states from 1999 to 2024.

``` r

analysis_data <- mortality |>
  left_join(
    law_panel,
    by = c("state", "year"),
    relationship = "one-to-one"
  )
```

Two state-year observations (Rhode Island in 2003 and 2005) have
age-adjusted firearm suicide mortality rates classified as unreliable by
the CDC. These observations are excluded.

``` r

analysis_data <- analysis_data |>
  filter(!is.na(age_adjusted_rate))
```

An additional categorical variable is constructed to distinguish between
states with general waiting periods, de facto waiting periods, both
types of waiting periods, and neither.

``` r

analysis_data <- analysis_data |>
  mutate(
    waiting_type = case_when(
      waiting_general == 1 & waiting_defacto == 1 ~ "Both",
      waiting_general == 1 ~ "General only",
      waiting_defacto == 1 ~ "De facto only",
      TRUE ~ "Neither"
    ),
    waiting_type = factor(
      waiting_type,
      levels = c(
        "Neither",
        "General only",
        "De facto only",
        "Both"
      )
    )
  )
```

## Exploratory Analysis of Firearm Suicide Mortality

### Mortality by Waiting-Period Law Status

First, age-adjusted firearm suicide mortality rates are compared between
state-year observations with and without waiting-period laws. Both
general and de facto waiting periods are included in the definition of
waiting-period legislation.

``` r

analysis_data |>
  group_by(waiting_any) |>
  summarize(
    n = n(),
    mean_rate = mean(age_adjusted_rate),
    sd_rate = sd(age_adjusted_rate),
    median_rate = median(age_adjusted_rate),
    min_rate = min(age_adjusted_rate),
    max_rate = max(age_adjusted_rate)
  ) |>
  mutate(across(where(is.numeric), ~ round(.x, 2))) |>
  knitr::kable(
    col.names = c(
      "Waiting Period", "N", "Mean", "SD",
      "Median", "Min", "Max"
    )
  )
```

| Waiting Period |   N | Mean |   SD | Median |  Min |   Max |
|---------------:|----:|-----:|-----:|-------:|-----:|------:|
|              0 | 911 | 9.07 | 3.00 |   8.87 | 1.29 | 22.75 |
|              1 | 387 | 4.76 | 2.19 |   4.47 | 1.52 | 14.28 |

The distribution of mortality rates is visualized to further examine the
differences between state-years with and without waiting-period laws.

![](project1_files/figure-html/unnamed-chunk-15-1.png)

### Mortality by Waiting-Period Subtype

To further explore whether the observed relationship differs by type of
legislation, mortality rates are compared across four waiting-period
classifications.

![](project1_files/figure-html/unnamed-chunk-16-1.png)

### Temporal Trends in Firearm Suicide Mortality

Annual mean state-level mortality rates are compared between states with
and without waiting-period laws to examine whether the observed
association is consistent over time.

![](project1_files/figure-html/unnamed-chunk-17-1.png)

The exploratory analysis *suggests* a substantial negative association
between the presence of firearm purchase waiting-period laws and firearm
suicide mortality. This pattern appears to persist across the study
period.

**However, states with and without waiting-period laws may differ
systematically in characteristics such as firearm ownership,
socioeconomic conditions, urbanization, and other firearm legislation.**
As such, these descriptive comparisons alone are ***insufficient*** to
isolate the association between waiting-period legislation and firearm
suicide mortality.

### Exploratory Difference-in-Differences Analysis

An exploratory difference-in-differences (DiD) analysis is therefore
conducted to examine whether changes in firearm suicide mortality
following the implementation or repeal of waiting-period laws differ
from contemporaneous changes among states that maintained their
legislative status.

- For states that repealed waiting-period laws, the comparison group
  consists of states that maintained waiting-period laws throughout the
  study period.

- For states that implemented waiting-period laws, the comparison group
  consists of states that never had such laws during the study period.

The year of legislative transition is excluded because legislation may
have been effective for only part of that calendar year.

The repeal analysis includes Missouri, South Dakota, Wisconsin, and
Iowa, each of which has at least three full years of mortality data
before and after repeal. Washington is excluded because of its multiple
legislative transitions.

The implementation analysis includes Colorado and Vermont. Because
implementations occurred recently, only one full post-implementation
year is available for these states.

``` r

# Identify states with consistent legislative status

state_history <- law_panel |>
  group_by(state) |>
  summarize(
    min_status = min(waiting_any),
    max_status = max(waiting_any),
    .groups = "drop"
  )

always_waiting <- state_history |>
  filter(min_status == 1, max_status == 1) |>
  pull(state)

never_waiting <- state_history |>
  filter(min_status == 0, max_status == 0) |>
  pull(state)
```

For each legislative transition, mortality data are extracted for the
transitioning state and its corresponding comparison group.

``` r

prepare_did <- function(target_state, transition_year,
                        transition_type, post_years) {

  if (transition_type == "Repeal") {
    controls <- always_waiting
  } else {
    controls <- never_waiting
  }

  analysis_data |>
    filter(
      state %in% c(target_state, controls),
      year >= transition_year - 3,
      year <= transition_year + post_years,
      year != transition_year,
      !is.na(age_adjusted_rate)
    ) |>
    group_by(state) |>
    filter(n_distinct(year) == 3 + post_years) |>
    ungroup() |>
    mutate(
      transition_state = target_state,
      transition_type = transition_type,
      transition_year = transition_year,
      relative_year = year - transition_year,
      group = if_else(
        state == target_state,
        "Transition",
        "Comparison"
      ),
      period = if_else(
        year < transition_year,
        "Pre",
        "Post"
      )
    )
}
```

The function is applied to each of the six selected legislative
transitions.

``` r

did_data <- bind_rows(
  prepare_did("Missouri", 2007, "Repeal", 3),
  prepare_did("South Dakota", 2009, "Repeal", 3),
  prepare_did("Wisconsin", 2015, "Repeal", 3),
  prepare_did("Iowa", 2021, "Repeal", 3),
  prepare_did("Colorado", 2023, "Implementation", 1),
  prepare_did("Vermont", 2023, "Implementation", 1)
)
```

#### Difference-in-Differences Estimates

Mean mortality rates before and after each legislative transition are
calculated for the transitioning state and its comparison group. The
difference-in-differences estimate represents the change in mortality in
the transitioning state beyond the change observed in its comparison
group.

| State | Transition | Year | Pre | Post | State Change | Comparison Change | DiD Estimate |
|:---|:---|---:|---:|---:|---:|---:|---:|
| Colorado | Implementation | 2023 | 11.37 | 11.14 | -0.23 | 0.00 | -0.24 |
| Vermont | Implementation | 2023 | 9.91 | 7.92 | -1.99 | 0.00 | -1.99 |
| Missouri | Repeal | 2007 | 7.11 | 7.47 | 0.36 | 0.20 | 0.16 |
| South Dakota | Repeal | 2009 | 7.59 | 7.90 | 0.31 | 0.33 | -0.02 |
| Wisconsin | Repeal | 2015 | 6.31 | 7.10 | 0.79 | 0.07 | 0.72 |
| Iowa | Repeal | 2021 | 7.31 | 8.69 | 1.37 | 0.45 | 0.92 |

![](project1_files/figure-html/unnamed-chunk-22-1.png)

#### Examination of Mortality Trends

A key assumption of difference-in-differences analysis is the parallel
trends assumption. In the absence of the legislative change, the
transitioning state and comparison states are assumed to have
experienced similar changes in mortality over time.

Mortality trajectories before and after each legislative transition are
visualized to assess the plausibility of this assumption.

![](project1_files/figure-html/unnamed-chunk-23-1.png)

Among the four states that repealed waiting-period laws, three
experienced greater increases in firearm suicide mortality than their
respective comparison groups, with the largest differences observed in
Iowa and Wisconsin. South Dakota experienced a similar increase in
mortality to its comparison group, resulting in a
difference-in-differences estimate close to zero.

Both states that implemented waiting-period laws experienced relative
decreases in mortality, although the magnitude of the difference was
substantially larger in Vermont than in Colorado. Overall, five of the
six comparisons yielded estimates directionally consistent with the
hypothesized negative association between waiting-period legislation and
firearm suicide mortality.

However, there are several limitations. The mortality trajectories
reveals noticeable year-to-year variability and differences in
pre-transition trends, making it difficult to assume the plausibility of
the parallel trends assumption. Additionally, the implementation
analysis includes only one full year of post-transition data, limiting
the assessment of longer-term associations.

Other concurrent legislative changes and time-varying state-level
characteristics may also influence the observed differences.
Consequently, these findings are interpreted as exploratory comparisons
rather than conclusive, causal estimates of the effects of
waiting-period legislation.

## Regression Analysis

### Unadjusted Linear Regression

A simple linear regression model is first fitted to quantify the
unadjusted association between waiting-period legislation and firearm
suicide mortality.

The dependent variable is the age-adjusted firearm suicide mortality
rate per 100,000 people, and the independent variable is a binary
indicator of whether either a general or de facto waiting-period law was
in effect.

``` r

model1 <- lm(
  age_adjusted_rate ~ waiting_any,
  data = analysis_data
)

summary(model1)
```

    Call:
    lm(formula = age_adjusted_rate ~ waiting_any, data = analysis_data)

    Residuals:
        Min      1Q  Median      3Q     Max
    -7.7818 -1.8808 -0.2418  1.6167 13.6782

    Coefficients:
                Estimate Std. Error t value Pr(>|t|)
    (Intercept)  9.07182    0.09209   98.51   <2e-16 ***
    waiting_any -4.30851    0.16865  -25.55   <2e-16 ***
    ---
    Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1

    Residual standard error: 2.779 on 1296 degrees of freedom
    Multiple R-squared:  0.3349,    Adjusted R-squared:  0.3344
    F-statistic: 652.6 on 1 and 1296 DF,  p-value: < 2.2e-16

``` r

confint(model1)
```

                    2.5 %    97.5 %
    (Intercept)  8.891163  9.252482
    waiting_any -4.639373 -3.977656

The unadjusted linear regression model identifies a significant negative
association between waiting-period legislation and firearm suicide
mortality. On average, state-years with waiting-period legislation
exhibit approximately 4.31 fewer firearm suicide deaths per 100,000
people compared with those without such legislation.

However, as mentioned in earlier simple exploration, **the model does
not account for potential confounding factors**. Therefore, the observed
association should not be interpreted as a causal effect of
waiting-period legislation.

An additional limitation is the **violation of the independence
assumption**. Because the dataset contains repeated annual observations
of the same states, mortality rates within each state may be correlated
over time.

### Adjustment for Temporal Trends

Firearm suicide mortality may change over time due to factors unrelated
to waiting-period legislation, such as national economic conditions,
changes in mental health, and broader firearm purchasing trends.

To account for common temporal trends, year is included as a categorical
explanatory variable, allowing the baseline mortality rate to differ
across years without assuming a linear relationship between year and
mortality.

``` r

model2 <- lm(
  age_adjusted_rate ~ waiting_any + factor(year),
  data = analysis_data
)
```

### Adjustment for State-Level Differences

As discussed multiples times, state-level differences may confound the
observed relationship between waiting-period legislation and firearm
suicide mortality.

Although additional state-level covariates are not available in this
analysis, state fixed effects are incorporated to account for
time-invariant differences between states. Together with year fixed
effects, this approach allows the association to be estimated primarily
using within-state changes in legislative status while accounting for
common temporal trends.

``` r

model3 <- lm(
  age_adjusted_rate ~ waiting_any +
    factor(year) + factor(state),
  data = analysis_data
)
```

### Comparison of Regression Models

The estimated association between waiting-period legislation and firearm
suicide mortality is compared across the three model specifications to
assess how the association changes with the inclusion of year and state
fixed effects.

| Model                        | Estimate |    SE | Lower 95% CI | Upper 95% CI | P-value |
|:-----------------------------|---------:|------:|-------------:|-------------:|--------:|
| Unadjusted                   |   -4.309 | 0.169 |       -4.639 |       -3.978 |    0.00 |
| Year fixed effects           |   -4.208 | 0.164 |       -4.529 |       -3.886 |    0.00 |
| State and year fixed effects |   -0.245 | 0.157 |       -0.554 |        0.064 |    0.12 |

![](project1_files/figure-html/unnamed-chunk-28-1.png)

Adjustment for year fixed effects resulted in only a modest change in
the estimated association between waiting-period legislation and firearm
suicide mortality. However, the inclusion of state fixed effects
substantially reduced the magnitude of the association.

This finding is consistent with the assumption that the difference in
mortality rates observed in the unadjusted analysis reflects underlying
differences between states with and without waiting-period legislation,
rather than legislation alone. It highlights the importance of
accounting for potential confounding when interpreting associations
derived from observational data.

### Limitations of Fixed-Effects Estimation

State fixed effects account only for time-invariant state
characteristics, and year fixed effects account for temporal changes
common across states. Time-varying state-level confounders remain
unaccounted for.

Also, state fixed effects account for time-invariant differences between
states, the estimation of the waiting-period coefficient relies
primarily on within-state changes in legislative status. Therefore, the
number of states experiencing legislative changes during the study
period becomes important.

| Legislative History | States | Percentage |
|:--------------------|-------:|-----------:|
| Always present      |     11 |         22 |
| Changed status      |     11 |         22 |
| Never present       |     28 |         56 |

Despite the relatively large number of state-year observations, only 11
of the 50 states experienced a change in waiting-period status during
the study period. Furthermore, six of the twelve observed legislative
transitions occurred in 2023 or 2024, limiting the availability of
mortality data after transition.

While states without legislative changes contribute to the estimation of
common temporal trends, they do not provide direct within-state
variation in legislative status. Consequently, the estimate may be
sensitive to mortality trends in a relatively small number of states.

Although state fixed effects account for potential confounding, there is
limited amount of legislative variation available to identify the
association of interest. Therefore, the attenuated association observed
in the adjusted model should not be interpreted as evidence that
waiting-period legislation has no association with firearm suicide
mortality.

## Summary of Findings

This analysis examined the association between firearm purchase
waiting-period legislation and firearm suicide mortality across 50 U.S.
states from 1999 to 2024, using publicly available data from RAND and
CDC WONDER.

The exploratory analysis and unadjusted regression identified a
substantial negative association between the presence of waiting-period
laws and firearm suicide mortality. States with waiting-period
legislation generally exhibited lower mortality rates throughout the
study period.

The exploratory difference-in-differences analysis provided additional
support into this relationship - though, the magnitude of these
differences varied across states. Three of the four states that repealed
waiting-period laws experienced greater increases in mortality relative
to their comparison groups, while both states that implemented
waiting-period laws experienced relative decreases.

That said, incorporating state fixed effects substantially attenuated
the observed association. This finding is consistent with the
possibility that underlying differences between states account for a
substantial portion of the association observed in the unadjusted
analysis, although the adjusted model also relies on a more limited
source of legislative variation.

## Discussion and Limitations

### Methodological Limitations

The findings highlight the challenges of evaluating public health
policies using observational data. Although the inclusion of state and
year fixed effects attempts to account for time-invariant state
characteristics and common temporal trends, several important
limitations remain.

The analysis does not explicitly account for time-varying state-level
characteristics, such as firearm ownership, socioeconomic conditions,
access to mental healthcare, demographic changes, and concurrent firearm
legislation. These factors may confound the relationship between
waiting-period legislation and firearm suicide mortality.

Also, despite having nearly 1,300 state-year observations, only 11
states experienced a change in waiting-period status during the study
period. Consequently, the fixed-effects estimate relies heavily on
legislative changes occurring in a relatively small number of states.
Many of these changes also occurred toward the end of the study period,
limiting the availability of post-transition mortality data.

The exploratory difference-in-differences analyses rely on the parallel
trends assumption, which is difficult to justify confidently given the
observed variability and differences in pre-transition mortality trends.
The implementation analysis is particularly limited by the availability
of only one full year of post-implementation data.

Finally, repeated annual observations within states may violate the
independence assumption of ordinary linear regression. Conventional
standard errors may therefore underestimate statistical uncertainty,
warranting caution when interpreting confidence intervals and
statistical significance.

### Comparison with Existing Literature

The attenuation of the estimated association following adjustment for
state fixed effects should not be interpreted as evidence against
existing literature on waiting-period legislation.

RAND’s review of the existing literature identifies moderate evidence
that waiting-period laws may reduce firearm suicide mortality and
limited evidence that they may reduce overall suicide mortality ([RAND
Corporation 2026](#ref-RANDWaiting2026)).

In particular, ([Edwards et al. 2018](#ref-Edwards2018)) found that
firearm purchase delays, including both explicit waiting periods and
delays imposed through licensing requirements, were associated with
reductions in firearm suicide mortality of approximately 2–5%.
Similarly, ([Luca et al. 2017](#ref-Luca2017)) identified evidence of a
negative association between waiting-period laws and firearm suicide
mortality.

Both studies employed state and year fixed-effects models but
incorporated additional methodological components not included in this
analysis, such as demographic and socioeconomic covariates,
background-check policies, population weighting, and log-transformed
mortality rates. The longer historical period examined by Luca et
al. also provided additional legislative variation.

## Conclusion

Rather than contradicting existing research suggesting that
waiting-period laws may reduce firearm suicide mortality, this analysis
illustrates the difficulty of independently evaluating such
relationships using limited observational data.

In other words, this analysis should be regarded as a more limited
exploratory investigation of a similar research question rather than a
direct replication or reassessment of these studies.

Future research incorporating more comprehensive state-level covariates,
longer historical and post-transition observation periods, and
statistical methods better suited to longitudinal policy evaluation
could provide a more rigorous assessment of this relationship.

Ultimately, this project demonstrates the importance of looking beyond
observed associations, critically evaluating statistical assumptions,
and recognizing the limitations of both the available data and the
analytical methods when drawing conclusions with potential public health
implications.

## References

Centers for Disease Control and Prevention. n.d. *CDC WONDER: Underlying
Cause of Death Database*.
<https://wonder.cdc.gov/deaths-by-underlying-cause.html>.

Edwards, Griffin, Erik Nesson, Joshua J. Robinson, and Fredrick Vars.
2018. “Looking down the Barrel of a Loaded Gun: The Effect of Mandatory
Handgun Purchase Delays on Homicide and Suicide.” *The Economic Journal*
128 (616): 3117–40. <https://doi.org/10.1111/ecoj.12567>.

Luca, Michael, Deepak Malhotra, and Christopher Poliquin. 2017. “Handgun
Waiting Periods Reduce Gun Deaths.” *Proceedings of the National Academy
of Sciences* 114 (46): 12162–65.
<https://doi.org/10.1073/pnas.1619896114>.

RAND Corporation. 2018. *The Relationship Between Firearm Availability
and Suicide*.
<https://www.rand.org/research/gun-policy/analysis/essays/firearm-availability-suicide.html>.

RAND Corporation. 2026. *Effects of Waiting Periods on Suicide*.
<https://www.rand.org/research/gun-policy/analysis/waiting-periods/suicide.html>.
