library(dplyr)
library(tidyr)
library(ranger)

source("R/contract_helpers.R")

te_features <- readRDS("data/te_features.rds")

# Same time split as WR: learn from past and test on recent
train <- te_features |> filter(year_signed <= 2023)
test <- te_features |> filter(year_signed >= 2024)
nrow(train); nrow(test)

# Model A: receiving stats only
f_rec <- c("yards_per_game", "targets_per_game", "tds_per_game",
           "epa_per_game", "last_season_ypg", "last_games", "draft_round",
           "undrafted", "years_exp", "age", "seasons_played")

# Model B: add snap features
f_snap <- c(f_rec, "snap_pct", "last_snap_pct", "targets_per_snap")

# One helper so every forest is built the same
fit_rf <- function(features, target, data) {
  set.seed(42)
  ranger(reformulate(features, response = target),
         data = data, num.trees = 500)
}

rf_a <- fit_rf(f_rec, "apy_cap_pct", train)
rf_b <- fit_rf(f_snap, "apy_cap_pct", train)
rf_m <- fit_rf(f_snap, "pay_vs_market", train) # market relative

cutoff <- star_cutoff_for("TE") # 0.02
results <- test |>
  mutate(
    pred_base = mean(train$apy_cap_pct),
    pred_a = predict(rf_a, test)$predictions,
    pred_b = predict(rf_b, test)$predictions,
    pred_m = predict(rf_m, test)$predictions * market_prev,
    pred_hybrid = if_else(pred_b >= cutoff, pred_m, pred_b)
  )

scores <- results |>
  pivot_longer(starts_with("pred_"), names_to = "model",
               values_to = "pred") |>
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