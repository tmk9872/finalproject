library(tidyverse)

mortality_early <- read_tsv(
  "data-raw/firearm_suicide_1999_2020.tsv",
  col_types = cols(.default = col_character()),
  na = c("", "NA", "Unreliable", "Suppressed"),
  n_max = 1122
)

mortality_late <- read_tsv(
  "data-raw/firearm_suicide_2020_2024.tsv",
  col_types = cols(.default = col_character()),
  na = c("", "NA", "Unreliable", "Suppressed"),
  n_max = 204
)

mortality <- bind_rows(mortality_early, mortality_late) |>
  filter(State != "District of Columbia") |>
  transmute(
    state = State,
    state_code = `State Code`,
    year = as.integer(Year),
    deaths = as.numeric(Deaths),
    population = as.numeric(Population),
    crude_rate = as.numeric(`Crude Rate`),
    age_adjusted_rate = as.numeric(`Age Adjusted Rate`),
    ci_lower = as.numeric(
      `Age Adjusted Rate Lower 95% Confidence Interval`
    ),
    ci_upper = as.numeric(
      `Age Adjusted Rate Upper 95% Confidence Interval`
    ),
    rate_se = as.numeric(`Age Adjusted Rate Standard Error`)
  ) |>
  arrange(state, year)


#data integrity checks
# Check dimensions
dim(mortality)

# Check number of unique states
n_distinct(mortality$state)

# Check year coverage
range(mortality$year)

# Check duplicate state-year combinations
sum(duplicated(mortality[c("state", "year")]))

# Check missing primary outcomes
sum(is.na(mortality$age_adjusted_rate))

# Check missing values
mortality |>
  filter(is.na(age_adjusted_rate)) |>
  select(state, year, deaths, age_adjusted_rate)

# Create Rdata
#usethis::use_data(mortality, overwrite = TRUE)
