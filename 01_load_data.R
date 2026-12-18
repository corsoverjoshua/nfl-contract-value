# load NFL contract data and take a first look

# load packages
library(nflreadr)
library(dplyr)

# get the data
# one row per contract
contracts <- load_contracts()

# number of rows, number of columns
dim(contracts)
# every column, its type, and sample values
glimpse(contracts)

# 10 biggest contracts by average pay per year
contracts |>
  arrange(desc(apy)) |>
  select(player, position, team, year_signed, apy,
apy_cap_pct) |>
  head(10)
