# Builds model features for one positions contracts from the two seasons before.
# Which position depends on the deals and market you pass in. Pass snaps =
# snap_stats to add snap features

build_features <- function(deals, receiving_stats, players, market,
                              k = 4, snaps = NULL) {
  two_season_stats <- deals |>
    select(gsis_id, year_signed) |>
    inner_join(receiving_stats, by = c("gsis_id" = "player_id"),
               relationship = "many-to-many") |>
    filter(season >= year_signed - 2,
           season <= year_signed - 1) |>
    group_by(gsis_id, year_signed) |>
    summarise(
      last_games     = sum(games[season == year_signed - 1]),
      last_yards     = sum(receiving_yards[season == year_signed - 1]),
      seasons_played = n(),
      games          = sum(games),
      targets        = sum(targets),
      receptions     = sum(receptions),
      rec_yards      = sum(receiving_yards),
      rec_tds        = sum(receiving_tds),
      rec_epa        = sum(receiving_epa, na.rm = TRUE),
      .groups = "drop"
    )
  
  features <- deals |>
    inner_join(two_season_stats, by = c("gsis_id", "year_signed")) |>
    left_join(players, by = "gsis_id") |>
    left_join(market, by = "year_signed") |>
    mutate(
      years_exp        = year_signed - draft_year,
      yards_per_game   = rec_yards / (games + k),
      targets_per_game = targets / (games + k),
      tds_per_game     = rec_tds / (games + k),
      epa_per_game     = rec_epa / (games + k),
      undrafted        = is.na(draft_round),
      draft_round      = coalesce(draft_round, 8L),
      last_season_ypg  = last_yards / (last_games + k),
      yards_trend      = last_season_ypg - yards_per_game,
      age              = year_signed - 
        as.integer(substr(as.character(birth_date), 1, 4))) |>
    filter(!is.na(years_exp), !is.na(age))


# Snap features (TE): only when snap data is passed in
if (!is.null(snaps)) {

# Snap share over the same two seasons before signing
snap_window <- deals |>
  select(gsis_id, year_signed) |>
  inner_join(snaps |> select(gsis_id, season, snap_games, offense_snaps,
                             snap_pct), by = "gsis_id", relationship = 
               "many-to-many") |>
  filter(season >= year_signed -2,
         season <= year_signed - 1) |>
  group_by(gsis_id, year_signed) |>
  summarise(
    last_snap_pct = sum(snap_pct[season == year_signed - 1]),
    offense_snaps = sum(offense_snaps),
    snap_pct = weighted.mean(snap_pct, snap_games),
    .groups = "drop"
  )

features <- features |>
  inner_join(snap_window, by = c("gsis_id", "year_signed")) |>
  mutate(targets_per_snap = if_else(offense_snaps > 0, targets / 
                                      offense_snaps, 0))
}
  features
}

# Old WR name kept so 04, 06 and 07 still run unchanged
build_wr_features <- function(deals, receiving_stats, players, wr_market,
                              k = 4) {
  build_features(deals, receiving_stats, players, wr_market, k)
}