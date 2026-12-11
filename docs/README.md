# GitHub Pages

GitHub Pages serves the site from the root of the `main` branch. The root
index redirects to the catalogue at `/asic-agent-bench/docs/`. The custom
workflow can be run manually if the Pages source switches to GitHub Actions.

For a local preview, run this from the repository root.

~~~sh
python3 -m http.server 8000 --directory docs
~~~

## Adding a test case

Add a card to the catalogue in `index.html`. Use the filter option values for
`data-domain` and `data-difficulty` and a space-separated list for
`data-verification`. Keep the cards in difficulty order so the full catalogue
also works with JavaScript disabled.

## Publishing a campaign

Add results to the `campaigns` list in `results.json`. Each campaign has a
name, a list of runs, and an optional link to detailed data.

| Field | Value |
|---|---|
| name | Campaign name, with a version or date if useful |
| source | Optional link to publishable data and revision |
| runs[].task | Test case ID |
| runs[].harness, runs[].harness_version | Harness name and recorded version |
| runs[].model, runs[].provider | Requested model ID and reported provider |
| runs[].execution | Harbor trial completion, including setup failure or a reached CPU budget |
| runs[].verdict | Independent grader verdict when a submission is available |
| runs[].wall_seconds | Wall time in seconds |
| runs[].grader_wall_seconds | Independent grader elapsed time in seconds |
| runs[].helper_route_attempts | Full routing attempts recorded by the supplied PPA helper |
| runs[].helper_route_attempts_without_end | Recorded attempts without an end event |
| runs[].helper_route_wall_seconds | Sum of durations from recorded end events, including failed builds |
| runs[].cpu_seconds | Measured CPU time in seconds |
| runs[].cost_usd | Cost in USD reported by Harbor |
| runs[].input_tokens, runs[].cached_tokens, runs[].output_tokens | Token counts reported by Harbor |
| runs[].first_qualified_wall_seconds, runs[].first_qualified_cpu_seconds | Capture-clock readings at the first independently validated checkpoint |
| runs[].turns | Count of agent steps in the Harbor trajectory |

Omit unavailable measurements or use null. Link additional provenance in
the campaign data. Keep only data intended for
public release in this directory.

Plots appear when exported runs include checkpoints. Set
`replay_checkpoints = true` in the campaign configuration and supply the
independent grader directory in `grader_root`. This example minimizes a
physical metric.

~~~toml
[physical_metrics.ppa-gcd]
key = "finish__design__instance__area__stdcell"
label = "Standard-cell area (µm²)"
direction = "min"
reference = 51.0592
~~~

The site plots the evaluated points and the best validated value as a
function of wall time or cumulative CPU time. The raw series and best-so-far
series are displayed separately.
Checkpoint details include invalid rows, including runs where every checkpoint failed.
The optional `reference` value draws a horizontal benchmark line. Comparisons
group runs in the same campaign by task, metric, sealed input, image and grader,
and matching VM and budget settings. The chart ends at the shortest observed
checkpoint horizon in the group. Individual tables retain the full evaluated
sequence.

## GitHub Actions

Pull requests that change benchmark inputs or infrastructure run lightweight
catalogue and script checks. To run the full RTL smoke suite in GitHub Actions,
start **Benchmark checks** manually and enable **Build the RTL image and run
all RTL reference and starter checks**. Physical flows and model campaigns run
outside the automatic workflow. GitHub Pages deploys separately from `main`.
