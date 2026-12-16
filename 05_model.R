# Split data by time, then train and evaluate models

library(dplyr)

wr_features <- readRDS("data/wr_features.rds")

# Train on past, test on most recent
train <- wr_features |> filter(year_signed <= 2023)
test <- wr_features |> filter(year_signed >= 2024)

nrow(train)
nrow(test)

# Are the two sets close? Compare the target
summary(train$apy_cap_pct)
summary(test$apy_cap_pct)

#Predict the averabe for every contract
baseline_pred <- mean(train$apy_cap_pct)
baseline_pred

# Model 1 : linear regression

lm1 <- lm(apy_cap_pct ~ yards_per_game + targets_per_game + tds_per_game +
            epa_per_game + years_exp + draft_round + undrafted + seasons_played,
          data = train)

summary(lm1)