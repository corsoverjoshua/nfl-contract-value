# Lineman ratings, credit: github.com/theedgepredictor/nfl-madden-data
library(dplyr)

repo <- paste0("https://raw.githubusercontent.com/",
"theedgepredictor/nfl-madden-data/e8ad059d888171950e0fe3a6809f093a2ca81037/",
"data/madden/dataset/"
)

dir.create("data/madden", showWarnings = FALSE)

for (yr in 2013:2026) {
  file <- paste0("data/madden/", yr, ".parquet")
  if (!file.exists(file)) {
    download.file(paste0(rep, yr, ".parquet"), file, mode = "wb")
  }
}

files <- list.files("data/madden", full.names = TRUE)

read_madden <- function(file) {
  nanoparquet::read_parquet(file) |>
    select(player_id, season, run_block = runblocking, pass_block = passblocking,
           madden_overall = overallrating, rating_source)
}

madden_ratings <- lapply(files, read_madden) |>
  bind_rows()

av_repo <- paste0("https://raw.githubusercontent.com/theedgepredictor/",
                  "nfl-madden-data/e8ad059d888171950e0fe3a6809f093a2ca81037/",
                  "data/pfr/approximate_value/"
)

dir.create("data/av", showWarnings = FALSE)

for (yr in 2013:2025) {
  file <- paste0("data/av/", yr, ".csv")
  if (!file.exists(file)) {
    download.file(paste0(av_repo, yr, ".csv"), file)
  }
}

av_files <- list.files("data/av", full.names = TRUE)

av_stats <- lapply(av_files, read.csv) |>
  bind_rows() |>
  filter(!is.na(player_id)) |>
  group_by(pfr_id = player_id, season) |>
  summarise(av = sum(approximate_value), .groups = "drop") |>
  inner_join(
    nflreadr::load_players()|>
      filter(!is.na(pfr_id), !is.na(gsis_id)) |>
      select(pfr_id, gsis_id),
    by = "pfr_id"
  ) |>
  select(gsis_id, season, av)
