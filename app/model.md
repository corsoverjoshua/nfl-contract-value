## What the model answers
Given a player's production before he signed a contract, what would the market
normally pay him? The gap between the market and his actual deal is the verdict.

## The data
- Veteran contracts signed from 2015 and later using Over The Cap with nflverse.
Rookie deals are shown but never judged because the wage scale sets them, not
the market.
- Only uses stats from the two seasons before the player signed the contract so 
the model never sees anything a GM couldn't have known at the time.
- Pay is measured as a share of the salary cap. A 2016 deal and a 2026 deal are
comparable due to this correction. Dollar figures use the 2026 cap ($301.2M).

## How to read a verdict
- **Fair deal:** within ±$1.4M, which is inside the model's normal error.
- **Over/underpaid:** $1.4M to $3M off.
- **Big overpay/bargain:** more than $3M in either direction.
- **Top of market:** paid like a top-5 player at signing. The model can't 
predict above the highest deals it has seen, so these aren't called overpaid.

- QBs use wider bands: fair ±$4.4M, big ±$9M.
- OL uses slightly wider bands: fair ±1.8M, big ±3.6M.

## How deals have aged ("Verdict now")

The main verdict judges a contract on the day it was signed: given what the 
player had done, was the price fair then? Players change after they sign, so 
for contracts still running we ask another question, what would he be worth
if he signed today? (based on the last two seasons).

One bad or injured year should not erase the original judgement, so the two 
values are blended together. Recent seasons count in proportion to games
played: weight = games / (games + 17). A player with 34 games over the two 
seasons gets around two-thirds weight on recent form. A player with 8 games gets
around one-third.

"Verdict now" uses the same tiers as the main verdict. 

**Read with care:** the 2026 season is still in progress. Missed games from
injury look the same as a decline because the model has no injury data. It also
has no QB context, so a receiver on a weak passing offense can look like he's 
declining (e.g. Jefferson 2025-2026). Rookie deals are not judged. 

## Wide receivers
**Inputs:** production per game (shrunk toward the average for smaller samples),
last season's yards per game, games played, age, years of experience, and
draft round.

**Model:** a random forest learns what similar receivers were paid based on
their stats. Stars are priced against the market: for deals over 3% of the cap, 
the model predicts pay relative to the top-5 WR deals of the past 2 years.
Without this, it would under-price every star after a market reset.

**Accuracy:** The model was trained on deals through 2023 and was tested on 
deals from 2024 and on, which it had not seen before.

| Model | Average miss |
|---|---|
| Position average (baseline) | $4.8M |
| Linear regression | $3.2M |
| Random forest (first version) | $1.9M |
| Random forest (improved features) | $1.5M |
| Final model (+ market adjustment for stars) | $1.4M |

The final model's average miss is 71% smaller than the baseline.

## Tight ends
**Inputs:** the WR receiving inputs and snap share. The snaps are standing in
for blocking, which the box score stats don't pick up.

**Model:** a plain random forest. A star market adjustment like the WR's was 
tested, but it did not help, so TE doesn't use one.

**Accuracy:** trained on the deals through 2023 and tested on 2024 and on.

| Model | Average miss |
|---|---|
| Position average (baseline) | $3.1M |
| Receiving stats only | $1.3M |
| Final (+ snap share) | $1.3M |

The final model's miss is 60% smaller than the baseline and adding snaps
improved it by 6%.

**Watch out for:**
- Old vets on cheap one-year deals (e.g. Ertz) look like bargains
- Young TEs paid for upside (e.g. Likely) look overpaid.
- Record setting deals (McBride) look overpaid because a forest cannot predict
above the highest pay it was trained on. 

## Running backs
**Inputs**: the receiving stats plus rushing: carries, rushing yards, and TDs 
per game, rushing EPA, fumbles, touches per game, last season's rushing yards
per game, and explosive-run rate (runs of 12+ yards). Plain random forest.

**Accuracy:** trained on deals through 2023, tested on 2024 and on.

| Model | Typical error (2026 cap) |
|---|---|
| Baseline (average deal) | $2.6M |
| Receiving stats only | $1.4M |
| + rushing stats (final) | $0.9M |

64% better than the baseline. Rushing stats cut the error by 35%. Snap counts
added nothing for RBs because touches already show a back's role.

**Top of market:** deals paid like a top-5 player at signing (Barkley, Gibbs, 
etc) are labeled "Top of market" instead of overpaid, because the model can't
predict above the highest deals it has seen. This also applies to WR and TE.
Their "verdict now" is judged on how much the gap grew since signing their 
respective contracts. "Top of market, slipping" means the gap grew $1.4M-$3M:
still productive, but a step below the form he was paid for. Growth over $3M
outputs "Big overpay".

**Read with care:**
- No injury data: an injured season looks like a decline (Chubb 2024).
- No offense context: line quality and scheme aren't in the model (Taylor).
- The market punishes age more than the model does, so older backs can look like
bargains. 
- Deals signed in December are prorated and can look cheaper (Mixon 2026).

## What it can't see
- Injuries, scheme fit, leadership and locker-room value, guarantees and contract 
structure. 
- Dead money and cap space come from a hand-copied Over the Cap snapshot from 
(Dec 21 26), does not update on its own.
- The WR star cutoff (3% of the cap) was chosen by reasoning and not separate
data.
- Positions without a model yet show the cap hits but not verdicts.

## Quarterbacks
**Inputs:** passing per game (attempts, yards, TDs), last season's passing yards
per game, EPA per play, CPOE, interception, sack and explosive-pass rates (shrunk
towards the league average for smaller samples), and 5 rushing features.

**Model:** hybrid like WR. Deals at 5% of the cap and up are prices against the
top-5 QB deals of the prior two years.

**Accuracy:** trained on deals through 2023, tested on 2024 and on.
Average miss $4.4M, 64% better than the baseline. QB deals are big so the verdict
bands are made wider: fair within ±$4.4M, big is over ±$9M.

**Watch out for:** 
- Rewards passing volume, so high attempt QBs can look better than they are 
(Herbert rated over Allen at signing).
- Undervalues rushing QBs (Lamar 2023 shows $42M over).
- No injury or suspension data: Watson (0 games in 2021, barely has played since)
and Hurts (hurt most of 2026) are hard to read for the model.
- Near-minimum deals when an old team still pays (Wilson 2024) look like bargains.
- "Verdict now" is judged against the market at signing, so it only moves when
the player's play changes. 

## Offensive line
**Inputs:** snaps and games, age, experience, draft round, spot on the line,
Approximate Value (Pro Football Reference), and Madden block ratings.

**Why Madden?** Linemen have no box score, and real blocking grades are paid data.
Madden ratings stand in for film grades. They stayed in because they cut the 
average miss by 8% in testing.

**Model:** one hybrid model for all five spots. Deals at 2% of the cap and up are
priced against the market for LT, RT, or interior line.

**Accuracy:** trained on deals through 2023, tested on 2024 and on.

| Model | Average miss |
|---|---|
| Position average (baseline) | $4.6M |
| Snaps + Approximate Value | $2.0M |
| + Madden block ratings | $1.9M |
| Final model (+ market adjustment) | $1.8M |

**Watch out for:**
- The best linemen come out around $4M too low.
- No injury data, so missed games look like decline.
- Aging veterans on short deals often look like bargains.
- Spots come from Over the Cap and may not match where a player lines up now.
- 2026 Approximate Value is not out yet, so "Verdict now" reuses 2025.

Madden ratings and Approximate Value comes from theedgepredictor/nfl-madden-data
on GitHub.

*Data as of December 2026. Contracts and stats refresh from nflverse.*