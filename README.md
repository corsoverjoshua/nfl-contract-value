# NFL Contract Value Model

Predicts what an NFL player "should" be paid as a percentage of the salary cap
from his on-field stats, and flags those who are overpaid and underpaid.

## User stories
- As a GM, I pick my team and see each player's actual pay next to his predicted
fair pay, so I know who to re-sign and who to let walk.
- As a GM in free agency, I pick a position and see every contract ranked from
the most underpaid to most overpaid, so I can find good steals.

## Data
Free public data from nflverse ('nflreadr'): OverTheCap contracts and player
season stats.

## Data decisions
- Target: 'apy_cap_pct' (average pay per year as a share of the salary cap)
contracts from different years are comparable as the salary cap grows
- Modern era only (2015+) older years were barely tracked
- Veteran contracts only: rookie deals are set by draft slot not performance
- Each contract uses stats from the seasons before it was signed to avoid
leakage
- Stats are not filtered by position because the stats data gives a player one
position label for his whole career (dropped players like Cordarrelle Patterson)
- Version 1 is limited to WR, and drops contracts with no stats in past 2 seasons
they are mostly minimum salary anyway
- One contrac per player per year (Largest), since a lot of depth guys are
signed and cut a lot. this cut the contract count in half.
- Features use the two seasons before signing, as per-game rates, so missed
games don't project bad play.
- Undrafted players get draft round 8 and 'undrafted' flag

## Future Improvements
- Use snap counts instead of games, so partial games don't pull down per-game
rates.

## Findings so far
- A linear model on WR stats explains about 58% of the variation in pay
- yards per game, tds per game, years of experience and draft round are the 
strongest predictors.
- Draft round still pays: at the same production, each later draft round is
worth about 0.15% of the cap less per year
- Random Forest is the best model: 60% lower error than the baseline on unseen
2024-2026 contracts. It is still underpredicting star contracts by around 2.7%
due to market growth of WRs

### Model v1 results (test set: contracts signed 2024 to 2026)
| Model | MAE | RMSE |
|---|---|---|
| Baseline (average) | 0.0159 | 0.0268 |
| Linear regression | 0.0106 | 0.0162 |
| Log-linear regression | 0.0080 | 0.0184 |
| Random forest | 0.0063 | 0.0121 |

Known v1 blind spot: rankings flag young players on second contracts as 
"overpaid" and aging veterans as "underpaid", because the model only sees
past production while teams pay for the future