# Train the final model on all contracts and rank WRs by value

library(dplyr)
library(ranger)
library(tidyr)
library(nflreadr)
source("R/contract_helpers.R")

features <- c("yards_per_game", "targets_per_game", "tds_per_game", 
              "epa_per_game", "years_exp", "draft_round", "undrafted", 
              "seasons_played", "last_season_ypg", "last_games",
              "age")

f_pay <- reformulate(features, response = "apy_cap_pct")
f_rel <- reformulate(features, response = "pay_vs_market")

wr_features <- readRDS("data/wr_features.rds")

# Final model: both forests, trained on all contracts
set.seed(42)
rf_final <- ranger(f_pay, data = wr_features, num.trees = 500)
set.seed(42)
rf_final_market <- ranger(f_rel, data = wr_features, num.trees = 500)

dir.create("models", showWarnings = FALSE)
saveRDS(rf_final, "models/rf_final.rds")
saveRDS(rf_final_market, "models/rf_final_market.rds")

# Out of bag prediction: both, combined with hybrid rules
wr_value <- wr_features |>
  mutate(
    pred_rf           = rf_final$predictions,
    pred_rf_market    = rf_final_market$predictions * market_prev,
    predicted_cap_pct = if_else(pred_rf >= 0.03, pred_rf_market, pred_rf),
    value_gap         = apy_cap_pct - predicted_cap_pct, #+ = over, - = under
    value_gap_m       = value_gap * cap_now # in $M, at the 2026 cap ($301.2)
  )

# Most overpaid contracts signed 2024 or later
wr_value |>
  filter(year_signed >= 2024) |>
  arrange(desc(value_gap)) |>
  select(player, team, year_signed, apy_cap_pct, predicted_cap_pct,
         value_gap_m) |>
  head(10)
 
# Most underpaid contracts signed 2024 or later
wr_value |>
  filter(year_signed >= 2024) |>
  arrange(value_gap) |>
  select(player, team, year_signed, apy_cap_pct, predicted_cap_pct, 
         value_gap_m)|>
  head(10)

# Signing team for traded players (Lists every team "NYG/CLE")
raw <- load_contracts()

signing_teams <- raw |>
  filter(position == "WR", grepl("/", team)) |>
  select(gsis_id, year_signed, season_history) |>
  unnest(season_history, names_sep = "_") |>
  filter(season_history_year == as.character(year_signed)) |>
  distinct(gsis_id, year_signed, signing_team = season_history_team)

# Contract length and status, for the app's "current contracts" filter
# Keep the largest contract per player per year
contract_status <- raw |>
  filter(position == "WR", !is.na(gsis_id)) |>
  group_by(gsis_id, year_signed) |>
  slice_max(apy, n = 1, with_ties = FALSE) |>
  ungroup() |>
  select(gsis_id, year_signed, years, is_active)

wr_value <- wr_value |>
  left_join(contract_status, by = c("gsis_id", "year_signed")) |>
  mutate(through = year_signed + years - 1)

# Real contract end for active deals. OTC' `years` count only the new years on
# an extension, and void years carry place holder salary that doesn't count on
# cap. a season is real if cap number includes base salary
contract_ends <- wr_contract_ends(raw)

# Current team: the team in the player's most recent OTC season.
# Need current contracts, since a traded player's deal is on new team cap.
current_teams <- wr_current_teams(raw)

wr_value <- wr_value |>
  left_join(contract_ends, by = "gsis_id") |>
  mutate(through = if_else(is_active & !is.na(contract_end),
                           as.numeric(contract_end),
through)) |>
  select(-contract_end)

# Active WR rookie deals: shown in the app for context, never judged or trained
wr_rookie_deals <- raw |>
  filter(position == "WR", is_active, !is.na(gsis_id), 
         year_signed == draft_year) |>
  distinct(gsis_id, .keep_all = TRUE) |>
  left_join(contract_ends, by = "gsis_id") |>
  left_join(current_teams, by = "gsis_id") |>
  transmute(player, gsis_id, position = "WR", year_signed, 
            through = contract_end, is_active = TRUE, team = current_team,
            current_team, verdict = if_else(is.na(draft_round),
                  "Undrafted rookie", "Rookie deal"), value_gap_m = NA_real_)

# A player can't be both a vet and rookie deal
stopifnot(!any(wr_rookie_deals$gsis_id %in% wr_value$gsis_id
               [wr_value$is_active]))

saveRDS(wr_rookie_deals, "app/data/wr_rookie_deals.rds")


wr_value <- wr_value |>
  left_join(current_teams, by = c("gsis_id"))

manual_teams <- tribble(
  ~gsis_id, ~year_signed, ~manual_team,
  "00-0031339", 2019, "Steelers", # Donte Moncrief
  "00-0025460", 2015, "Steelers", # Jacoby Jones
  "00-0034132", 2022, "Cardinals", # Christian Blake
  "00-0031310", 2017, "Jets", # Devin Street
  "00-0036255", 2024, "Steelers", # Denzel Mims
  "00-0032115", 2018, "Giants", # Kaelin Clay
  "00-0032123", 2019, "Commanders", # Tre McBride
  "00-0033069", 2019, "Eagles", # Braxton Miller
  "00-0031187", 2016, "Dolphins", # Robert Herron
  "00-0032841", 2018, "Saints", # Paul Turner
  "00-0031327", 2016, "Chargers", # Kevin Norwood
  "00-0038647", 2026, "Raiders", # Ronnie Bell
  "00-0032250", 2016, "Seahawks", # Kasen Williams
  )

wr_value <- wr_value |>
  left_join(signing_teams, by = c("gsis_id", "year_signed")) |>
  left_join(manual_teams, by = c("gsis_id", "year_signed")) |>
  mutate(
    signing_team = coalesce(signing_team, manual_team),
    team = if_else(grepl("/", team) & !is.na(signing_team), signing_team, team),
    position = "WR"
  ) |>
  select(-signing_team, -manual_team)

stopifnot(!any(grepl("/", wr_value$team)))

saveRDS(wr_value, "app/data/wr_value.rds") # copy shiny app reads
saveRDS(wr_value, "data/wr_value.rds") # main copy for project 