library(shiny)
library(dplyr)

current_season <- 2026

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

keep_current <- function(df) {
  df |>
    filter(is_active, through >= current_season) |>
    mutate(team = current_team)
}

ui <- fluidPage(
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
  tabsetPanel(
    tabPanel(
      "Team view",
      selectInput("team", "Pick a team", choices = team_choices),
      checkboxInput("team_current", "Show only current contracts", 
                    value = TRUE),
      tableOutput("team_table")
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
    )
  )
)

server <- function(input, output, session) {
 # Team view: most overpaid first (re-sign decisions)
   output$team_table <- renderTable(digits = 1, {
    df <- contracts
    if (input$team_current) df <- keep_current(df)
    df |>
      filter(team == input$team) |>
      arrange(desc(value_gap_m)) |>
      show_table()
  })
  # Position view: most underpaid first (free-agency)
  output$position_table <- renderTable(digits = 1, {
    df <- contracts
    if (input$pos_current) df <- keep_current(df)
    df |>
      filter(position == input$position) |>
      arrange(value_gap_m) |>
      head(50) |>
      show_table()
  })
  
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
                           sprintf("%.f%%", projected_cap_pct * 100))
      ) |>
      select(Player = player, Team = current_team, Pos = position, Deal = deal,
             `Current ($M)` = current, `Projected ($M)` = projected,
             `Projected (% of cap)` = proj_pct)
  })
}

shinyApp(ui, server)