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