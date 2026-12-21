# Each team's cap spending on active contracts in one season by position group
# Dead money is not in the OTC data so the rest is shown as one block
library(dplyr)
library(tidyr)
library(nflreadr)

cap_season <- 2026
cap_total <- 301.2 # 2026 salary cap in $M

raw <- load_contracts()

active_players <- raw |>
  distinct(otc_id, .keep_all = TRUE) |>
  select(player, position, otc_id, gsis_id, season_history) |>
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
  ))
  # Chart data: players added up by team, group and position
  active_cap <- active_players |>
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

# Player rows so the app can list who is inside position bar
team_cap_players <- active_players |>
  transmute(team = season_history_team, pos_group, position, player, gsis_id,
            cap_m = season_history_cap_number) |>
  arrange(team, pos_group, desc(cap_m))

# Logos and colors for the app
teams <- load_teams() |>
  select(team = team_nick, abbr = team_abbr, logo = team_logo_espn,
         color = team_color, color2 = team_color2)

# Every team in app must have logo or would be blank
stopifnot(all(unique(team_cap$team) %in% teams$team))

saveRDS(teams, "app/data/teams.rds")

# The players must add up to the same active total as the chart
stopifnot(abs(sum(team_cap_players$cap_m, na.rm = TRUE) - sum(active_cap$cap_m))
          < 0.01)

saveRDS(team_cap_players, "app/data/team_cap_players.rds")

# OTC team totals (Hand copied from Dec 21 2026) shows cap space and dead money
otc_cap <- readr::read_csv("inputs/otc_cap_space.csv") |>
  mutate(across(c(cap_space, active, dead_money), \(x) x / 1e6))

stopifnot(nrow(otc_cap) == 64,
          all(otc_cap$team %in% readRDS("app/data/teams.rds")$team))

saveRDS(otc_cap, "app/data/team_cap_otc.rds")