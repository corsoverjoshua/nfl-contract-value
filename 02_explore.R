library(nflreadr)
library(dplyr)
library(ggplot2)

contracts <- load_contracts()

# How many contracts were signed every year
contracts |>
  count(year_signed) |>
  print(n = Inf) # dont cut off any row

# How is cap % spread out
summary(contracts$apy_cap_pct)

# Histogram of how many contracts fall at each cap %
ggplot(contracts, aes(x = apy_cap_pct)) +
  geom_histogram(bins = 50)

# Modern Era only
contracts_modern <- contracts |>
  filter(year_signed >= 2015)

nrow(contracts_modern) # amount of rows left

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

# Has the WR market reset? Average of the 5 biggest WR deals each year
wr_market <- contracts_modern |>
  filter(position == "WR") |>
  group_by(year_signed) |>
  summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5]))

wr_market

ggplot(wr_market, aes(x = year_signed, y = top5_avg)) +
  geom_line() +
  geom_point() +
  labs(title = "The top of the WR market, by year signed",
       x = "Year signed", y = "Average of top 5 WR deals (% of cap)")