library(dplyr)
library(nflreadr)

# Everyone the app can show
app_players <-
  unique(c(readRDS("app/data/wr_value.rds")$gsis_id,
           readRDS("app/data/wr_rookie_deals.rds")$gsis_id,
           readRDS("app/data/te_value.rds")$gsis_id,
           readRDS("app/data/te_rookie_deals.rds")$gsis_id,
           readRDS("app/data/rb_value.rds")$gsis_id,
           readRDS("app/data/rb_rookie_deals.rds")$gsis_id,
           readRDS("app/data/qb_value.rds")$gsis_id,
           readRDS("app/data/qb_rookie_deals.rds")$gsis_id))

player_seasons <- load_player_stats(2014:2026,
                                    summary_level = "reg") |>
  filter(player_id %in% app_players) |>
  transmute(gsis_id = player_id, season, team = recent_team, games, targets,
            receptions, yards = receiving_yards, tds = receiving_tds, carries,
            rush_yards = rushing_yards, rush_tds = rushing_tds, completions,
            attempts, pass_yards = passing_yards, pass_tds = passing_tds,
            ints = passing_interceptions, 
            fumbles_lost = sack_fumbles_lost + rushing_fumbles_lost,
            headshot_url) |>
  arrange(gsis_id, desc(season))

# One row per player per season
stopifnot(!any(duplicated(player_seasons[c("gsis_id", "season")])))

saveRDS(player_seasons, "app/data/player_seasons.rds")