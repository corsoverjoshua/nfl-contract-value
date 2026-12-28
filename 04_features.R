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

# Market level a GM could see at signing: highest top 5 player after from the two
# past years 
wr_market <- pos_market(contracts, "WR")
te_market <- pos_market(contracts, "TE")
rb_market <- pos_market(contracts, "RB")
qb_market <- pos_market(contracts, "QB")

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


# ---------------- Tight Ends ----------------

# One contract per player per year
te_contracts_clean <- te_contracts |>
  group_by(gsis_id, year_signed) |>
  slice_max(apy, n = 1, with_ties = FALSE) |>
  ungroup()

te_cols <- te_contracts_clean |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         apy_cap_pct)

# Without snaps, only to count how many rows the snap join drops
te_no_snaps <- build_features(te_cols, receiving_stats, players, te_market,
                              k = k)

te_features <- build_features(te_cols, receiving_stats, players, te_market,
                              k = k, snaps = snap_stats) |>
  mutate(pay_vs_market = apy_cap_pct / market_prev)

nrow(te_no_snaps)
nrow(te_features)
summary(select(te_features, apy_cap_pct, snap_pct, last_snap_pct, 
               targets_per_snap, yards_per_game))

ggplot(te_features, aes(x = snap_pct, y = apy_cap_pct)) +
  geom_point(alpha = 0.3) + 
  geom_smooth(method = "loess") +
  labs(title = "Do TEs who play more snaps get paid more?",
       x = "share of offensive snaps (prior 2 seasons)",
       y = "Contract APY as % of cap")

saveRDS(te_features, "data/te_features.rds")

# ----- Running Backs -----

# One contract per player per year
rb_contracts_clean <- rb_contracts |>
  group_by(gsis_id, year_signed) |>
  slice_max(apy, n = 1, with_ties = FALSE) |>
  ungroup()

rb_cols <- rb_contracts_clean |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         apy_cap_pct)

rb_features <- build_features(rb_cols, receiving_stats, players, rb_market,
                              k = k, snaps = snap_stats, 
                              rushing = rushing_stats) |>
  mutate(pay_vs_market = apy_cap_pct / market_prev)

nrow(rb_features)
summary(select(rb_features, apy_cap_pct, touches_per_game, rush_ypg,
               explosive_rate, snap_pct, age))

ggplot(rb_features, aes(x = touches_per_game, y = apy_cap_pct)) +
  geom_point(alpha = 0.3) + geom_smooth(method = "loess") +
  labs(title = "Do RBs with more touches get paid more?", 
       x = "touches per game (prior 2 seasons)",
       y = "Contract APY as % of cap")

saveRDS(rb_features, "data/rb_features.rds")

# ----- Quarterbacks -----

qb_contracts_clean <- qb_contracts |>
  group_by(gsis_id, year_signed) |>
  slice_max(apy, n = 1, with_ties = FALSE) |>
  ungroup()

qb_cols <- qb_contracts_clean |>
  select(player, team, year_signed, gsis_id, draft_year, draft_round, 
         apy_cap_pct)

qb_features <- build_features(qb_cols, receiving_stats, players, qb_market,
                              k = k, passing = passing_stats, 
                              rushing = rushing_stats) |>
  mutate(pay_vs_market = apy_cap_pct / market_prev)

nrow(qb_features)
summary(select(qb_features, apy_cap_pct, attempts_per_game, epa_per_play,
               cpoe, int_rate, rush_ypg, age))

ggplot(qb_features, aes(x = epa_per_play, y = apy_cap_pct)) +
  geom_point(alpha = 0.3) + geom_smooth(method = "loess") +
  labs(title = "Do more efficient get QBs paid more?", 
       x = "passing EPA per play (prior 2 seasons, shrunk)",
       y = "Contract APY as % of cap")

saveRDS(qb_features, "data/qb_features.rds")

# ----- OL -----
source("R/ol_feature_helpers.R")
source("03b_ol_ratings.R")

ol_contracts_clean <- ol_contracts |>
  slice_max(apy, n = 1, by = c(gsis_id, year_signed), with_ties = FALSE)

ol_market <- contracts |>
  mutate(position = if_else(position %in% c("LG", "C", "RG"), "IOL", position))

ol_market <- lapply(c(LT = "LT", RT = "RT", IOL = "IOL"),
                    function(p) pos_market(ol_market, p)) |>
  bind_rows(.id = "spot_group") |>
  select(spot_group, year_signed, market_prev)

ol_features <- build_ol_features(ol_contracts_clean, snap_stats, av_stats,
                                 madden_ratings, load_players(), ol_market)

saveRDS(ol_features, "data/ol_features.rds")