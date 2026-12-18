# Split data by time, then train and evaluate models

library(dplyr)
library(ranger)
library(tidyr)

# The feature list lives in one place and every model will use it
features <- c("yards_per_game", "targets_per_game", "tds_per_game", 
              "epa_per_game", "years_exp", "draft_round", "undrafted", 
              "seasons_played", "last_season_ypg", "last_games",
              "age")

f_pay <- reformulate(features, response = "apy_cap_pct")
f_log_pay <- reformulate(features, response = "log(apy_cap_pct)")
f_rel <- reformulate(features, response = "pay_vs_market")

wr_features <- readRDS("data/wr_features.rds")

# Train on past, test on most recent
train <- wr_features |> filter(year_signed <= 2023)
test <- wr_features |> filter(year_signed >= 2024)

nrow(train)
nrow(test)

# Are the two sets close? Compare the target
summary(train$apy_cap_pct)
summary(test$apy_cap_pct)

# Predict the averabe for every contract
baseline_pred <- mean(train$apy_cap_pct)
baseline_pred

# Model 1 : linear regression
lm1 <- lm(f_pay, data = train)
summary(lm1)

# Predict pay for the test contracts
test <- test |>
  mutate(
    pred_baseline = baseline_pred,
    pred_lm1      = predict(lm1, newdata = test)
  )

# Error metrics
mae <- function(actual, pred) mean(abs(actual - pred))
rmse <- function(actual, pred) sqrt(mean((actual - pred)^2))

# Does model predict negative pay?
sum(test$pred_lm1 < 0)

# Model 2: same features, but predict log(pay) instead of pay
lm2 <- lm(f_log_pay, data = train)

# exp() undoes log(), turns the predictions back into a cap %
test <- test |>
  mutate(pred_lm2 = exp(predict(lm2, newdata = test)))

sum(test$pred_lm2 < 0)

# Model 3: Random Forest
set.seed(42) # fixed seed makes results repeatable
rf1 <- ranger(f_pay, data = train, num.trees = 500, importance = "permutation")

test <- test |>
  mutate(pred_rf = predict(rf1, data = test)$predictions)

# Model 4: Random Forest on pay relative to the market, scaled back to cap %
set.seed(42)
rf2 <- ranger(f_rel, data = train, num.trees = 500)

test <- test |>
  mutate(pred_rf_market = predict(rf2, data = test)$predictions *
           test$market_prev)

#Model 5: hybrid. players the regular forest values at +3% of the cap negotiate
# against the market, so use the market model for them
test <- test |>
  mutate(pred_hybrid = if_else(pred_rf >= 0.03, pred_rf_market, pred_rf))

# Which features did the forest rely on
sort(rf1$variable.importance, decreasing = TRUE)

# Reshape: one row per contract per model, every model is scored the same
results <- test |>
  mutate(tier = cut(apy_cap_pct, breaks = c(0, 0.01, 0.05, 1),
                    labels = c("Depth (<1%)", "Starter (1 - 5%)", 
                               "Star (5%+)"))) |>
  pivot_longer(starts_with("pred_"), names_to = "model", values_to = "pred")

# Overall Scores
results |>
  group_by(model) |>
  summarise(MAE = mae(apy_cap_pct, pred), RMSE = rmse(apy_cap_pct, pred),
            bias = mean(pred - apy_cap_pct))

# Scores by tier
results |>
  group_by(tier, model) |>
  summarise(n = n(), MAE = mae(apy_cap_pct, pred), 
            bias = mean(pred - apy_cap_pct), .groups = "drop")