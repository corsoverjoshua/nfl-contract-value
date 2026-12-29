# Project next contracts for WRs whose deals end this season (vet and rookie)
library(dplyr)
library(tidyr)
library(nflreadr)
library(ranger)
source("R/contract_helpers.R")
source("03_player_stats.R") # receiving_stats now through 2026
source("R/feature_helpers.R")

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

players <- load_players() |>
  select(gsis_id, birth_date)

# Market level for next year signings
# top 5 WR average is same as wr_market in 04
top5 <- raw |>
  filter(position == "WR", year_signed %in% c(current_season - 1, 
                                              current_season)) |>
  group_by(year_signed) |>
  summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5]))

wr_market_next <- tibble(year_signed = current_season + 1,
                         market_prev = max(top5$top5_avg))

# Their next contract would be next year, features use 2 seasons before that
upcoming_features <- upcoming |>
  mutate(year_signed = current_season + 1) |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round,
         rookie_deal) |>
  build_wr_features(receiving_stats, players, wr_market_next, k = 4)

nrow(upcoming_features)
wr_market_next

rf_final <- readRDS("models/rf_final.rds")
rf_final_market <- readRDS("models/rf_final_market.rds")

projections <- upcoming_features |>
  mutate(
    pred_rf = predict(rf_final, data = upcoming_features)$predictions,
    pred_rf_market = predict(rf_final_market, data = 
                               upcoming_features)$predictions * market_prev,
    projected_cap_pct = if_else(pred_rf >= 0.03, pred_rf_market, pred_rf),
    projected_m = projected_cap_pct * cap_now
  )

projections |>
arrange(desc(projected_m)) |>
  select(player, rookie_deal, yards_per_game, age, projected_cap_pct, 
         projected_m) |>
  head(15)

# For the app: every upcoming free agent, with a projection where there is data
wr_upcoming <- upcoming |>
  select(player, gsis_id, year_signed, apy_cap_pct, rookie_deal) |>
  left_join(wr_current_teams(raw), by = "gsis_id") |>
  left_join(projections |> select(gsis_id, yards_per_game, games,
                                  projected_cap_pct, projected_m),
            by = "gsis_id") |>
  mutate(position = "WR")

stopifnot(nrow(wr_upcoming) == nrow(upcoming))
saveRDS(wr_upcoming, "app/data/wr_upcoming.rds")

# ----- Tight ends ----- 
# Each active player's current deal that ends this season, for one position
upcoming_deals <- function(raw, pos) {
  raw |>
    filter (position == pos, is_active, !is.na(gsis_id)) |>
    arrange (gsis_id, desc(year_signed), desc(apy)) |>
    distinct(gsis_id, .keep_all = TRUE) |>
    
    left_join(contract_ends(raw, pos), by = "gsis_id") |>
    filter(contract_end == current_season) |>
    mutate(rookie_deal = !is.na(draft_year) & year_signed == draft_year) |>
    select(player, gsis_id, team, year_signed, draft_year, draft_round, apy,
           apy_cap_pct, rookie_deal, contract_end, any_of("spot"))
}

te_upcoming_deals <- upcoming_deals(raw, "TE")

top5_te <- raw |>
  filter(position == "TE", year_signed %in% c(current_season - 1,
                                              current_season)) |>
  group_by(year_signed) |>
  summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5]))

te_market_next <- tibble(year_signed = current_season + 1, market_prev = 
                           max(top5_te$top5_avg))

# Next contract would start next year, so deatures use 2 seasons before
te_upcoming_features <- te_upcoming_deals |>
  mutate(year_signed = current_season + 1) |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         rookie_deal) |>

  build_features(receiving_stats, players, te_market_next, k = 4, 
                 snaps = snap_stats)

te_rf_final <- readRDS("models/te_rf_final.rds")

te_projections <- te_upcoming_features |>
  mutate(projected_cap_pct = predict(te_rf_final, data = te_upcoming_features)$
           predictions, projected_m = projected_cap_pct * cap_now)

te_upcoming <- te_upcoming_deals |>
  select(player, gsis_id, year_signed, apy_cap_pct, rookie_deal) |>
  
  left_join(current_teams(raw, "TE"), by = "gsis_id") |>
  left_join(te_projections |> select(gsis_id, yards_per_game, games,
                                     projected_cap_pct, projected_m), by = 
              "gsis_id") |>
  mutate(position = "TE")

stopifnot(nrow(te_upcoming) == nrow(te_upcoming_deals))
saveRDS(te_upcoming, "app/data/te_upcoming.rds")

# ----- RB -----
source("R/value_now_helpers.R") # for market_next()

rb_upcoming_deals <- upcoming_deals(raw, "RB")

rb_upcoming_features <- rb_upcoming_deals |>
  mutate(year_signed = current_season + 1) |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         rookie_deal) |>
  
  build_features(receiving_stats, players, market_next(raw, "RB", 
                                                       current_season), 
                 k = 4, rushing = rushing_stats)

rb_rf_final <- readRDS("models/rb_rf_final.rds")

rb_projections <- rb_upcoming_features |>
  mutate(projected_cap_pct = predict(rb_rf_final, data = rb_upcoming_features)$
           predictions, projected_m = projected_cap_pct * cap_now)

rb_upcoming <- rb_upcoming_deals |>
  select(player, gsis_id, year_signed, apy_cap_pct, rookie_deal) |>
  
  left_join(current_teams(raw, "RB"), by = "gsis_id") |>
  left_join(rb_projections |> select(gsis_id, yards_per_game, games,
                                     projected_cap_pct, projected_m), by = 
              "gsis_id") |>
  mutate(position = "RB")

stopifnot(nrow(rb_upcoming) == nrow(rb_upcoming_deals))
saveRDS(rb_upcoming, "app/data/rb_upcoming.rds")

# ----- QB -----
qb_upcoming_deals <- upcoming_deals(raw, "QB")

qb_upcoming_features <- qb_upcoming_deals |>
  mutate(year_signed = current_season + 1) |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         rookie_deal) |>
  
  build_features(receiving_stats, players, market_next(raw, "QB", 
                                                       current_season), 
                 k = 4, rushing = rushing_stats, passing = passing_stats)

qb_rf_final <- readRDS("models/qb_rf_final.rds")
qb_rf_final_market <- readRDS("models/qb_rf_final_market.rds")

qb_projections <- qb_upcoming_features |>
  predict_value_now(qb_rf_final, qb_rf_final_market, star_cutoff_for("QB")) |>
  mutate(projected_cap_pct = value_now_pct,
         projected_m = projected_cap_pct * cap_now)

qb_projections |>
  arrange(desc(projected_m)) |>
  select(player, team, games, projected_m) |>
  head(10)

qb_upcoming <- qb_upcoming_deals |>
  select(player, gsis_id, year_signed, apy_cap_pct, rookie_deal) |>
  left_join(current_teams(raw, "QB"), by = "gsis_id") |>
  left_join(qb_projections |> select(gsis_id, games,
                                     projected_cap_pct, projected_m), by = 
              "gsis_id") |>
  mutate(position = "QB")

stopifnot(nrow(qb_upcoming) == nrow(qb_upcoming_deals))
saveRDS(qb_upcoming, "app/data/qb_upcoming.rds")

# ----- OL -----
source("03b_ol_ratings.R") # madden_ratings and av_stats
source("R/ol_feature_helpers.R")

raw_ol <- label_ol(raw)
ol_upcoming_deals <- upcoming_deals(raw_ol, "OL")

# Today's market for each group: LT, RT and interior
ol_groups <- raw |>
  mutate(position = if_else(position %in% c("LG", "C", "RG"), "IOL", position))

ol_market_next <- bind_rows(lapply(c("LT", "RT", "IOL"), \ (g)
                                   market_next(ol_groups, g, current_season) |>
                                     mutate(spot_group = g)))

# No 2026 AV yet, so reuse each player's 2025 AV
av_now <- av_stats |>
  filter(season == 2025) |>
  mutate(season = 2026) |>
  bind_rows(av_stats)

ol_projections <- ol_upcoming_deals |>
  mutate(year_signed = current_season + 1) |>
  build_ol_features(snap_stats, av_now, madden_ratings, players, 
                    ol_market_next) |>
  rename(games = total_games) |>
  predict_value_now(readRDS("models/ol_rf_final.rds"),
                    
                    readRDS("models/ol_rf_final_market.rds"),
                    star_cutoff_for("OL")) |>
  mutate(projected_cap_pct = value_now_pct,
         projected_m = projected_cap_pct * cap_now)

ol_upcoming <- ol_upcoming_deals |>
  select(player, gsis_id, spot, year_signed, apy_cap_pct, rookie_deal) |>
  left_join(current_teams(raw_ol, "OL"), by = "gsis_id") |>
  left_join(ol_projections |> select(gsis_id, games, projected_cap_pct,
                                     projected_m), by = "gsis_id") |>
  mutate(position = "OL")

stopifnot(nrow(ol_upcoming) == nrow(ol_upcoming_deals))
saveRDS(ol_upcoming, "app/data/ol_upcoming.rds")