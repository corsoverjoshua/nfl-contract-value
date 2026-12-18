library(nflreadr)
library(dplyr)

# Season totals for every player, regular season
# 2014 and on, 2015 contracts *based* on 2014 stats
stats <- load_player_stats(seasons = 2014:2026,
summary_level = "reg")

dim(stats)

# Receiving stats for all players
# Dont filter by position because the stats data uses one label for the whole
# career, which drops players who switched like Cordarrelle Patterson
receiving_stats <- stats |>
  select(player_id, player_display_name, season,
recent_team, games,
        targets, receptions, receiving_yards,
receiving_tds,
        target_share, receiving_epa)

# Top 10 receivers of 2024
stats |>
  filter(season == 2024, position == "WR") |>
  arrange(desc(receiving_yards)) |>
  head(10)

contracts <- load_contracts()

# Vet WR contracts from the modern era
wr_contracts <- contracts |>
  filter(position == "WR",
         year_signed >= 2015,
         !is.na(gsis_id), # Joining IDs
         is.na(draft_year) | year_signed != draft_year) # drop rookie deals

# Label each stat season with contract year it can inform
receiving_stats_prev <- receiving_stats |>
  mutate(contract_year = season + 1)

# Join contract signed in year X with stats from season X - 1
wr_model_data <- wr_contracts |>
  select(player, team, year_signed, gsis_id, apy,
apy_cap_pct) |>
  left_join(receiving_stats_prev,
            by = c("gsis_id" = "player_id", "year_signed"
= "contract_year"))

nrow(wr_contracts) #contracts going in
nrow(wr_model_data) #rows going out
sum(is.na(wr_model_data$receiving_yards)) #contracts with no stats found

# Compare contracts with and without prior season stats
wr_model_data |>
  mutate(has_stats = !is.na(receiving_yards)) |>
  group_by(has_stats) |>
  summarise(
    n      = n(),
    median = median(apy_cap_pct),
    p90    = quantile(apy_cap_pct, 0.90),
    max    = max(apy_cap_pct)
  )

# The best paid contracts with no stats: who?
wr_model_data |>
  filter(is.na(receiving_yards)) |>
  arrange(desc(apy_cap_pct)) |>
  select(player, team, year_signed, apy_cap_pct) |>
  head(15)