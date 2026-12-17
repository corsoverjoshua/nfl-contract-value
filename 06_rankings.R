# Train the final model on all contracts and rank WRs by value

library(dplyr)
library(ranger)

features <- c("yards_per_game", "targets_per_game", "tds_per_game", 
              "epa_per_game", "years_exp", "draft_round", "undrafted", 
              "seasons_played", "last_season_ypg", "last_games",
              "age")

f_pay <- reformulate(features, response = "apy_cap_pct")
f_rel <- reformulate(features, response = "pay_vs_market")

wr_features <- readRDS("data/wr_features.rds")

#Final model: both forests, trained on all contracts
set.seed(42)
rf_final <- ranger(f_pay, data = wr_features, num.trees = 500)
set.seed(42)
rf_final_market <- ranger(f_rel, data = wr_features, num.trees = 500)

#Out of bag prediction: both, comined with hybrid rules
wr_value <- wr_features |>
  mutate(
    pred_rf           = rf_final$predictions,
    pred_rf_market    = rf_final_market$predictions * market_prev,
    predicted_cap_pct = if_else(pred_rf >= 0.03, pred_rf_market, pred_rf),
    value_gap         = apy_cap_pct - predicted_cap_pct, #+ = over, - = under
    value_gap_m       = value_gap * 279.2 # in $M, at the 2025 cap ($279.2M)
  )

#Most overpaid contracts signed 2024 or later
wr_value |>
  filter(year_signed >= 2024) |>
  arrange(desc(value_gap)) |>
  select(player, team, year_signed, apy_cap_pct, predicted_cap_pct,
         value_gap_m) |>
  head(10)
 
#Most underpaid contracts signed 2024 or later
wr_value |>
  filter(year_signed >= 2024) |>
  arrange(value_gap) |>
  select(player, team, year_signed, apy_cap_pct, predicted_cap_pct, 
         value_gap_m)|>
  head(10)

wr_value <- wr_value |>
  mutate(position = "WR")

saveRDS(wr_value, "app/data/wr_value.rds")
saveRDS(wr_value, "data/wr_value.rds") #the app will read this 