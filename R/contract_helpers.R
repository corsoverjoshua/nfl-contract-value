# Last real season of each active Wr current contract. OTC counts only new years
# on an extension and void years carry placeholder salary that doesnt count.
# Season is real if it has base salary and cap covers it.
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