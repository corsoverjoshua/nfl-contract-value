# Re-judge every active deal using the player's last 2 seasons
library(dplyr)
library(tidyr)
library(nflreadr)
library(ranger)

source("R/contract_helpers.R")
source("03_player_stats.R")
source("R/feature_helpers.R")

current_season <- 2026
raw <- load_contracts()
players <- load_players() |> select(gsis_id, birth_date)

# Active vet deals in the model judged at signing
wr_active <- readRDS("app/data/wr_value.rds") |> 
  filter(is_active, through >= current_season)

# Draft info per player, and a "signing" next year so features use 2025-2026
wr_now_input <- raw |>
  filter(gsis_id %in% wr_active$gsis_id) |>
  distinct(gsis_id, .keep_all = TRUE) |>
  transmute(player, team, gsis_id, draft_year, draft_round, 
            year_signed = current_season + 1)

# WR market for next year, same as 07
top5 <- raw |>
  filter(position == "WR", year_signed %in% c(current_season - 1, 
                                             current_season)) |>
  group_by(year_signed) |>
  summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5]))
wr_market_next <- tibble(year_signed = current_season + 1, 
                         market_prev = max(top5$top5_avg))

wr_now_features <- build_wr_features(wr_now_input, receiving_stats, players,
                                     wr_market_next, k = 4)

rf_final <- readRDS("models/rf_final.rds")
rf_final_market <- readRDS("models/rf_final_market.rds")

wr_now <- wr_now_features |>
  mutate(pred_rf = predict(rf_final, data = wr_now_features)$predictions,
         pred_market = predict(rf_final_market, data = wr_now_features)$
           predictions * market_prev, value_now_pct = if_else(pred_rf >= 0.03,
                                                              pred_market,
                                                              pred_rf)
         ) |>
  select(gsis_id, value_now_pct, games) |>
  inner_join(wr_active |> select(gsis_id, player, apy_cap_pct, value_gap_m),
              by = "gsis_id") |>
  mutate(gap_now_m = (apy_cap_pct - value_now_pct) * cap_now)

# Trust the latest two seasons in proportion to games played
wr_now <- wr_now |>
  mutate(value_signing_pct = apy_cap_pct - value_gap_m / cap_now,
         weight_now = games / (games + 17), value_blend_pct = weight_now *
           value_now_pct + (1 - weight_now) * value_signing_pct, gap_now_m = 
           (apy_cap_pct - value_blend_pct) * cap_now)

wr_value_now <- wr_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(wr_value_now, "app/data/wr_value_now.rds")
nrow(wr_value_now)

# ----- TE -----
te_active <- readRDS("app/data/te_value.rds") |>
  filter(is_active, through >= current_season)

te_now_input <- raw |>
  filter(gsis_id %in% te_active$gsis_id) |>
  distinct(gsis_id, .keep_all = TRUE) |>
  transmute(player, team, gsis_id, draft_year, draft_round, year_signed = 
              current_season + 1)

top5_te <- raw |>
  filter(position == "TE", year_signed %in% c(current_season - 1, 
                                              current_season)) |>
  group_by(year_signed) |>
  summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5]))

te_market_next <- tibble(year_signed = current_season + 1,
                         market_prev = max(top5_te$top5_avg))

te_now_features <- build_features(te_now_input, receiving_stats, players,
te_market_next, k = 4, snaps = snap_stats)

te_rf_final <- readRDS("models/te_rf_final.rds")

te_now <- te_now_features |>
  mutate(value_now_pct = predict(te_rf_final, data = te_now_features)$
                                 predictions) |>
           select(gsis_id, value_now_pct, games) |>
           inner_join(te_active |> select(gsis_id, player, apy_cap_pct, 
                                          value_gap_m), by = "gsis_id")

te_now <- te_now |>
  mutate(value_signing_pct = apy_cap_pct - value_gap_m / cap_now, weight_now =
           games / (games + 17), value_blend_pct = weight_now * value_now_pct +
           (1 - weight_now) * value_signing_pct, 
         gap_now_m = (apy_cap_pct - value_blend_pct)
         * cap_now, change = gap_now_m - value_gap_m)

te_value_now <- te_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(te_value_now, "app/data/te_value_now.rds")
nrow(te_value_now)