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

# Lineman have no box score, so their seasons come from snap counts
ol_ids <- unique(c(readRDS("app/data/ol_value.rds")$gsis_id,
                   readRDS("app/data/ol_rookie_deals.rds")$gsis_id))

ol_seasons <- load_snap_counts(2014:2026) |>
  filter(game_type == "REG") |>
  arrange(week) |>
  group_by(pfr_id = pfr_player_id, season) |>
  summarise(team = last(team), games = n(), snaps = sum(offense_snaps),
            snap_share = mean(offense_pct), .groups = "drop") |>
  inner_join(load_players() |>
               filter(!is.na(pfr_id)) |>
               select(gsis_id, pfr_id, headshot_url = headshot), 
             by = "pfr_id") |>
               filter(gsis_id %in% ol_ids, !gsis_id %in% app_players) |>
               select(-pfr_id)
             
             player_seasons <- bind_rows(player_seasons, ol_seasons) |>
               arrange(gsis_id, desc(season))

# One row per player per season
stopifnot(!any(duplicated(player_seasons[c("gsis_id", "season")])))

saveRDS(player_seasons, "app/data/player_seasons.rds")