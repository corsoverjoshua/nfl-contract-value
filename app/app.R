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

ui <- fluidPage(
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
  checkboxInput("current_only", "Show only current contracts", value = TRUE),
  tabsetPanel(
    tabPanel(
      "Team view",
      selectInput("team", "Pick a team", choices = team_choices),
      tableOutput("team_table")
    ),
    tabPanel(
      "Position view",
      selectInput("position", "Pick a position", choices = position_choices),
      tableOutput("position_table")
    )
  )
)

server <- function(input, output, session) {
  shown <- reactive({
    if (input$current_only) {
      contracts |> filter(is_active, through >= current_season) |>
        mutate(team = current_team)
    } else {
      contracts
    }
  })
  
 # Team view: most overpaid first (re-sign decisions)
   output$team_table <- renderTable(digits = 1, {
    shown() |>
      filter(team == input$team) |>
      arrange(desc(value_gap_m)) |>
      show_table()
  })
  # Position view: most underpaid first (free-agency)
  output$position_table <- renderTable(digits = 1, {
    shown() |>
      filter(position == input$position) |>
      arrange(value_gap_m) |>
      head(50) |>
      show_table()
  })
}

shinyApp(ui, server)