library(nflreadr)
library(dplyr)
library(ggplot2)

contracts <- load_contracts()

#How many contracts were signed every year
contracts |>
  count(year_signed) |>
  print(n = Inf) #dont cut off any row

# How is cap % spread out
summary(contracts$apy_cap_pct)

#Histogram of how many contracts fall at each cap %
ggplot(contracts, aes(x = apy_cap_pct)) +
  geom_histogram(bins = 50)

# Modern Era only
contracts_modern <- contracts |>
  filter(year_signed >= 2015)

nrow(contracts_modern) #amount of rows left

# Cap % by position
contracts_modern |>
  group_by(position) |>
  summarise(
    n      = n(),
    median = median(apy_cap_pct),
    p90    = quantile(apy_cap_pct, 0.90),
    max    = max(apy_cap_pct)
  ) |>
  arrange(desc(p90))