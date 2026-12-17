library(shiny)
library(dplyr)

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
    mutate(value_gap_m = round(value_gap_m, 1)) |>
    select(
      Player = player,
      Team = team,
      Pos = position,
      Signed = as.integer(year_signed), 
      Verdict = verdict,
      `Gap ($M)` = value_gap_m
    )
}

ui <- fluidPage(
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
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
 # Team view: most overpaid first (re-sign decisions)
   output$team_table <- renderTable(digits = 1, {
    contracts |>
      filter(team == input$team) |>
      arrange(desc(value_gap_m)) |>
      show_table()
  })
  # Position view: most underpaid first (free-agency)
  output$position_table <- renderTable(digits = 1, {
    contracts |>
      filter(position == input$position) |>
      arrange(value_gap_m) |>
      head(50) |>
      show_table()
  })
}

shinyApp(ui, server)