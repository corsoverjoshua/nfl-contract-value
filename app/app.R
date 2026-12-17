library(shiny)
library(dplyr)

wr_value <- readRDS("data/wr_value.rds")

ui <- fluidPage(
  titlePanel("Fair Market: NFL Contract Value Model", 
             windowTitle = "Fair Market"),
  tableOutput("contracts")
)

server <- function(input, output, session) {
  output$contracts <- renderTable({
    wr_value |>
      select(player, team, year_signed, value_gap_m) |>
      arrange(desc(value_gap_m)) |>
      head(20)
  })
}

shinyApp(ui, server)