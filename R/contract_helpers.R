# Last real season of each active Wr current contract. OTC counts only new years
# on an extension and void years carry placeholder salary that doesnt count.
# Season is real if it has base salary and cap covers it.
cap_now <- 301.2 # 2026 salary cap in $M, every dollar figure uses this

wr_contract_ends <- function(raw) {
  raw |>
    filter(position == "WR", is_active, !is.na(gsis_id)) |>
    distinct(gsis_id, .keep_all = TRUE) |>
    select(gsis_id, season_history) |>
    unnest(season_history, names_sep = "_") |>
    filter(season_history_year != "Total") |>
    mutate(season = as.integer(season_history_year)) |>
    filter(season_history_base_salary > 0, season_history_cap_number >=
             season_history_base_salary - 0.01 | 
             season_history_base_salary <10) |>
    group_by(gsis_id) |>
    summarise(contract_end = max(season), .groups = "drop")
}

# Each WR current team: most recent OTC season
wr_current_teams <- function(raw) {
  raw |>
    filter(position == "WR", !is.na(gsis_id)) |>
    distinct(gsis_id, .keep_all = TRUE) |>
    select(gsis_id, season_history) |>
    unnest(season_history, names_sep = "_") |>
    filter(season_history_year != "Total") |>
    mutate(season = as.integer(season_history_year)) |>
    group_by(gsis_id) |>
    slice_max(season, n = 1, with_ties = FALSE) |>
    ungroup() |>
    select(gsis_id, current_team = season_history_team)
}