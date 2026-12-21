## What the model answers
Given a player's production before he signed a contract, what would the market
normally pay him? The gap between the market and his actual deal is the verdict.

## The data
- Veteran contracts signed from 2015 and later using OverTheCap with nflverse.
Rookie deals are shown but never judged because the wage scale sets them, not
the market.
- Only uses stats from two seasons before the player signed the contract so the
model never sees anything a GM couldn't have known at the time.
- Pay is measured as a share of the salary cap. A 2016 deal and a 2026 deal are
comparable due to this correction. Dollar figures use the 2026 cap ($301.2M)

## How to read a verdict
- **Fair deal:** within ±$1.4M, which is inside the model's normal error.
- **Over/underpaid:** $1.4M to $3M off.
- **Big overpay/bargain:** more than $3M in either direction.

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

The final model's average miss is 71% smaller than that on the baseline.

## Tight ends
**Inputs:** the WR receiving inputs and snap share. The snaps are standing in
for blocking, which the box score stats don't pick up.

**Model:** a plain random forest. A star market adjustment like the WR's was 
tested, but it did not adjust, so TE doesn't use one.

**Accuracy:** trained on the deals through 2023 and tested on 2024 and on.
| Model | Average miss |
|---|---|
| Position average (baseline) | $3.1M |
| Receiving stats only | $1.3M |
| Final (+ snap share) | $1.3M |

The final model's miss is 60% smaller than the baseline and adding snaps
improved it by 6%.

**Where to look out:**
- Old vets on cheap one-year deals (ex. Ertz) look like bargains
- Young TEs paid for upside (ex. Likely) look overpaid.
- Record setting deals (McBride) look overpaid because a forest cannot predict
above the highest pay it was trained on. 

## What it can't see
- Injuries, scheme fit, guarantees and contract structure. 
- Dead money so the team cap totals cover active contracts only.
- The WR star cutoff (3% of the cap) was chosen by reasoning and not separate
data.
- Positions without a model yet show the cap hits but not verdicts.

*Data as of December 2026. Contracts and stats refresh from nflverse.*