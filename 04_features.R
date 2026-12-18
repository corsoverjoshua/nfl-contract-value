# Turn raw stats into model features, one row per contract

library(dplyr)

# Rebuild wr_contracts and recieving_stats by running 03

source("03_player_stats.R")

# One contract per player per year
## When a player signs different deals in 1 year (cut and re-signed), keep 
## biggest one

wr_contracts_clean <- wr_contracts |>
  group_by(gsis_id, year_signed) |>
  slice_max(apy, n = 1, with_ties = FALSE) |>
  ungroup()

nrow(wr_contracts_clean)

# Combine the two seasons before each contract

two_season_stats <- wr_contracts_clean |>
  select(gsis_id, year_signed) |>
  inner_join(receiving_stats, by = c("gsis_id" =
"player_id"),
             relationship = "many-to-many") |>
  filter(season >= year_signed - 2,
         season <= year_signed - 1) |>
  group_by(gsis_id, year_signed) |>
  summarise(
    # most recent season to capture trajectory
    # Must come first because later lines override games 
    last_games = sum(games[season == year_signed - 1]),
    last_yards = sum(receiving_yards[season == year_signed - 1]),
    seasons_played = n(),
    games      = sum(games),
    targets    = sum(targets),
    receptions = sum(receptions),
    rec_yards  = sum(receiving_yards),
    rec_tds    = sum(receiving_tds),
    rec_epa    = sum(receiving_epa, na.rm = TRUE),
    .groups = "drop"
  )

# Birth dates come from players table
players <- load_players() |>
  select(gsis_id, birth_date)

# Market level a GM could see at signing: highest top 5 wr after from the two
# past years 
wr_market <- contracts |>
  filter(position == "WR", year_signed >= 2013) |>
  group_by(year_signed) |>
  summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5])) |>
  arrange(year_signed) |>
  mutate(market_prev = pmax(lag(top5_avg, 1),
lag(top5_avg, 2))) |>
  select(year_signed, market_prev)

# Shrinkage: pad each player with k empty games so tiny samples cant look good
k <- 4

# Build modeling table with per-game rates
source("R/feature_helpers.R")

wr_features <- wr_contracts_clean |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         apy_cap_pct) |>
  build_wr_features(receiving_stats, players, wr_market, k = k) |>
  mutate(pay_vs_market = apy_cap_pct / market_prev)

nrow(wr_features)
summary(wr_features)

library(ggplot2)

ggplot(wr_features, aes(x = yards_per_game, y = apy_cap_pct)) +
  geom_point(alpha = 0.3) + # alpha = transparency, overlapping dots show density
  geom_smooth(method = "loess") +     # a trend line through the dots
  labs(title = "Do productive WRs get paid more?",
       x = "receiving yards per game (prior 2 seasons)",
       y = "Contract APY as % of cap")

dir.create("data", showWarnings = FALSE)    # make a data folder
saveRDS(wr_features, "data/wr_features.rds") # save table to file