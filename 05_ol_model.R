library(dplyr)
library(tidyr)
library(ranger)

ol_features <- readRDS("data/ol_features.rds")
train <- ol_features |> filter(year_signed <= 2023)
test <- ol_features |> filter(year_signed >= 2024)

f_snaps <- c("last_games", "last_snaps", "total_snaps", "snaps_per_game",
             "seasons_played", "is_lt", "is_rt", "age", "years_exp",
             "draft_round", "undrafted")

f_av <- c(f_snaps, "last_av")
f_madden <- c(f_snaps, "run_block", "pass_block", "madden_overall")
f_all <- c(f_av, "run_block", "pass_block", "madden_overall")

fit_rf <- function(features, target, data) {
  set.seed(42)
  ranger(reformulate(features, response = target), data = data, num.trees = 500)
}

rf_snaps <- fit_rf(f_snaps, "apy_cap_pct", train)
rf_av <- fit_rf(f_av, "apy_cap_pct", train)
rf_madden <- fit_rf(f_madden, "apy_cap_pct", train)
rf_all <- fit_rf(f_all, "apy_cap_pct", train)
rf_mkt <- fit_rf(f_all, "pay_vs_market", train)

cutoff <- 0.02 # about a quarter of the 8-10% OL markets

results <- test |>
  mutate( 
    pred_base = mean(train$apy_cap_pct),
    pred_snaps = predict(rf_snaps, test)$predictions,
    pred_av = predict(rf_av, test)$predictions,
    pred_madden = predict(rf_madden, test)$predictions,
    pred_all = predict(rf_all, test)$predictions,
    pred_mkt = predict(rf_mkt, test)$predictions * market_prev,
    pred_hybrid = if_else(pred_all >= cutoff, pred_mkt, pred_all)
  )

scores <- results |>
  
  pivot_longer(starts_with("pred_"), names_to = "model", values_to = "pred") |>
  mutate(star = apy_cap_pct >= 0.04) |>
  group_by(model) |>
  summarise(
    MAE = mean(abs(apy_cap_pct - pred)),
    RMSE = sqrt(mean((apy_cap_pct - pred)^2)),
    star_bias = mean((pred - apy_cap_pct)[star]),
    .groups = "drop"
  ) |>
  arrange(MAE)

nrow(train); nrow(test); sum(test$apy_cap_pct >= 0.04)
scores