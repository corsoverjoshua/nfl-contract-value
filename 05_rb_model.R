library(dplyr)
library(tidyr)
library(ranger)

source("R/contract_helpers.R")

rb_features <- readRDS("data/rb_features.rds")

# Same time split as WR and TE
train <- rb_features |>
  filter(year_signed <= 2023)
test <- rb_features |>
  filter(year_signed >= 2024)

# Feature sets, each one building on the last
f_rec <- c("yards_per_game", "targets_per_game", "tds_per_game", "epa_per_game",
           "last_season_ypg", "last_games", "draft_round", "undrafted", "age",
           "years_exp", "seasons_played")
f_rush <- c(f_rec, "carries_per_game", "rush_ypg", "rush_tds_per_game", 
            "rush_epa_per_game", "fumbles_per_game", "touches_per_game",
            "last_rush_ypg", "explosive_rate")
f_snap <- c(f_rush, "snap_pct", "last_snap_pct", "targets_per_snap")

nrow(train); nrow(test)

# One helper so every forest is built the same way
fit_rf <- function(features, target, data) {
  set.seed(42)
  
  ranger(reformulate(features, response = target), data = data, num.trees = 500)
}

rf_rec <- fit_rf(f_rec, "apy_cap_pct", train)
rf_rush <- fit_rf(f_rush, "apy_cap_pct", train)
rf_snap <- fit_rf(f_snap, "apy_cap_pct", train)
rf_mkt <- fit_rf(f_snap, "pay_vs_market", train) # market-relative
rf_mkt2 <- fit_rf(f_rush, "pay_vs_market", train) # market, no snaps

cutoff <- 0.02 # trail value: same "starter money" line as TE

results <- test |>
  mutate( 
    pred_base = mean(train$apy_cap_pct),
    pred_rec = predict(rf_rec, test)$predictions,
    pred_rush = predict(rf_rush, test)$predictions,
    pred_snap = predict(rf_snap, test)$predictions,
    pred_mkt = predict(rf_mkt, test)$predictions * market_prev,
    pred_hybrid = if_else(pred_snap >= cutoff, pred_mkt, pred_snap),
    pred_mkt2 = predict(rf_mkt2, test)$predictions * market_prev,
    pred_hybrid2 = if_else(pred_rush >= cutoff, pred_mkt2, pred_rush)
    )

scores <- results |>
  
  pivot_longer(starts_with("pred_"), names_to = "model", values_to = "pred") |>
  mutate(star = apy_cap_pct >= cutoff) |>
  group_by(model) |>
  summarise(
    MAE = mean(abs(apy_cap_pct - pred)),
    RMSE = sqrt(mean((apy_cap_pct - pred)^2)),
    star_bias = mean((pred - apy_cap_pct)[star]),
    .groups = "drop"
  ) |>
  arrange(MAE)

scores
  