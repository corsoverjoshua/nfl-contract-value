library(shiny)
library(dplyr)

contracts <- readRDS("data/wr_value.rds") |>
  mutate(
    verdict = case_when(
      value_gap_m >= 3     ~ "Big overpay",
      value_gap_m >= 1.25  ~ "Overpaid",
      value_gap_m > -1.25  ~ "Fair deal",
      value_gap_m > -3     ~ "Underpaid",
      value_gap_m < -3    ~ "Big bargain"
    )
  )

ui <- fluidPage(
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
  tableOutput("contracts")
)

server <- function(input, output, session) {
  output$contracts <- renderTable(digits = 1, {
    contracts |>
      arrange(desc(value_gap_m)) |>
      head(20) |>
      mutate(value_gap_m = round(value_gap_m, 1)) |>
      select(
        Player = player,
        Team = team,
        Pos = position,
        Signed = year_signed,
        Verdict = verdict,
        'Gap ($M)' = value_gap_m
      )
  })
}

shinyApp(ui, server)