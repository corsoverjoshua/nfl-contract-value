# NFL Contract Value Model
Predicts what an NFL player "should" be paid as a percentage of the salary cap
from his on-field stats, and flags those who are overpaid and underpaid.

## User stories
- As a GM, I pick my team and see each player's actual pay next to his predicted
fair pay, so I know who to re-sign and who to let walk.
- As a GM in free agency, I pick a position and see every contract ranked from
the most underpaid to most overpaid, so I can find good steals.

## Data
Free public data from nflverse (`nflreadr`): OverTheCap contracts, player
season stats, and player birth dates.

Lineman ratings and Approximate Value come from 
github.com/theedgepredictor/nfl-madden-data (Madden Launch ratings and Pro
Football Reference). Raw files are not included.

## Data decisions
- Target: `apy_cap_pct` (average pay per year as a share of the salary cap)
contracts from different years are comparable as the salary cap grows
- Modern era only (2015+) older years were barely tracked
- Veteran contracts only: rookie deals are set by draft slot not performance
- Each contract uses stats from the seasons before it was signed to avoid
leakage
- Stats are not filtered by position because the stats data gives a player one
position label for his whole career (dropped players like Cordarrelle Patterson)
- Version 1 is limited to WR (TE, RB, QB and OL added later), and drops contracts 
with no stats in past 2 season they are mostly minimum salary anyway.
- One contract per player per year (Largest), since a lot of depth guys are
signed and cut a lot. this cut the contract count in half.
- Features use the two seasons before signing, as per-game rates, so missed
games don't project bad play.
- Undrafted players get draft round 8 and 'undrafted' flag
- Traded and waiver players are listed by OTC under every team ("NYG/CLE").
The app uses the signing team and 36 waiver-claim contracts done by hand on
Over the Cap across 5 positions.
- OTC years counts only new years on extensions, so the end is the last real
season in the cap history, void years are excluded. Used Davante Adams to spot
check this. 
- Feature building is one shared function (`R/feature_helpers.R`) used for both
training and projection, so new players get exactly the same features. Verified
identical to the original code with `all.equal`. OL has its own in 
R/ol_feature_helpers.R, since linemen don't have a box score.
- `06` stops with an error if any contract still lists more than one team, since
OTC can edit old records when it refreshes.
- The 11 position groups broken down, grouped some into O-line, special teams, 
and added FB to RB. I did this to limit the amount of bars on the chart to make
it cleaner. The cap is $301.2M for 2026.
- Rookie deals are shown but not judged: Rookie pay is set by the wage scale
and draft slot, not the market. Kept out of training and verdicts but labeled.
- Undrafted players: OTC fills in `draft_year` for undrafted players so rookie
deals are split by `draft_round`. A missing round means "Undrafted rookie".
- Team cap drill-down data: `08_team_cap.R` also saves one row per player and
checks that the players add up to the chart totals.
- Profile stats: (`09_player_profiles.R` -> `player_seasons.rds`): nflverse
regular seasons totals from 2014 to 2026, only for players the app can show.
(779 of 805 have at least one season). The team shown for a season is the team
he finished it with, a mid season trade shows the second team. Photos are NFL
headshot links from the same data, uses the newest one.

## Findings so far
- Recent form matters most: last season's yards per game is strongest
- Draft round still pays: at the same production, each later draft round is 
worth about 0.15% of the cap space less per year
- Age adds little once experience and recent production are known
- Better features beat fancier models: v2 and v3 changed only the inputs
- The WR market reset in 2022-2024: the top deals jumped from 9% to 12-13% of
the cap space. Modeling pay relative to the prior market took out the under
prediction of stars. Bias went from -2.1% to around 0%
- The WR market is a barbell: the median vet deal is $0.84M, the 75th percentile
$1.40M, the 90th $3.6M and 97th $13.4M based on 2025 cap dollars. Most are near
the minimum
- Most WR contracts are fairly priced at 72% with 1,679 contracts. Overpays
skew big (131 big vs 82 regular) because pay has no limit, while underpays can
be capped and are also less likely for a player to sign.
- Projected 2027 WR market: top deals around 11.7% of the cap. Puka Nacua 
projects at the top (~12% of the cap).
- Parker Washington projects about Rashee Rice despite having similar per-game
production, mainly because the availability (26 vs 18 games played) which
matches scouting intuition.
- How deals aged: young TEs paid for upside (Likely, McBride) are growing into
their deals, while WRs with 2026 drop-off (Waddle, AJ Brown) went from fair or 
underpaid at signing to big overpays now. 

### Results: random forest on the test set (contracts signed 2024 to 2026)
| Version | Change | MAE | RMSE | vs. baseline |
|---|---|---|---|---|
| v1 | Two-season per-game stats | 0.0063 | 0.0121 | 60% better |
| v2 | + recent form, age, availability | 0.0053 | 0.0103 | 66% better |
| v3 | + shrinkage for small samples | 0.0049 | 0.0093 | 69% better |
| v4 | + market reset: hybrid of regular and market-relative forests | 0.0046 | 0.0088 | 71% better |

Baseline = predicting the average contract for everyone (MAE 0.0159).
Random forest beat linear and log-linear regression in every version.

## Value tiers
- Big bargain: $3M or more under
- Underpaid: $1.4M to $3M under
- Fair deal: within $1.4M
- Overpaid: $1.4M to $3M over
- Big Overpay: $3M or more over

- These cut offs because the fair band (±$1.4M) is the model's typical error.
A smaller gap is within the model's error, so it can be over or under paid.
Big (+-$3M) is around 1% of the cap, and around the price jump from a minimum
salary depth WR to a top-10% veteran deal. A gap that big means paying a rotation
player's salary for depth production or vice versa.
- Big bargain 127, Underpaid 121, Fair 1,220, Overpaid 72, Big overpay 139.
- QBs use a wider band: fair within $4.4M, big over $9M. The QB model misses
around $4.4M, so a smaller gap could be a model error.

## Known limitations
- The model only sees past production while teams pay for the future, can't price
upside or decline
- No data on injuries, special teams values or QB quality
- Errors are bigger on expensive contracts, so gaps on stars are less certain
- Projections for players coming off rookie deals extrapolate from a model
trained on veteran contracts, so they are less certain.
- No team/offense context: a good back on a bad offense looks worse 
(Jonathan Taylor).
- QBs released while their old team still owes them money can sign for the
minimum, so they look like huge bargains (Russell Wilson 2024).
- Running QBs can still be priced too low (Lamar Jackson 2023: $42M over).
- OL ratings are opinions, not film grades. AV for 2025 is an estimate, and 2026
AV is not out yet, so "Verdict now" reuses 2025.
- Top lineman are still predicted around $4M too low.

## Future Improvements
- Use snap counts instead of games, so partial games don't pull down per-game
rates.
- Defense next
- Define WR1/WR2/WR3 roles by player share of team targets. Can say "paid like a
WR1, produced like WR3"
- Tier contracts by percent gap as well as dollars.
- Show uncertainty
- Move market formula and 0.03 hybrid rule into shared functions
- Load 2013 stats so 2015 contracts get two seasons of history.

## App (in progress)
`app/app.R` is a Shiny app with three views:
- Team view: pick a team to see its WR contracts, most overpaid first for 
re-sign decisions.
- Position view: pick a position to see contracts league-wide, underpaid first
for finding free agency steals.
- Upcoming free agents: WRs whose deals end after this season (vet and rookie),
with current pay next to the model projected next contract.
- A Team cap tab that shows a team's 2026 cap by position group, with a hover
breakdown for the combined groups (O-line, RB/FB, special teams).
- Drill-down: click a position bar to highlight and list that team's players
in the group with their 2026 cap hits. WRs show the model's verdict on over or
under paid. Click the bar again or press "Show all groups", to reset. The
selection carries over when you switch teams on purpose so you can compare one
position across the league team by team.
- Verdict columns appear only for positions that have a model
- Player profiles: click any row in the Team view to see players photo,
contract, and season by season stats, newest first. Players with no stats
show "no regular season stats on record" instead of an empty table.
- Styled app with `bslib`. One accent blue across the app and team tabs use
each team logo and primary color from nflverse. The selected cap bar takes
the team color, and the rest stay gray.
- Player profiles everywhere: click a player on any tab and see his photo,
current deal and season by season stats. Built once as a Shiny module
(`app/R/profile_module.R`) and reused on every tab. The module get the data
as arguments so it had no hidden dependencies.
- Profiles always show the current deal
- In the cap drill-down, only positions with a model are clickable so none are 
empty when you click on a different position
- All tables share (`clean_table()`) which makes it sortable, searchable, 25
rows per page.
- Upcoming free agents (WR, TE, RB): players whose deals end after 2026 with a 
projected next contract at the 2026 cap. TE uses its own model (receiving +
snap share, plain random forest); WR still uses hybrid. 89 TEs, 67 with enough
games to project. RB uses RB model (receiving + rushing). Small samples get
pulled toward an average back and pass-catching back can project higher
than their rushing suggests.
- Older TEs likely to project too high because model can't see age driven 
decline that the market may price in.
- `07_projections.R` now has `upcoming_deals(raw, pos)` function, checked it to
see if it reproduces the WR list exactly
- Verdict now: for running contracts, "Verdict now" and "Gap now" re-judge the
deal with the player's last two seasons, blended with the at signing value by
games played (games / (games + 17)), so one injured or bad year doesn't swing
it too far. The profile card shows "At signing" vs "now". `10_value_now.R` does
this for every position with one `value_now()` call (`R/value_now_helpers.R`).
OL has its own section.
- Team cap shows 2026 or 2027. Bars come from each player's cap hit that season.
The summary (active, dead money, cap space) is hand copied from Over the Cap team
table. 2027 uses OTC projected $327M cap.
- RB model in the app (receiving + rushing features). Deals paid like a top-5 
player at signing show "Top of market" instead of overpaid, since the model
can't predict above its highest training deals. "Verdict now" for those deals
is judged on how much the gap grew since signing ("Top of market, slipping"
for $1.4M-$3M, "Big overpay" beyond $3M). RB profiles also show rushing stats.

Team and Position view have a "Show only current contracts" box. With it on,
deals are listed under the player's current team; with it off, under the team
that signed the deal. Dollars are at the 2026 cap ($301.2M)

Players without enough recent games to project are listed as "No projection"
rather than not showing up.

Run it: run `06_rankings.R`, `07_projections.R`, `08_team_cap.R`, 
`09_player_profiles.R`, `10_value_now.R` then open `app/app.R` and click Run App.

## Positions
Each position has its own model, trained the same way with features chosen by
testing (a feature stays if it improves the test score).
| Position | Contracts | Model | Test MAE | vs. baseline |
|---|---|---|---|---|
| WR | 1,679 | Hybrid: regular + market-relative forest | 0.0046 (~$1.4M) | 71% better |
| TE | 843 | Forest, receiving + snap share | 0.0042 (~$1.3M) | 60% better |
| RB | 967 | Forest, receiving + rushing | 0.0031 (~$0.9M) | 64% better |
| QB | 547 | Hybrid: regular + market-relative forest, passing + rushing | 0.0146 (~$4.4M) | 64% better |
| OL | 2,090 | Hybrid: snaps + AV + Madden block ratings | 0.0059 (~$1.8M) | 61% better |

- TE: snap share stands in for blocking (no free blocking stats) and improved
the model by around 6%.
- RB: rushing features improved it 35%. Snap shared added nothing because
touches per game already show workhorse or a committee back. Explosive run rate
= runs of 12+ yards per carry.
- QB: rushing was close to a tie on the 2024+ test (only 16 starter deals), but
on all 547 deals, using predictions from trees that never saw the deal, it cut 
the average miss from $4.3M to $4.1M and on starters from $11.7M to $10.8M.
- OL: lineman have no box score stats and film grades are not free, so Madden
run and pass block ratings stand in for them. Before the market step, adding
them cut the average miss from $2.0M to $1.9M, which is 8%.
- OL is one model for all five positions. Pay is compared to the market for left
tackle, right tackle or interior (C, LG, RG), since a good LT is around 77% more
than a good RT deal. 
- Only ratings released before the season leading up to the deal are used so a
contract can't affect its own rating.
- The market adjustment only helps WRs, QBs and OL. The markets jumped and 
stayed up. The RB market fell in 2023 and the TE market stayed the same.
- Top of market: a deal paying at or above the prior top-5 average for the 
position is labeled "Top of market" instead of overpaid. A random forest can't 
predict above the biggest deals it has seen, so stars would always look overpaid.