# Each team's cap spending on active contracts in one season by position group
# Dead money is not in the OTC data so the rest is shown as one block
library(dplyr)
library(tidyr)
library(nflreadr)

cap_season <- 2026
cap_total <- 301.2 # 2026 salary cap in $M

raw <- load_contracts()

active_cap <- raw |>
  distinct(otc_id, .keep_all = TRUE) |>
  select(player, position, otc_id, season_history) |>
  unnest(season_history, names_sep = "_") |>
  filter(season_history_year == as.character(cap_season)) |>
  mutate(pos_group = case_when(
    position == "QB" ~ "QB",
    position %in% c("RB", "FB") ~ "RB",
    position == "WR" ~ "WR",
    position == "TE" ~ "TE",
    position %in% c("LT", "LG", "C", "RG", "RT") ~ "O-line",
    position == "ED" ~ "Edge",
    position == "IDL" ~ "Interior DL",
    position == "LB" ~ "LB",
    position == "CB" ~ "CB",
    position == "S" ~ "S",
    position %in% c("K", "P", "LS") ~ "Special teams"
  )) |>
  group_by(team = season_history_team, pos_group, position) |>
  summarise(cap_m = sum(season_history_cap_number, na.rm = TRUE), 
            .groups = "drop")

# Whatever the active contracts don't use
other_cap <- active_cap |>
  group_by(team) |>
  summarise(cap_m = cap_total - sum(cap_m)) |>
  mutate(pos_group = "Dead money, cap space and other", position = NA)

team_cap <- bind_rows(active_cap, other_cap)

# Checks 32 teams with every position mapped to a group
stopifnot(n_distinct(team_cap$team) == 32,
          !any(is.na(team_cap$pos_group)))

saveRDS(team_cap, "app/data/team_cap.rds")