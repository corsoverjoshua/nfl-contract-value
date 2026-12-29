library(shiny)
library(dplyr)
library(markdown)
library(plotly)
library(DT)
library(bslib)

current_season <- 2026
team_cap <- readRDS("data/team_cap.rds")
cap_total <- 301.2
other_label <- "Dead money, cap space and other"
team_cap_players <- readRDS("data/team_cap_players.rds")
player_seasons <- readRDS("data/player_seasons.rds")
teams <- readRDS("data/teams.rds")
team_cap_otc <- readRDS("data/team_cap_otc.rds")

verdict_from_gap <- function(gap, top = FALSE, fair = 1.4, big = 3) {
  case_when(top & gap >= fair ~ "Top of market",
            gap >= big ~ "Big overpay",
            gap >= fair ~ "Overpaid",
            gap > -fair ~ "Fair deal",
            gap > -big ~ "Underpaid",
            gap <= -big ~ "Big bargain")
}

# Load data once, when app starts
rookie_deals <- bind_rows(readRDS("data/wr_rookie_deals.rds"),
                          readRDS("data/te_rookie_deals.rds"),
                          readRDS("data/rb_rookie_deals.rds"),
                          readRDS("data/qb_rookie_deals.rds"),
                          readRDS("data/ol_rookie_deals.rds"))

contracts <- bind_rows(readRDS("data/wr_value.rds"),
                       readRDS("data/te_value.rds"),
                       readRDS("data/rb_value.rds"),
                       readRDS("data/qb_value.rds"),
                       readRDS("data/ol_value.rds")) |>
  mutate(fair = case_when(position == "QB" ~ 4.4, 
                          position == "OL" ~ 1.8,
                          TRUE ~ 1.4),
         big = case_when(position == "QB" ~ 9, 
                         position == "OL" ~ 3.6,
                         TRUE ~ 3),
         verdict = verdict_from_gap(value_gap_m, top_market, fair, big)) |>
  bind_rows(rookie_deals)

upcoming <- bind_rows(readRDS("data/wr_upcoming.rds"),
                      readRDS("data/te_upcoming.rds"),
                      readRDS("data/rb_upcoming.rds"),
                      readRDS("data/qb_upcoming.rds"),
                      readRDS("data/ol_upcoming.rds"))

cap_now <- 301.2 # projections and pay are shown at the 2026 cap

value_now <- bind_rows(readRDS("data/wr_value_now.rds"),
                       readRDS("data/te_value_now.rds"),
                       readRDS("data/rb_value_now.rds"),
                       readRDS("data/qb_value_now.rds"),
                       readRDS("data/ol_value_now.rds"))

contracts <- contracts |>
  left_join(value_now, by = "gsis_id") |>
  mutate(gap_now_m = if_else(is_active & through >= current_season, gap_now_m,
                             NA),
         value_now_m = if_else(is_active & through >= current_season, 
                               value_now_m, NA),
         verdict_now = case_when(
           top_market & gap_now_m - value_gap_m >= big ~ "Big overpay",
             top_market & gap_now_m - value_gap_m >= fair ~ "Top of market, 
           slipping", TRUE ~ verdict_from_gap(gap_now_m, top_market, fair, big)))

# Drop down choices come from the data, new teams or positions automatic
team_choices <- sort(unique(contracts$team))
position_choices <- sort(unique(contracts$position))

# Turns any set of contracts into the table output
show_table <- function(df) {
  df |>
    mutate(
      value_gap_m = round(value_gap_m, 1),
      year_signed = as.character(year_signed),
      through = as.character(through),
      paid_m = round(apy_cap_pct * cap_now, 1),
      model_m = round(apy_cap_pct * cap_now - value_gap_m, 1),
      gap_now_m = round(gap_now_m, 1),
      pos_label = coalesce(spot, position)
    ) |>
    select(
      Player = player,
      Team = team,
      Pos = pos_label,
      Signed = (year_signed),
      Through = (through),
      `Paid ($M/yr)` = paid_m,
      `Model ($M/yr)` = model_m,
      `Verdict at signing` = verdict,
      `Gap at signing ($M)` = value_gap_m,
      `Verdict now` = verdict_now,
      `Gap now ($M)` = gap_now_m
    )
}

# Team logo and name with a bar in the team color
team_header <- function(team_name) {
  t <- teams[teams$team == team_name, ]
  div(
    style = paste0("display:flex; align-items:center; gap:12px;",
                   "border-bottom:4px solid ", t$color, ";",
                   "padding-bottom:8px; margin:12px 0;"),
    img(src = t$logo, height = 56),
    h2(team_name, style = "margin:0;")
  )
}

keep_current <- function(df) {
  df |>
    filter(is_active, through >= current_season) |>
    mutate(team = current_team)
}

# One look for every table in app
clean_table <- function(df, selection = "single") {
  datatable(df, selection = selection, rownames = FALSE, 
            options = list(pageLength = 25))
}

ui <- fluidPage(
  theme = bs_theme(
    version = 5,
    primary = "#257de0",
    base_font = font_google("Inter"),
    heading_font = font_google("Inter")
  ),
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
  p(class = "text-muted", "Grades every current  QB, WR, TE, RB and OL contract 
  against what the player's production was worth, at signing and now.
    Data as of December 28, 2026."),
  tabsetPanel(
    tabPanel(
      "Team view",
      selectInput("team", "Pick a team", choices = team_choices),
      uiOutput("team_header"),
      checkboxInput("team_current", "Show only current contracts", 
                    value = TRUE),
      DTOutput("team_table"),
      profileUI("team_profile")
    ),
    tabPanel(
      "Position view",
      selectInput("position", "Pick a position", choices = position_choices),
      checkboxInput("pos_current", "Show only current contracts",
                    value = TRUE),
      DTOutput("position_table"),
      profileUI("pos_profile")
    ),
    tabPanel(
      "Upcoming free agents",
      p("Players whose contracts end after the ", current_season, " season, with the
        model's projected next contract. ", "Dollars are at the 2026 salary cap
        ($301.2M).", " A blank projection means not enough recent games to 
        project."),
      selectInput("fa_position", "Pick a position",
                  choices = sort(unique(upcoming$position))),
      checkboxInput("fa_show_all", "Include players without enough recent games
                    to project",
                    value = FALSE),
      DTOutput("fa_table"),
      profileUI("fa_profile")
    ),
    tabPanel(
      "Team cap",
      selectInput("cap_team", "Pick a team", choices = team_choices),
      radioButtons("cap_season", "Season", choices = c(2026, 2027),
                   inline = TRUE),
      uiOutput("cap_header"),
      textOutput("cap_summary"),
      plotlyOutput("cap_chart"),
      actionButton("cap_clear", "Show all groups"),
      h4(textOutput("cap_group_title")),
      DTOutput("cap_players"),
      profileUI("cap_profile")
    ),
    tabPanel("How the model works",
             includeMarkdown("model.md"))
  ),
  tags$footer(
    style = "margin-top : 40px; padding: 16px 0; border-top: 1px solid #ddd;
    color: #666;", "Built by Joshua Corsover | ", tags$a("LinkedIn", target = 
                                                           "_blank",
                         href = "https://www.linkedin.com/in/joshua-corsover/"),
    " | ", tags$a("GitHub", target = "_blank", href = 
                    "https://github.com/corsoverjoshua/nfl-contract-value")
  )
  
)

server <- function(input, output, session) {
 # Team view: most overpaid first (re-sign decisions)
 # Team view rows in display order shared by table and profile
  output$team_header <- renderUI(team_header(input$team))
  
  team_rows <- reactive({
    df <- contracts
    if (input$team_current) df <- keep_current(df)
    df |>
      filter(team == input$team) |>
      arrange(desc(value_gap_m))
  })
  
  output$team_table <- renderDT({
    clean_table(show_table(team_rows()))
  })
  
  # Full row for the player the user clicked
  selected_player <- reactive ({
    i <- input$team_table_rows_selected
    if (is.null(i)) NULL else team_rows()[i, ]
  })
    
  profileServer("team_profile", selected_player, player_seasons,
                keep_current(contracts))
  
  # Position view: most underpaid first (free-agency)
  position_rows <- reactive({
    df <- contracts
    if (input$pos_current) df <- keep_current(df)
    df |>
      filter(position == input$position) |>
      arrange(value_gap_m)
  })
  
  output$position_table <-
    renderDT(clean_table(show_table(position_rows())))
  
  position_player <- reactive({
    i <- input$position_table_rows_selected
    if (is.null(i)) NULL else position_rows()[i, ]
  })
  
  profileServer("pos_profile", position_player, player_seasons, 
                keep_current(contracts))
  
  fa_rows <- reactive({
    fa <- upcoming |> filter(position == input$fa_position)
    if (!input$fa_show_all) { fa <- fa |>
      filter(!is.na(projected_m))
    }
    fa |> arrange(desc(projected_m))
  })
  
  output$fa_table <- renderDT({
    fa_rows() |>
      mutate(
        pos_label = coalesce(spot, position),
        deal = if_else(rookie_deal, "Rookie", "Veteran"),
        current = round(apy_cap_pct * cap_now, 1),
        projected = round(projected_m, 1),
        proj_pct = round(projected_cap_pct * 100, 1)
      ) |>
      select(Player = player, Team = current_team, Pos = pos_label, Deal = deal,
             `Current ($M)` = current, `Projected ($M)` = projected,
             `Projected (% of cap)` = proj_pct) |> clean_table()
  })
  
  fa_player <- reactive({
    i <- input$fa_table_rows_selected
    if (is.null(i)) NULL else fa_rows()[i, ]
  })
  
  profileServer("fa_profile", fa_player, player_seasons, 
                keep_current(contracts))
  
  output$cap_header <- renderUI(team_header(input$cap_team))
  
  output$cap_summary <- renderText({
    year <- as.numeric(input$cap_season)
    o <- team_cap_otc |>
      filter(team == input$cap_team, season == year)
    note <- if (year > current_season) " (projected cap $327M)" else ""
    sprintf("%d%s: Active contracts $%.1fM | Dead money $%.1fM | Cap space 
            $%.1fM (Over the Cap, Dec 21 2026)", year, note, o$active,
            o$dead_money, o$cap_space)
  })
  
 # The selected position group : NULL means no selection and every bar blue
  cap_group <- reactiveVal(NULL)
  # Clicking a bar selects it, and clicking the same bar clears it
  observeEvent(suppressWarnings(event_data("plotly_click", source = "cap")),
  {
    clicked <- event_data("plotly_click", source = "cap")$customdata
    if (identical(clicked, cap_group())) cap_group(NULL)
    else cap_group(clicked)
  })
  
  # Button is way back for someone who doesn't click twice
  observeEvent(input$cap_clear, cap_group(NULL))
  
  output$cap_chart <- renderPlotly({
    groups <- team_cap |>
      filter(team == input$cap_team, season == as.numeric(input$cap_season),
             pos_group != other_label) |>
      arrange(desc(cap_m)) |>
      group_by(pos_group) |>
      summarise(
        total = sum(cap_m),
        detail = if (n() > 1) paste0(position, ": $",
                              sprintf("%.1f", cap_m), "M",collapse = "<br>")
        else ""
      ) |>
      mutate(hover = paste0("<b>", pos_group, ": $",
                            sprintf("%.1f", total), "M</b><br>", detail))
    
    team_color <- teams$color[teams$team == input$cap_team]
    # Clicked group in the team color and rest gray
    groups$bar_color <- if (is.null(cap_group()))
      team_color else
        ifelse(groups$pos_group == cap_group(), team_color, "#c9ced6")
   
     plot_ly(
       groups, 
       x = ~total,
       y = ~reorder(pos_group, total),
       type = "bar",
       orientation = "h",
       marker = list(color = groups$bar_color),
       customdata = ~pos_group,
       source = "cap",
       hovertext = ~hover,
       hoverinfo = "text"
     ) |>
       layout(
         xaxis = list(title = paste(input$cap_season, 
         "cap dollars on active contracts ($M)")),
         yaxis = list(title = "") 
         ) |>
           event_register("plotly_click")
  })
  
  output$cap_group_title <- renderText({
    if (is.null(cap_group())) "Click a bar to see the players in that group"
    else paste(input$cap_team, cap_group(), "contracts in", input$cap_season)
  })
  
  cap_rows <- reactive({
    req(cap_group())
    team_cap_players |>
      filter(team == input$cap_team, season == as.numeric(input$cap_season),
             pos_group == cap_group())
  })
  
  output$cap_players <- renderDT({
    # Current WR verdicts, one per player, sit next to cap hit
    verdicts <- keep_current(contracts) |>
      distinct(gsis_id, .keep_all = TRUE) |>
      select(gsis_id, verdict, value_gap_m, verdict_now, gap_now_m)
    
    players <- cap_rows() |>
      left_join(verdicts, by = "gsis_id") |>
      transmute(Player = player, Pos = position, `Cap hit ($M)` = round(cap_m, 2),
               `Verdict at signing` = verdict, 
               `Gap at signing ($M)` = round(value_gap_m, 1), `Verdict now` =
                 verdict_now, `Gap now ($M)` = round(gap_now_m, 1))
    
    # Only positions with a model get verdict and clickable profile
    has_model <- cap_group() %in% c(contracts$position, "O-line")
    if (!has_model) players <- select(players, Player, Pos, `Cap hit ($M)`)
    clean_table(players, selection = if (has_model) "single" else "none")
  })
  
  cap_player <- reactive({
    i <- input$cap_players_rows_selected
    if (is.null(i)) NULL else cap_rows()[i, ]
  })
  
  profileServer("cap_profile", cap_player, player_seasons, 
                keep_current(contracts))
}


shinyApp(ui, server)
