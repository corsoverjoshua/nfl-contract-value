# Contract helpers is shared by every position

cap_now <- 301.2 # 2026 salary cap in $M, every dollar figure uses this

# Position settings: one row per position
pos_settings <- tibble::tribble(
  ~position, ~star_cutoff,
  "WR", 0.03,
  "TE", Inf, # plain forest only, snaps model won, hybrid added nothing
  "RB", Inf, # plain forest only, rushing model won, market added nothing
  "QB", 0.05,
  "OL", 0.02
)

# Look up hybrid cutoff for one position
star_cutoff_for <- function(pos) {
  cutoff <- pos_settings$star_cutoff[pos_settings$position == pos]
  if (length(cutoff) != 1) stop("No star_cutoff set for position ", pos)
  cutoff
}

# Veteran contracts at one position have an id we can join on
pos_contracts <- function(contracts, pos) {
 contracts |>
  filter(position == pos,
         year_signed >= 2015,
         !is.na(gsis_id), # Joining IDs
         is.na(draft_year) | year_signed != draft_year) # drop rookie deals
}

# Market level for one position: highest top-5 average APY
# (% of cap) from the two seasons before each signing year
# Using only earlier years means no peeking at the future (no leakage)
pos_market <- function(contracts, pos) {
  contracts |>
    filter(position == pos, year_signed >= 2013) |>
    group_by(year_signed) |>
    summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5])) |>
    arrange(year_signed) |>
    mutate(market_prev = pmax(lag(top5_avg, 1), lag(top5_avg, 2))) |>
    select(year_signed, market_prev)
}
  
# Last real season of each active contract at one position. 
# OTC counts only new years on an extension and void years carry placeholder
# salary that doesnt count. Season only real with base salary and cap number.

contract_ends <- function(raw, pos) {
  raw |>
    filter(position == pos, is_active, !is.na(gsis_id)) |>
    distinct(gsis_id, .keep_all = TRUE) |>
    select(gsis_id, season_history) |>
    unnest(season_history, names_sep = "_") |>
    filter(season_history_year != "Total") |>
    mutate(season = as.integer(season_history_year)) |>
    filter(season_history_base_salary > 0, season_history_cap_number >=
             season_history_base_salary - 0.01 | 
             season_history_base_salary < 10) |>
    group_by(gsis_id) |>
    summarise(contract_end = max(season), .groups = "drop")
}

# Each player's current team at one position: most recent OTC season
current_teams <- function(raw, pos) {
  raw |>
    filter(position == pos, !is.na(gsis_id)) |>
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

# Old WR names kept so 06 and 07 still run without change
wr_contract_ends <- function(raw) contract_ends(raw, "WR")
wr_current_teams <- function(raw) current_teams(raw, "WR")

# The five line spots share one model. Keep the real spots in its own column
ol_spots <- c("LT", "LG", "C", "RG", "RT")

label_ol <- function(contracts) {
  contracts |>
    mutate(
      spot = position,
      position = if_else(position %in% ol_spots, "OL", position)
    )
}