# Train the final model and rank contracts with one position at a time

library(dplyr)
library(ranger)
library(tidyr)
library(nflreadr)

source("R/contract_helpers.R")
source("R/ranking_helpers.R")

wr_feature_names <- c("yards_per_game", "targets_per_game", "tds_per_game", 
              "epa_per_game", "years_exp", "draft_round", "undrafted", 
              "seasons_played", "last_season_ypg", "last_games", "age")

# TE is model b from 05 using receiving stats and snap share

te_feature_names <- c("yards_per_game", "targets_per_game", "tds_per_game", 
                  "epa_per_game", "years_exp", "draft_round", "undrafted", 
                  "seasons_played", "last_season_ypg", "last_games", "age",
                  "snap_pct", "last_snap_pct", "targets_per_snap")

# RB = rushing model from 05_rb_model.R: receiving + rushing, no snaps

rb_feature_names <- c("yards_per_game", "targets_per_game", "tds_per_game",
                      "epa_per_game","last_season_ypg", "last_games", 
                      "draft_round", "undrafted", "years_exp", "age",
                      "seasons_played", "carries_per_game", "rush_ypg",
                      "rush_tds_per_game", "rush_epa_per_game", 
                      "fumbles_per_game", "touches_per_game", "last_rush_ypg",
                      "explosive_rate")

# QB = qb model from 05_qb_model

qb_feature_names <- c("attempts_per_game", "pass_ypg", "pass_tds_per_game",
                      "last_pass_ypg", "epa_per_play", "cpoe", "int_rate",
                      "sack_rate", "explosive_pass_rate", "last_games", 
                      "seasons_played", "draft_round", "undrafted", "years_exp",
                      "age", "carries_per_game", "rush_ypg", "rush_tds_per_game",
                      "rush_epa_per_game", "last_rush_ypg")

# OL = ol model from 05_ol_model

ol_feature_names <- c("last_games", "last_snaps", "total_snaps", 
                      "snaps_per_game", "seasons_played", "is_lt", "is_rt", 
                      "age", "years_exp", "draft_round", "undrafted", "last_av",
                      "run_block", "pass_block", "madden_overall"
                      )

# Hand checked signing teams for waiver claims OTC lists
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
  "00-0031968", 2017, "Commanders", # E.J. Bibbs (TE)
  "00-0034420", 2020, "Cardinals", # Jordan Thomas (TE)
  "00-0034988", 2023, "Colts", # Kaden Smith (TE)
  "00-0037011", 2025, "Browns", # Tre' McKitty (TE)
  "00-0033604", 2021, "Cardinals", # Krishawn Hogan (WR) 
  "00-0029414", 2019, "Browns", # Orson Charles (TE)
  "00-0037506", 2025, "Broncos", # Cole Fotheringham (TE)
  "00-0031897", 2018, "Jets", # Thomas Rawls (RB)
  "00-0033049", 2020, "Colts", # Darius Jackson (RB)
  "00-0036523", 2022, "Raiders", # Trey Ragas (RB)
  "00-0033854", 2026, "Raiders", # Dare Ogunbowale (RB)
  "00-0038622", 2026, "Broncos", # Deuce Vaughn (RB)
  "00-0038891", 2026, "Ravens", # Shedrick Jackson
  "00-0033011", 2024, "Saints", # Connor McGovern
  "00-0036513", 2023, "Buccaneers", # Grant Hermanns
  "00-0032067", 2019, "Panthers", # Ian Silberman
  "00-0032701", 2019, "Broncos", # Jake Brendel
  "00-0031621", 2020, "Broncos", # Jake Rodgers
  "00-0036839", 2026, "Dolphins", # Kion Smith
  "00-0039042", 2026, "Titans", # Ryan Hayes
  "00-0036437", 2025, "Texans", # Tremayne Anchrum
  "00-0036856", 2026, "Titans", # Trey Hill
  "00-0035468", 2025, "Jets" # Zack Bailey
  )

raw <- load_contracts()

wr <- rank_position("WR", readRDS("data/wr_features.rds"),
                    wr_feature_names, raw, manual_teams)
te <- rank_position("TE", readRDS("data/te_features.rds"),
                    te_feature_names, raw, manual_teams)
rb <- rank_position("RB", readRDS("data/rb_features.rds"),
                    rb_feature_names, raw, manual_teams)
qb <- rank_position("QB", readRDS("data/qb_features.rds"),
                    qb_feature_names, raw, manual_teams)
ol <- rank_position("OL", readRDS("data/ol_features.rds"),
                    ol_feature_names, label_ol(raw), manual_teams)

rb_value <- rb$value

wr_value <- wr$value
te_value <- te$value

# Models 
dir.create("models", showWarnings = FALSE)
saveRDS(wr$rf_final, "models/rf_final.rds")
saveRDS(wr$rf_final_market, "models/rf_final_market.rds")
saveRDS(te$rf_final, "models/te_rf_final.rds")

# Most overpaid and underpaid TEs signed 2024 or later
te_value |>
  filter(year_signed >= 2024) |>
  arrange(desc(value_gap)) |>
  select(player, team, year_signed, apy_cap_pct, predicted_cap_pct, 
         value_gap_m) |>
  head(10)

te_value |>
  filter(year_signed >= 2024) |>
  arrange(value_gap) |>
  select(player, team, year_signed, apy_cap_pct, predicted_cap_pct, 
         value_gap_m) |>
  head(10)

saveRDS(wr_value, "app/data/wr_value.rds") # copy shiny app reads
saveRDS(wr_value, "data/wr_value.rds") # main copy for project 
saveRDS(wr$rookie_deals, "app/data/wr_rookie_deals.rds")

saveRDS(te_value, "app/data/te_value.rds")
saveRDS(te_value, "data/te_value.rds")
saveRDS(te$rookie_deals, "app/data/te_rookie_deals.rds")

saveRDS(rb$rf_final, "models/rb_rf_final.rds")
saveRDS(rb_value, "app/data/rb_value.rds")
saveRDS(rb_value, "data/rb_value.rds")
saveRDS(rb$rookie_deals, "app/data/rb_rookie_deals.rds")

saveRDS(qb$rf_final, "models/qb_rf_final.rds")
saveRDS(qb$rf_final_market, "models/qb_rf_final_market.rds")
saveRDS(qb$value, "app/data/qb_value.rds")
saveRDS(qb$rookie_deals, "app/data/qb_rookie_deals.rds")

saveRDS(ol$rf_final, "models/ol_rf_final.rds")
saveRDS(ol$rf_final_market, "models/ol_rf_final_market.rds")
saveRDS(ol$value, "app/data/ol_value.rds")
saveRDS(ol$rookie_deals, "app/data/ol_rookie_deals.rds")