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