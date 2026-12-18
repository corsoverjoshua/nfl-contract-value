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

# Load data once, when app starts
contracts <- readRDS("data/wr_value.rds") |>
  mutate(
    verdict = case_when(
      value_gap_m >= 3     ~ "Big overpay",
      value_gap_m >= 1.25  ~ "Overpaid",
      value_gap_m > -1.25  ~ "Fair deal",
      value_gap_m > -3     ~ "Underpaid",
      value_gap_m <= -3    ~ "Big bargain"
    )
  )

upcoming <- readRDS("data/wr_upcoming.rds")
cap_2025 <- 279.2 # projections and pay are shown at the 2025 cap

# Drop down choices come from the data, new teams or positions automatic
team_choices <- sort(unique(contracts$team))
position_choices <- sort(unique(contracts$position))

# Turns any set of contracts into the table output
show_table <- function(df) {
  df |>
    mutate(
      value_gap_m = round(value_gap_m, 1),
      year_signed = as.character(year_signed),
      through = as.character(through)
    ) |>
    select(
      Player = player,
      Team = team,
      Pos = position,
      Signed = (year_signed),
      Through = (through),
      Verdict = verdict,
      `Gap ($M)` = value_gap_m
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

ui <- fluidPage(
  theme = bs_theme(
    version = 5,
    primary = "#257de0",
    base_font = font_google("Inter"),
    heading_font = font_google("Inter")
  ),
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
  tabsetPanel(
    tabPanel(
      "Team view",
      selectInput("team", "Pick a team", choices = team_choices),
      uiOutput("team_header"),
      checkboxInput("team_current", "Show only current contracts", 
                    value = TRUE),
      DTOutput("team_table"),
      uiOutput("profile_card"),
      tableOutput("profile_stats")
    ),
    tabPanel(
      "Position view",
      selectInput("position", "Pick a position", choices = position_choices),
      checkboxInput("pos_current", "Show only current contracts",
                    value = TRUE),
      tableOutput("position_table")
    ),
    tabPanel(
      "Upcoming free agents",
      p("WRs whose contracts end after the ", current_season, " season, with the
        model's projected next contract. ", "Dollars are at the 2025 salary cap
        ($279.2M)."),
      selectInput("fa_position", "Pick a position",
                  choices = sort(unique(upcoming$position))),
      checkboxInput("fa_show_all", "Include players without enough recent games
                    to project",
                    value = FALSE),
      tableOutput("fa_table")
    ),
    tabPanel(
      "Team cap",
      selectInput("cap_team", "Pick a team", choices = team_choices),
      uiOutput("cap_header"),
      textOutput("cap_summary"),
      plotlyOutput("cap_chart"),
      actionButton("cap_clear", "Show all groups"),
      h4(textOutput("cap_group_title")),
      tableOutput("cap_players")
    ),
    tabPanel("How the model works",
             includeMarkdown("model.md"))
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
    datatable(show_table(team_rows()), selection = "single", rownames = FALSE,
              options = list(pageLength = 25))
  })
  
  # Full row for the player the user clicked
  selected_player <- reactive ({
    i <- input$team_table_rows_selected
    if (is.null(i)) NULL else team_rows()[i, ]
  })
  
  # Every season of record for the player, newest first
  selected_seasons <- reactive({
    req(selected_player())
    player_seasons |> filter(gsis_id == selected_player()$gsis_id)
  })
  
  output$profile_card <- renderUI({
    pl <- selected_player()
    req(pl)
    # Latest available photo
    photo <- selected_seasons()$headshot_url
    photo <- photo[!is.na(photo)][1]
    gap <- if (is.na(pl$value_gap_m)) "" else sprintf(" (gap %+.1f $M)",
                                                      pl$value_gap_m)
    
    tagList(
      if (!is.na(photo)) img(src = photo, height = 120),
      h3(pl$player),
      p(paste0(pl$team, " | Signed ", pl$year_signed, ", through ", pl$through,
               " | ", pl$verdict, gap))
    )
  })
  
  output$profile_stats <- renderTable({
    validate(need(nrow(selected_seasons()) > 0,
                  "No regular-season stats on record."))
    selected_seasons() |>
      select(Season = season, Team = team, Games = games, Targets = targets,
             Rec = receptions, Yards = yards, TD = tds)
  })
  
  # Position view: most underpaid first (free-agency)
  output$position_table <- renderTable({
    df <- contracts
    if (input$pos_current) df <- keep_current(df)
    df |>
      filter(position == input$position) |>
      arrange(value_gap_m) |>
      head(50) |>
      show_table()
  }, digits = 1, na = "")
  
  output$fa_table <- renderTable({
    fa <- upcoming |> filter(position == input$fa_position)
    if (!input$fa_show_all) {
      fa <- fa |> filter(!is.na(projected_m))
    }
    
    fa |>
      arrange(desc(projected_m)) |>
      mutate(
        deal = if_else(rookie_deal, "Rookie", "Veteran"),
        current = sprintf("%.1f", apy_cap_pct * cap_2025),
        projected = if_else(is.na(projected_m), "No projection",
                            sprintf("%.1f", projected_m)),
        proj_pct = if_else(is.na(projected_cap_pct), "",
                           sprintf("%.1f%%", projected_cap_pct * 100))
      ) |>
      select(Player = player, Team = current_team, Pos = position, Deal = deal,
             `Current ($M)` = current, `Projected ($M)` = projected,
             `Projected (% of cap)` = proj_pct)
  })
  
  output$cap_header <- renderUI(team_header(input$cap_team))
  
  output$cap_summary <- renderText({
    tc <- team_cap |> filter(team == input$cap_team)
    sprintf("2026 cap: $%.1fM | Active contracts: $%.1fM | %s: $%.1fM",
            cap_total,
            sum(tc$cap_m[tc$pos_group != other_label]),
            other_label,
            sum(tc$cap_m[tc$pos_group == other_label]))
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
      filter(team == input$cap_team, pos_group != other_label) |>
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
         xaxis = list(title = "Cap dollars on active contracts ($M)"),
         yaxis = list(title = "") |>
           event_register("plotly_click")
       )
  })
  
  output$cap_group_title <- renderText({
    if (is.null(cap_group())) "Click a bar to see the players in that group"
    else paste(input$cap_team, cap_group(), "contracts in", current_season)
  })
  
  output$cap_players <- renderTable({
    req(cap_group())
    # Current WR verdicts, one per player, sit next to cap hit
    verdicts <- keep_current(contracts) |>
      distinct(gsis_id, .keep_all = TRUE) |>
      select(gsis_id, verdict, value_gap_m)
    
    team_cap_players |>
      filter(team == input$cap_team, pos_group == cap_group()) |>
      left_join(verdicts, by = "gsis_id") |>
      select(Player = player, Pos = position, `Cap hit ($M)` = cap_m,
             Verdict = verdict, `Gap ($M)` = value_gap_m)
  }, digits = 2, na = "")
}

rookie_deals <- readRDS("data/wr_rookie_deals.rds")

contracts <- readRDS("data/wr_value.rds") |>
  # existing tiers unchanged
  mutate(verdict = case_when(value_gap_m >= 3     ~ "Big overpay",
                             value_gap_m >= 1.25  ~ "Overpaid",
                             value_gap_m > -1.25  ~ "Fair deal",
                             value_gap_m > -3     ~ "Underpaid",
                             value_gap_m <= -3    ~ "Big bargain"
                    )) |> 
  bind_rows(rookie_deals)

shinyApp(ui, server)