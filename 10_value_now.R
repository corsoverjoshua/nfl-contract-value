# Re-judge every active deal using the player's last 2 seasons
library(dplyr)
library(tidyr)
library(nflreadr)
library(ranger)

source("R/contract_helpers.R")
source("03_player_stats.R")
source("R/feature_helpers.R")
source("R/value_now_helpers.R")

current_season <- 2026
raw <- load_contracts()
players <- load_players() |> select(gsis_id, birth_date)

#----- WR -----
rf_final <- readRDS("models/rf_final.rds")
rf_final_market <- readRDS("models/rf_final_market.rds")

# Re-judge active WR deals with 2025-26 stats, blended by games played
wr_now <- value_now("WR", "app/data/wr_value.rds", raw, receiving_stats, players,
                    current_season, rf_final, rf_final_market, 
                    star_cutoff = 0.03)

wr_value_now <- wr_now |> 
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(wr_value_now, "app/data/wr_value_now.rds")
nrow(wr_value_now)

# ----- TE -----
te_active <- readRDS("app/data/te_value.rds") |>
  filter(is_active, through >= current_season)

te_now_input <- now_input(te_active, raw, current_season)

te_market_next <- market_next(raw, "TE", current_season)

te_now_features <- build_features(te_now_input, receiving_stats, players,
te_market_next, k = 4, snaps = snap_stats)

te_rf_final <- readRDS("models/te_rf_final.rds")

te_now <- te_now_features |>
  predict_value_now(te_rf_final) |>
  select(gsis_id, value_now_pct, games) |>
  inner_join(te_active |>
               select(gsis_id, player, apy_cap_pct, value_gap_m),
             by = "gsis_id")

te_now <- te_now |>
  blend_value_now()

te_value_now <- te_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(te_value_now, "app/data/te_value_now.rds")
nrow(te_value_now)