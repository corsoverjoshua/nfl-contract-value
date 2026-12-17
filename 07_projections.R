# Project next contracts for WRs whose deals end this season (vet and rookie)
library(dtplyr)
library(tidyr)
library(nflreadr)
source("R/contract_helpers.R")

current_season <- 2026
raw <- load_contracts()

# Each active WR current deal
upcoming <- raw |>
  filter(position == "WR", is_active, !is.na(gsis_id)) |>
  arrange(gsis_id, desc(year_signed), desc(apy)) |>
  distinct(gsis_id, .keep_all = TRUE) |>
  left_join(wr_contract_ends(raw), by = "gsis_id") |>
  filter(contract_end == current_season) |>
  mutate(rookie_deal = !is.na(draft_year) & year_signed == draft_year) |>
  select(player, gsis_id, team, year_signed, draft_year, draft_round, apy,
         apy_cap_pct, rookie_deal, contract_end)

nrow(upcoming)
count(upcoming, rookie_deal)
upcoming |> arrange(desc(apy)) |> select(player, team,
                                         year_signed, apy, rookie_deal) |> 
  head(15)