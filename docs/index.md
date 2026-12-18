# BST260 Final Project: Exploring Factors Associated with Mental Health Outcomes

**Author:** Tae Kwak

## Project Overview

Mental health outcomes are shaped by a wide range of behavioral,
socioeconomic, environmental, and policy-level factors. Understanding
the relationships between these factors and mental health outcomes can
help inform public health research, interventions, and policy decisions.

This project explores two research questions using publicly available
datasets and statistical methods covered in BST260. The first examines
mental health outcomes from a population-level and policy perspective,
while the second examines individual-level behavioral and socioeconomic
factors.

Full proposal and methodology can be found on the Proposal page.

## Proposal 1: Firearm Legislation and Suicide Mortality

### Research Objective

Examine whether state-level firearm purchase waiting-period laws are
associated with differences in firearm suicide mortality rates across
U.S. states over time.

### Data Sources

- [RAND State Firearm Law
  Database](https://www.rand.org/research/gun-policy/law-navigator.html)
- [CDC WONDER Underlying Cause of Death
  Database](https://wonder.cdc.gov/deaths-by-underlying-cause.html)

The objective is to characterize observed associations between firearm
legislation and suicide mortality.

### Key Finding

States with firearm waiting-period laws had substantially lower firearm
suicide rates in unadjusted comparisons. However, this association was
considerably attenuated and was no longer statistically significant
after accounting for state and year fixed effects. The findings
highlight the importance of confounding in observational policy research
and the limitations of relying on a relatively small number of
legislative transitions.

## Proposal 2: Correlates of Depressive Symptoms in NHANES

### Research Objective

Examine how sleep duration, recreational physical activity, and
household income relative to the poverty threshold are associated with
self-reported depressive symptoms among adults, after accounting for
demographic characteristics.

### Data Sources

- [National Health and Nutrition Examination Survey (NHANES) R
  Package](https://cran.r-project.org/package=NHANES)

The proposed analysis uses data derived from the 2009–2012 NHANES
surveys, focusing on adults aged 20 years or older.

The primary outcome is self-reported depressive symptoms, rather than a
clinical diagnosis of depression.

### Key Finding

Sleep duration, recreational physical activity, and income-to-poverty
ratio were associated with depressive symptoms among adults in the
NHANES dataset. The analysis identified a nonlinear association with
sleep duration and evidence of an interaction between income-to-poverty
ratio and recreational physical activity. The final logistic regression
model demonstrated moderate discrimination, with an AUC of approximately
0.71.
