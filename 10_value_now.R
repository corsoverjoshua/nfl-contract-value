# Re-judge every active deal using the player's last 2 seasons
library(dplyr)
library(tidyr)
library(nflreadr)
library(ranger)

source("R/contract_helpers.R")
source("03_player_stats.R")
source("R/feature_helpers.R")
source("R/value_now_helpers.R")
source("R/ol_feature_helpers.R")
source("03b_ol_ratings.R")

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
te_rf_final <- readRDS("models/te_rf_final.rds")

# TE: plain forest, needs snap stats
te_now <- value_now("TE", "app/data/te_value.rds", raw, receiving_stats, players,
                    current_season, te_rf_final, snaps = snap_stats)

te_value_now <- te_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(te_value_now, "app/data/te_value_now.rds")
nrow(te_value_now)

# ----- RB -----
rb_rf_final <- readRDS("models/rb_rf_final.rds")

# RB: plain forest, needs rushing stats
rb_now <- value_now("RB", "app/data/rb_value.rds", raw, receiving_stats, players,
                    current_season, rb_rf_final, rushing = rushing_stats)

rb_value_now <- rb_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(rb_value_now, "app/data/rb_value_now.rds")
nrow(rb_value_now)

# ----- QB ------
qb_rf_final <- readRDS("models/qb_rf_final.rds")
qb_rf_final_market <- readRDS("models/qb_rf_final_market.rds")

# QB: hybrid (market forest at 5% of the cap and up)
qb_now <- value_now("QB", "app/data/qb_value.rds", raw, receiving_stats, players,
                    current_season, qb_rf_final, 
                    model_market = qb_rf_final_market,
                    star_cutoff = star_cutoff_for("QB"), rushing = rushing_stats,
                    passing = passing_stats) 

qb_value_now <- qb_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(qb_value_now, "app/data/qb_value_now.rds")

nrow(qb_value_now)

# ----- OL -----
ol_active <- readRDS("app/data/ol_value.rds") |>
  filter(is_active, through >= current_season) |>
  distinct(gsis_id, .keep_all = TRUE)

# No 2026 AV yet, so reuse each player's 2025 AV
av_now <- av_stats |>
  filter(season == 2025) |>
  mutate(season = 2026) |>
  bind_rows(av_stats)

ol_now_features <- ol_active |>
  mutate(year_signed = current_season + 1,
         draft_round = na_if(draft_round, 8)) |>
  build_ol_features(snap_stats, av_now, madden_ratings, players, 
                    distinct(ol_active, spot_group, year_signed, market_prev))

ol_now <- ol_now_features |>
  select(-market_prev) |>
  left_join(select(ol_active, gsis_id, market_prev, value_gap_m),
            by = "gsis_id") |>
  rename(games = total_games) |>
  predict_value_now(readRDS("models/ol_rf_final.rds"),
                    
readRDS("models/ol_rf_final_market.rds"),
star_cutoff_for("OL")) |>
  blend_value_now()

ol_value_now <- ol_now |>
  mutate(value_now_m = value_blend_pct * cap_now) |>
  select(gsis_id, value_now_m, gap_now_m)

saveRDS(ol_value_now, "app/data/ol_value_now.rds")