# Train the final forests for one position and rank the contracts.
# Returns a list: value (ranked vet deals), rookie, and both models
rank_position <- function(pos, features_df, features, raw, manual_teams) {
  f_pay <- reformulate(features, response = "apy_cap_pct")
  f_rel <- reformulate(features, response = "pay_vs_market")
  
  # Final models: both forests trained on all contracts
  set.seed(42)
  rf_final <- ranger(f_pay, data = features_df, num.trees = 500)
  set.seed(42)
  rf_final_market <- ranger(f_rel, data = features_df, num.trees = 500)
  
  cutoff <- star_cutoff_for(pos) # WR 0.03, TE Inf, RB Inf
  
  # Out-of-bag predictions combined with the hybrid rule
  value <- features_df |>
    mutate(
      pred_rf = rf_final$predictions,
      pred_rf_market = rf_final_market$predictions * market_prev,
      predicted_cap_pct = if_else(pred_rf >= cutoff, pred_rf_market, pred_rf),
      value_gap = apy_cap_pct - predicted_cap_pct, # + over, - under
      value_gap_m = value_gap * cap_now, # $M at 2026 cap
      top_market = apy_cap_pct >= market_prev # paid like a top 5 player
    )
  
  # Signing team for traded players 
  signing_teams <- raw |>
    filter(position == pos, grepl("/", team)) |>
    select(gsis_id, year_signed, season_history) |>
    unnest(season_history, names_sep = "_") |>
    filter(season_history_year == as.character(year_signed)) |>
    distinct(gsis_id, year_signed, signing_team = season_history_team)
  
  # Keep the largest contract per player per year
  contract_status <- raw |>
    filter(position == pos, !is.na(gsis_id)) |>
    group_by(gsis_id, year_signed) |>
    slice_max(apy, n = 1, with_ties = FALSE) |>
    ungroup() |>
    select(gsis_id, year_signed, years, is_active)
  
  # Real contract end for active deals. OTC' `years` count only the new years on
  # an extension, and void years carry place holder salary that doesn't count on
  # cap. a season is real if cap number includes base salary
  ends <- contract_ends(raw, pos)
  
  # Current team: the team in the player's most recent OTC season.
  # Need current contracts, since a traded player's deal is on new team cap.
  teams_now <- current_teams(raw, pos)
  
  value <- value |>
    left_join(contract_status, by = c("gsis_id", "year_signed")) |>
    mutate(through = year_signed + years - 1) |>
    left_join(ends, by = "gsis_id") |>
    mutate(through = if_else(is_active & !is.na(contract_end),
                             as.numeric(contract_end), through)) |>
    select(-contract_end)
  
  # Active WR rookie deals: shown in the app for context, never judged or trained
  rookie_deals <- raw |>
    filter(position == pos, is_active, !is.na(gsis_id), 
           year_signed == draft_year) |>
    distinct(gsis_id, .keep_all = TRUE) |>
    left_join(ends, by = "gsis_id") |>
    left_join(teams_now, by = "gsis_id") |>
    transmute(player, gsis_id, position = pos, year_signed, 
              through = contract_end, is_active = TRUE, team = current_team,
              current_team, verdict = if_else(is.na(draft_round),
              "Undrafted rookie", "Rookie deal"), value_gap_m = NA_real_)
  
  # A player can't be both a vet and rookie deal
  stopifnot(!any(rookie_deals$gsis_id %in% value$gsis_id
                 [value$is_active]))
  value <- value |>
    left_join(teams_now, by = "gsis_id") |>
    left_join(signing_teams, by = c("gsis_id", "year_signed")) |>
    left_join(manual_teams, by = c("gsis_id", "year_signed")) |>
    mutate(
      signing_team = coalesce(signing_team, manual_team), 
      team = if_else(grepl("/", team) & !is.na(signing_team), signing_team,
                     team),
      position = pos
    ) |>
    select(-signing_team, -manual_team)
  
  stopifnot(!any(grepl("/", value$team)))
  
  list(value = value, rookie_deals = rookie_deals, rf_final = rf_final,
       rf_final_market = rf_final_market)
}

slash_check <- function(pos, features_df, raw, manual_teams) {
  sign <- raw |>
    filter(position == pos, grepl("/", team)) |>
    select(gsis_id, year_signed, season_history) |>
    tidyr::unnest(season_history, names_sep = "_") |>
    filter(season_history_year == as.character(year_signed)) |>
    distinct(gsis_id, year_signed)
  features_df |>
    filter(grepl("/", team)) |>
    anti_join(sign, by = c("gsis_id", "year_signed")) |>
    anti_join(manual_teams, by = c("gsis_id", "year_signed")) |>
    select(player, gsis_id, year_signed, team)
}