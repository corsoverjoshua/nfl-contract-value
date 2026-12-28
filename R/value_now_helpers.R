blend_value_now <- function(now_df) {
  now_df |>
    mutate(value_signing_pct = apy_cap_pct - value_gap_m / cap_now, weight_now =
             games / (games + 17), 
           value_blend_pct = weight_now * value_now_pct + (1 - weight_now) *
             value_signing_pct, 
           gap_now_m = (apy_cap_pct - value_blend_pct) *
             cap_now, change = gap_now_m - value_gap_m)
}

now_input <- function(active, raw, season) {
  raw |>
    filter(gsis_id %in% active$gsis_id) |>
    distinct(gsis_id, .keep_all = TRUE) |>
    transmute(player, team, gsis_id, draft_year, draft_round, 
              year_signed = season + 1)
}

market_next <- function(raw, pos, season) {
  top5 <- raw |>
    filter(position == pos, year_signed %in% c(season - 1, season)) |>
    group_by(year_signed) |>
    summarise(top5_avg = mean(sort(apy_cap_pct, decreasing = TRUE)[1:5]))
  tibble(year_signed = season + 1, market_prev = max(top5$top5_avg))
}

predict_value_now <- function(features, model, model_market = NULL,
                              star_cutoff = Inf) {
  pred_rf <- predict(model,
                     data = features)$predictions
  
  value<- pred_rf
  if (!is.null (model_market))
  {
    pred_market <- predict(model_market,
                           data = features)$predictions * features$market_prev
    
    value <- if_else(pred_rf >= star_cutoff, pred_market, pred_rf)
  }
  features |>
    mutate(value_now_pct = value)
}

value_now <- function(pos, value_file, raw, receiving_stats, players, season,
                      model, model_market = NULL, star_cutoff = Inf, 
                      snaps = NULL, rushing = NULL, passing = NULL) {
  active <- readRDS(value_file) |> filter(is_active, through >= season)
  features <- now_input(active, raw, season) |>
  build_features(receiving_stats, players, market_next(raw, pos, season),
                 k = 4, snaps = snaps, rushing = rushing, passing = passing)
  
  # Judge "now" against the market the deal was signed in
  features <- features |>
    select(-market_prev) |>
    left_join(active |> distinct(gsis_id, .keep_all = TRUE) |>
                select(gsis_id, market_prev), by = "gsis_id")
  
  features |>
    predict_value_now(model, model_market, star_cutoff) |>
    select(gsis_id, value_now_pct, games) |>
    inner_join(active |>
               select(gsis_id, player, apy_cap_pct, value_gap_m), 
               by = "gsis_id") |> blend_value_now()
}