library(dplyr)
library(tidyr)
library(ranger)

source("R/contract_helpers.R")

qb_features <- readRDS("data/qb_features.rds")

# Same time split as the other positions
train <- qb_features |> filter(year_signed <= 2023)
test <- qb_features |> filter(year_signed >= 2024)

# Passing only
f_pass <- c("attempts_per_game", "pass_ypg", "pass_tds_per_game", 
            "last_pass_ypg", "epa_per_play", "cpoe", "int_rate", "sack_rate", 
            "explosive_pass_rate", "last_games", "seasons_played", "draft_round", 
            "undrafted", "years_exp", "age")

# Passing + rushing 
f_both <- c(f_pass, "carries_per_game", "rush_ypg", "rush_tds_per_game",
            "rush_epa_per_game", "last_rush_ypg")

nrow(train); nrow(test)
sum(test$apy_cap_pct >= 0.10)

# Same helper as TE and RB
fit_rf <- function(features, target, data) {
  set.seed(42)
  ranger(reformulate(features, response = target), data = data, num.trees = 500)
}

rf_pass <- fit_rf(f_pass, "apy_cap_pct", train)
rf_both <- fit_rf(f_both, "apy_cap_pct", train)
rf_mkt <- fit_rf(f_both, "pay_vs_market", train)
rf_mkt2 <- fit_rf(f_pass, "pay_vs_market", train)

cutoff <- 0.05 # about a quarter of the QB market, same idea as WR

results <- test |>
  mutate( 
    pred_base = mean(train$apy_cap_pct),
    pred_pass = predict(rf_pass, test)$predictions,
    pred_both = predict(rf_both, test)$predictions,
    pred_mkt = predict(rf_mkt, test)$predictions * market_prev,
    pred_hybrid = if_else(pred_both >= cutoff, pred_mkt, pred_both),
    pred_mkt2 = predict(rf_mkt2, test)$predictions * market_prev,
    pred_hybrid2 = if_else(pred_pass >= cutoff, pred_mkt2, pred_pass)
  )

scores <- results |>
  
  pivot_longer(starts_with("pred_"), names_to = "model", values_to = "pred") |>
  mutate(star = apy_cap_pct >= 0.10) |>
  group_by(model) |>
  summarise(
    MAE = mean(abs(apy_cap_pct - pred)),
    RMSE = sqrt(mean((apy_cap_pct - pred)^2)),
    star_bias = mean((pred - apy_cap_pct)[star]),
    .groups = "drop"
  ) |>
  arrange(MAE)

scores