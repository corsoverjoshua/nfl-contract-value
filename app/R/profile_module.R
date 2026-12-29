# One definition used by every tab that lists the players
profileUI <- function(id) {
ns <- NS(id)
tagList(uiOutput(ns("card")), tableOutput(ns("stats")))
}

# if selected: a reactive returning one row with id and player or NULL
# player seasons, season stats, current deals, contracts
profileServer <- function(id, selected, player_seasons, current_deals) {
  moduleServer(id, function(input, output, session){
    
    seasons <- reactive({
      req(selected())
      player_seasons |> filter(gsis_id == selected()$gsis_id)
    })
    
    output$card <- renderUI({
      pl <- selected()
      req(pl)
      photo <- seasons()$headshot_url
      photo <- photo[!is.na(photo)][1]
      
      # Profile always shows current deal
      deal <- current_deals |> filter(gsis_id == pl$gsis_id) |> head(1)
      line <- if (nrow(deal) == 0) NULL else {
        gap <- if (is.na(deal$value_gap_m)) "" else
          sprintf(" (gap %+.1f $M)", deal$value_gap_m)
        label <- if (is.na(deal$value_gap_m)) ""
        else "At signing: "
        now <- if (is.na(deal$gap_now_m)) "" else
        sprintf(" | Now: %s (gap %+.1f $M)", deal$verdict_now, deal$gap_now_m)
        p(paste0(deal$team, " | Signed ", deal$year_signed, ", through ",
                 deal$through, " | ", label, deal$verdict, gap, now))
      }
      
      tagList(if (!is.na(photo)) img(src = photo, height = 120), h3(pl$player),
             line)
    })
    
    output$stats <- renderTable({
      validate(need(nrow(seasons()) > 0, "No regular season stats on record."))
      if (identical(selected()$position, "RB")){
        seasons() |>
          select(Season = season, Team = team, Games = games, Carries = carries,
                 `Rush yds` = rush_yards, `Rush TD` = rush_tds, 
                 Rec = receptions, `Rec yds` = yards, `Rec TD` = tds) 
      } else if (identical(selected()$position, "QB")) {
        seasons() |>
          transmute(Season = season, Team = team, Games = games, `Cmp/Att` = 
                      paste0(completions, "/", attempts), 
                    `Pass yds` = pass_yards, `Pass TD` = pass_tds, INT = ints,
                    `Fum lost` = fumbles_lost, `Rush yds` = rush_yards, 
                    `Rush TD` = rush_tds)
      } else if (selected()$position %in% c("OL", "LT", "LG", "C", "RG", "RT")) {
        seasons() |>
          transmute(Season = season, Team = team, Games = games, 
                    Snaps = as.integer(snaps), `Snap share` = paste0(round(100 *
                                            snap_share), "%"))
        } else {
        seasons() |>
          select(Season = season, Team = team, Games = games, Targets = targets,
                 Rec = receptions, Yards = yards, TD = tds) 
      }
    })
  })
}
