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

# Active vet deals in the model judged at signing
wr_active <- readRDS("app/data/wr_value.rds") |> 
  filter(is_active, through >= current_season)

# Draft info per player, and a "signing" next year so features use 2025-2026
wr_now_input <- now_input(wr_active, raw, current_season)

# WR market for next year, same as 07
wr_market_next <- market_next(raw, "WR", current_season)

wr_now_features <- build_wr_features(wr_now_input, receiving_stats, players,
                                     wr_market_next, k = 4)

rf_final <- readRDS("models/rf_final.rds")
rf_final_market <- readRDS("models/rf_final_market.rds")

wr_now <- wr_now_features |>
  predict_value_now(rf_final, rf_final_market, star_cutoff = 0.03) |>
  select(gsis_id, value_now_pct, games)|>
  inner_join(wr_active |>
               select(gsis_id, player, apy_cap_pct, value_gap_m),
             by = "gsis_id")

# Trust the latest two seasons in proportion to games played
wr_now <- wr_now |>
  blend_value_now()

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