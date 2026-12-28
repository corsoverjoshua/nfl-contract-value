# Lineman features. Starts from snap counts, lineman don't get box scores

build_ol_features <- function(deals, snap_stats, av_stats, madden_ratings,
                              players, market, k = 4) {
  deals |>
    select(player, team, gsis_id, year_signed, spot, draft_year, draft_round,
           apy, apy_cap_pct) |>
    inner_join(snap_stats, by = "gsis_id", relationship = "many-to-many") |>
    filter(season >= year_signed - 2, season <= year_signed - 1) |>
    group_by(player, team, gsis_id, year_signed, spot, draft_year, draft_round,
             apy, apy_cap_pct) |>
    summarise(
      seasons_played = n(),
      last_games = sum(snap_games[season == year_signed - 1]),
      last_snaps = sum(offense_snaps[season == year_signed - 1]),
      total_games = sum(snap_games),
      total_snaps = sum(offense_snaps),
      .groups = "drop"
    ) |>
    mutate(snaps_per_game = total_snaps / (total_games + k)) |>
    left_join(av_stats |>
                transmute(gsis_id, year_signed = season + 1, last_av = av),
              by = c("gsis_id", "year_signed")) |>
    left_join(madden_ratings |>
                transmute(gsis_id = player_id, year_signed = season +1,
                          run_block, pass_block, madden_overall, rating_source),
              by = c("gsis_id", "year_signed")) |>
    mutate(last_av = coalesce(last_av, 0)) |>
    left_join(players |> select(gsis_id, birth_date), by = "gsis_id") |>
    mutate(
      age = year_signed - as.numeric(substr(birth_date, 1, 4)),
      years_exp = coalesce(year_signed - draft_year, age - 23),
      undrafted = as.integer(is.na(draft_round)),
      draft_round = coalesce(draft_round, 8),
      run_block = coalesce(run_block, 65),
      pass_block = coalesce(pass_block, 65),
      madden_overall = coalesce(madden_overall, 57),
      is_lt = as.integer(spot == "LT"),
      is_rt = as.integer(spot == "RT"),
      spot_group = if_else(spot %in% c("LT", "RT"), spot, "IOL")
    ) |>
    left_join(market, by = c("spot_group", "year_signed")) |>
    mutate(pay_vs_market = apy_cap_pct / market_prev)
}