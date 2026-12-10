# Fleet performance baseline

## v0.246.2 — ordered miner dispatch (2026-12-09)

One reservation ledger follows roster order through the hull pass and through group mining commands. The search considers Metals before Crystals, reuses each owner's access and depot geometry, and calculates rock-to-depot costs on demand. Clear-space bounds skip fields that cannot beat the current choice. Warehouse headroom and rock depletion are checked at use.

Matched headless Windows runs used Godot 4.7.2, a Ryzen 5 7600X, the seeded Radial logistics scenario (seed 827), and 40 batches at 1×. The steady p95 excludes the opening tick.

| Hulls (miners) | First tick before → after | Steady p95 before → after | Batches over 100 ms |
| --- | ---: | ---: | ---: |
| 200 (50) | 1,120 → 95 ms | 46 → 39 ms | 1 → 0 |
| 400 (100), run 1 | 2,262 → 181 ms | 77 → 82 ms | 1 → 1 |
| 400 (100), run 2 | 2,232 → 176 ms | 80 → 84 ms | 1 → 1 |

All miners dispatched on the opening tick in both versions. Every roster-ordered field, rock and access anchor and all 120 full-state replay hashes matched. A separate 400-hull detailed run put first-tick field selection at 2,045 → 48 ms. The remaining 400-hull miss is the opening batch.

## v0.246.1 — fine combat target cells (2026-12-09)

Stance acquisition and automatic mount fallback share a lazy 128-unit grid of frozen hull and structure positions. They traverse occupied cells by minimum distance and keep checking cells whose bounds tie the best eligible target. Mounts check focus before querying the grid. A cloud-witness cache miss uses the same grid spacing to find live sight sources by cloud and vision group.

Matched headless Windows runs used Godot 4.7.2, a Ryzen 5 7600X, seed 827, eight hostile factions and 40 batches at 1×. The `battle_clear` and `battle_cloud_edge` scenarios share the same initial fleet positions. The edge scenario adds one cloud with its boundary through the fleet center.

| Workload | Stance and fallback candidate visits | Combat p95 (ms) | Batch p95 (ms) | Batches over 100 ms |
| --- | ---: | ---: | ---: | ---: |
| 200, clear | 1,623,228 → 231,862 | 73.8 → 70.2 | 102.1 → 98.2 | 4 → 1 |
| 400, clear | 6,678,727 → 775,332 | 181.9 → 112.2 | 236.6 → 160.3 | 35 → 29 |
| 200, cloud edge | 1,668,980 → 244,450 | 82.5 → 68.0 | 110.7 → 87.4 | 4 → 0 |
| 400, cloud edge | 6,581,804 → 756,793 | 223.2 → 135.0 | 277.1 → 184.3 | 37 → 30 |

Separate instrumented runs counted candidates and matched ordered stance and mount target IDs, accumulated damage and lethal-hit attribution on all 160 batches. Cloud-edge witness visits on cache misses fell from 62,432 to 5,286 at 200 hulls and from 203,887 to 10,946 at 400 hulls, excluding the one-time per-frame source indexing pass. All 160 full-state replay hashes (`--replay`) and 12 checkpoints from the 400-hull mixed battle matched. Both 400-hull cases still miss the 100 ms budget on most batches.

## v0.243.30 — reuse nebula sight witnesses during combat (2026-12-08)

Stance and mount checks reuse the same cloud-visibility result for a target and viewing team within one combat pass. Cloak visibility remains live; the cache is discarded before the next pass. Maps without clouds skip the cache.

Matched Windows Godot 4.7.2 headless runs, seed 827, 400 starting Fighters across eight hostile sides, 40 batches at 1×. Spread fleets start on an 800-unit ring around the same cloud edge. The clear control uses the dense starting positions with the clouds removed.

| Workload | Batch p95 before → after | Combat p95 before → after | Batches over 100 ms |
| --- | ---: | ---: | ---: |
| Dense cloud edge | 292.56 → 209.03 ms | 244.22 → 173.97 ms | 37 → 37 |
| Spread cloud edge | 626.85 → 308.88 ms | 593.58 → 275.91 ms | 35 → 32 |
| Clear-space control | 151.65 → 135.49 ms | 112.53 → 101.63 ms | 24 → 10 |

Eight full-state replay checkpoints matched per workload. The clear control is a guard against a regression, not evidence of a general speedup: separate runs varied. Both cloud-edge workloads still miss the 100 ms budget.

Not shipped: trying the previous blocking edge first for each exterior fog sample increased native vision p95 (41.68–41.98 to 44.35–45.49 ms). Whole-frame p95 varied across repeats, including a large baseline inspector spike; no reproducible client FPS improvement. Moving a range rejection earlier in the authority witness scan also worsened the dense case, despite reducing the spread case's p95.

## v0.243.28 — exact nebula disk reuse (2026-12-08)

Reuse cached disk row widths at exact cell centers and skip exterior rays that stay on the same side of every retained cloud edge. Keep complete clipped stamps reusable across updates. A rejected experiment skipped already-covered rows but discarded partial stamps, worsening native cloud-edge vision p95 from 50.29 to 165.00 ms.

In a fixed input probe, all 24 coverage unions of 400 moving sight sources matched v0.243.27 exactly. Stamp union p95 improved from 40.60 to 35.72 ms. The probe measures vision stamps only, not rendering or simulation.

Matched Windows Godot 4.7.2 live native captures, 400 Fighters, seed 827, 720 frames per run. The edge case started with 162 hulls inside the cloud; all 400 hulls moved over 80 units in each run.

| Metric | v0.243.27 | v0.243.28 |
| --- | ---: | ---: |
| Edge vision p50 / p95 | 12.53 / 50.29 ms | 11.59 / 45.03 ms |
| Edge all-frame p50 / p95 | 31.45 / 82.13 ms | 26.85 / 78.08 ms |
| Edge publishing-frame p95 | 91.59 ms | 97.25 ms |
| Edge authority batches/s | 9.83 | 9.78 |
| Clear-space control vision p95 | 4.26 ms | 4.42 ms |

This reduces exact sight preparation, not the whole publication spike. Neither render case reaches 16.7 ms frame p95. A separate instrumented edge run found that misses on 600-unit interior and especially 3,000-unit exterior stamps dominate the remaining fog bursts.

## v0.243.27 — less duplicate detail-camera preparation (2026-12-08)

The live detail camera retains visible hull poses and offscreen effect endpoints without copying movement metadata. Hull preparation rejects offscreen bodies before resolving draw overrides and colors, and the portrait skips HUD computations it never displays. Idle mounts skip playback and impact-light setup.

Matched native Godot 4.7.2 captures against v0.243.26 on the Windows hardware below: 400 same-owner Fighters, fog on, 1280x720, seed 827, zoom 5, 720 measured frames per capture. The station portrait stayed enabled.

| Workload | Frame p50 / p95 before (ms) | Frame p50 / p95 after (ms) | Frames >16.67 ms before → after |
| --- | ---: | ---: | ---: |
| Simulation stopped | 23.16 / 31.36 | 20.87 / 30.72 | 612 → 516 |
| Live threaded 1x | 31.23 / 87.25 | 27.28 / 72.98 | 717 → 673 |

The live runs maintained 400 hulls. Simulation batch p95 was essentially unchanged (65.45 / 65.42 ms), and throughput was 9.66 / 9.95 batches/s. Fog vision p95 also varied (55.46 / 49.83 ms) despite no fog change, so the live frame difference is not an isolated portrait speedup. Neither capture meets the 16.7 ms frame target; client sight remains a priority.

## v0.243.26 — dense battle mount targeting (2026-12-08)

Reused ordered hostile fallback neighborhoods within each combat pass and rejected out-of-arc candidates before checking region and visibility. Mounts still use exact angles and ranges, prefer valid focus, and break distance ties by lower target ID. Manual aim is unchanged.

Matched headless `--scenario=battle --ticks=40 --speed=1` captures against v0.243.25 on the Windows hardware below, with seed 827 and default GDScript authority. Cases ran sequentially with isolated saves.

| Starting hulls | Batch p50 / p95 before (ms) | Batch p50 / p95 after (ms) | Combat p95 before → after (ms) | Batches >100 ms before → after | Final hulls (both) |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 200 | 81.12 / 176.78 | 77.93 / 112.06 | 158.45 → 88.34 | 9 → 8 | 72 |
| 400 | 214.96 / 533.46 | 177.97 / 263.94 | 467.95 → 215.72 | 37 → 38 | 150 |
| 800 | 470.32 / 1,527.72 | 386.44 / 636.84 | 1,455.70 → 554.82 | 40 → 40 | 288 |

Six battle-replay records through tick 60 matched exactly, including per-key hashes. The worst combat batches are cheaper, but none of these stress cases sustains the 100 ms simulation budget. This benchmark does not measure rendering or multiplayer throughput.

## v0.243.25 — nebula sight edge culling (2026-12-08)

Repeated the 400-hull native cloud-edge case below on the same Windows hardware, Godot, seed and 720-frame capture, with 162 ships initially inside the cloud. Both runs retained all 400 hulls and all moved over 80 world units. The only runtime change was rejecting polygon edges outside each sight stamp's padded bounds once, then reusing the retained edges for span cuts and exact intersection tests.

| Metric | v0.243.24 | v0.243.25 |
| --- | ---: | ---: |
| Client vision p50 / p95 | 15.68 / 131.21 ms | 11.96 / 52.02 ms |
| All frames p95 | 143.42 ms | 78.88 ms |
| Publishing frames p95 | 179.14 ms | 94.37 ms |
| Authority batches/s | 8.66 | 9.96 |

Exact per-cell fog parity passed on concave and multiple clouds, with both inside and outside sight sources. Regional solo and both regional ENet peers passed. The dedicated fog cache suite still hits the same wall invalidation assertion on both versions; it is unrelated to the edge change. The performance numbers are from the native solo fixture, not 60 FPS acceptance or a multiplayer throughput claim. The remaining fog tail and dense combat targeting still need work.

## Current-main fleet scaling — v0.243.23 (2026-12-08)

Measured clean main `f3c028e` with Godot 4.7.2 official, Windows, Ryzen 5 7600X and the default GDScript authority. Cases ran sequentially with isolated saves, seed 827. This is a workload baseline, not a ship limit or a controlled comparison against an older release.

### Headless authority

Use `--headless --script res://tests/fleet_benchmark.gd -- --scenario=SCENARIO --ships=N --speed=1 --ticks=60`. This fixture uses eight synthetic non-AI empires, no authoritative exploration fog, and one 0.1-year step per sample. The battle puts eight hostile sides within 300 world units of the same star; casualties are not replaced. This is deliberately harsher than an ordinary 1v1 and p50 later in the fight can hide the cost while the fleets are intact. A healthy 1x batch takes less than 100 ms, with additional headroom needed for publication and variable load.

| Workload | Starting hulls | Batch p50 / p95 (ms) | Batches >100 ms | Final hulls |
| --- | ---: | ---: | ---: | ---: |
| Peaceful mixed | 100 | 17.2 / 26.4 | 1/60 | 100 |
| Peaceful mixed | 200 | 35.2 / 48.7 | 1/60 | 200 |
| Peaceful mixed | 400 | 60.5 / 72.2 | 1/60 | 400 |
| Peaceful mixed | 800 | 138.5 / 178.5 | 60/60 | 800 |
| Peaceful mixed | 1,600 | 278.0 / 379.6 | 60/60 | 1,600 |
| Dense battle | 100 | 33.6 / 74.8 | 0/60 | 18 |
| Dense battle | 200 | 74.9 / 191.3 | 14/60 | 33 |
| Dense battle | 400 | 183.0 / 542.9 | 37/60 | 68 |
| Dense battle | 800 | 350.6 / 1,506.9 | 51/60 | 155 |
| Logistics | 100 | 17.7 / 29.5 | 1/60 | 100 |
| Logistics | 200 | 30.1 / 41.4 | 1/60 | 200 |
| Logistics | 400 | 68.2 / 91.4 | 2/60 | 400 |
| Logistics | 800 | 130.5 / 191.3 | 60/60 | 800 |

- **Dense combat:** At 400 hulls the combat/repair phase alone was 141.7 ms p50 and 490.5 ms p95; other movement was 17.6/33.9 ms. At 800 hulls the worst batch was 1,945 ms. A separate 400-hull 5x run reached 1,491 ms p95 and 2,068 ms max. Do not compare its median against 1x: it advances five times as many substeps per batch and much of the opposition is gone earlier in the sample.
- **Quiet simulation:** Movement was the largest steady phase at 800 mixed hulls (51.3 ms p50), followed by combat/repair (38.9 ms) and formations/orders (22.8 ms). A 400-hull run was usually within budget, but a one-off 775 ms first batch still missed.
- **Civilian startup:** Logistics first batches took 0.62 / 0.95 / 2.26 / 4.74 seconds at 100 / 200 / 400 / 800 hulls. In a separate 800-hull three-batch `--profile-detail` run, initial civilian work took 4,246 ms, 4,009 ms of it in miner field selection (898 ms candidate-distance scoring, 264 ms depot search, 22 ms access path). These are nested timings; the remaining field-selection cost is not yet attributed. This is simultaneous cold dispatch, not the normal startup hitch of a small fresh skirmish.

**Combat breakdown:** Separate 20-batch instrumented traces, not throughput baselines. The worst 400-hull batch at the home system took 631 ms. The combat hull loop took 553 ms, including 406 ms in mounted weapon work and 133 ms selecting stance targets; frame construction/detection took 2.5 ms and damage resolution plus structure fire 6.1 ms. At 200 hulls on a cloud edge the batch p95 was 264 ms versus 113 ms on the same starting geometry without clouds; both finished at 187 hulls, but their trajectories and target decisions may differ. The linear scan for a friendly source when a target is inside a cloud used 107 ms in the worst edge batch (nested in the combat work). This is a separate authority-side hotspot from the client fog-mask stamps.

### Native match scene

RTX 5060 Ti, hardware OpenGL Compatibility, 1280x720, the project's 120 FPS cap and VSync off. `tests/fleet_render_benchmark.gd -- --ships=N --frames=720 --zoom=5 --fog` with `--live` for the 1x threaded run. Same-owner Fighters around one home system, all hull centers initially on screen, default station selection and camera portrait active. These runs have neither AI nor an opposing fleet. The fixture was locally instrumented to split frame samples by publication; nonpublishing frames can still include fog updates from ordinary motion revisions.

| Hulls | Stopped frame p50 / p95 (ms) | Live frame p50 / p95 (ms) | Live frames >16.67 ms | Live sim batch p95 (ms) | Live batches/s |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 8.7 / 14.7 | 8.8 / 34.5 | 79/720 | 15.5 | 10.03 |
| 200 | 14.0 / 21.2 | 16.2 / 51.0 | 316/720 | 27.6 | 10.03 |
| 400 | 23.4 / 34.8 | 28.7 / 83.1 | 717/720 | 56.0 | 9.50 |
| 800 | 42.3 / 57.7 | 65.6 / 137.4 | 720/720 | 118.7 | 6.22 |
| 1,600 | 79.0 / 110.0 | — | — | — | — |

Stopped draw calls rose only from about 282 at 100 hulls to 303 at 1,600. Batching is already present; draw-call count alone does not explain the scaling. At 400 live hulls, publishing frames measured 138.2 ms p95 versus 52.0 ms on nonpublishing frames; the worker's snapshot copy was 6.6 ms p95. The worker can be comfortably below 100 ms while the host's display stalls.

**Rendering breakdown:** In a separate 360-frame stopped A/B at 400 hulls, suppressing only the station portrait camera reduced frame p95 from 32.6 to 22.5 ms. With it enabled, main world draw preparation was 15.9 ms p95, including 6.4 ms for hull/indicator preparation and batch submission and 2.9 ms for lighting preparation. Portrait draw preparation was 10.1 ms p95 on frames that drew it. The measured main viewport GPU time was 0.6 ms p95; it does not include all subordinate viewport or driver work. The directly timed GDScript work and the portrait control support prioritizing CPU-side preparation and culling over a shader downgrade. The portrait should remain available; reduce the world work it repeats.

**Nebula edge A/B/A**: Same 400 starting positions within 600 units of a generated cloud edge, with 162 ships initially inside the cloud and real live motion. The middle run removed the clouds from the isolated fixture, not just their shader. This changes sight, motion and rendering; frame-time differences cannot be assigned entirely to any one layer. Fog vision is timed directly inside the published client callback.

| Edge variant | Frame p95 (ms) | Publishing frame p95 (ms) | Fog vision p50 / p95 (ms) | Sim batch p95 (ms) | Batches/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| Cloud | 136.9 | 166.2 | 15.1 / 124.1 | 54.8 | 8.81 |
| Cloud-free control | 47.2 | 56.9 | 2.9 / 4.3 | 64.3 | 10.02 |
| Cloud repeat | 145.4 | 171.3 | 15.5 / 125.0 | 69.2 | 8.51 |

The repeated client-side vision spike is a measured priority. Focus next on the exact line-of-sight stamp path, not on reducing gas opacity or removing fog. The moving in-cloud stamps are keyed by exact position; reuse across ticks cannot be assumed. The cloud-free control still misses 60 FPS, so eliminating that spike is not enough to make large fleets smooth.

### Real ENet loopback

Two separate headless Windows Godot processes with isolated saves, threaded authority, no AI and even fighter fleets around two home systems. After both received their expected fleet, observe 12 seconds per peer. These samples include the real snapshot and motion RPCs but not rendered windows, internet latency/loss or multi-guest fan-out.

| Hulls | Host batches/s | Guest motion revisions/s | Host sim p95 | Snapshot encode / decode p95 | Snapshot p95 | Host payload |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 400 | 7.83 | 8.58 | 86.5 ms | 24.1 / 18.6 ms | 47.1 KiB | 169.4 KiB/s |
| 800 | 4.16 | 4.24 | 154.4 ms | 33.2 / 25.4 ms | 85.3 KiB | 180.8 KiB/s |

Host and guest windows were not locked in phase; their counters are not a packet-loss estimate. Payload is measured application data to one guest, not wire overhead. The similar byte rate at 800 is not evidence of bandwidth headroom: snapshots are larger but arrive less often (host sends 11 versus 19 in 12 seconds). Encoding and decoding are already material main-thread costs. Measure host and guest frame pacing and command/state age again at sustained tick rates before declaring multiplayer scale ready.

### Optimization order

1. **Client fog:** Pre-index immutable polygon geometry and measure exact cache misses at the edge before optimizing the stamp and line-of-sight paths. Preserve mask coverage, discovery and contacts; compare to the cloud-free frame floor, not to a fog-disabled gameplay setting.
2. **Dense combat:** Reduce repeated target searches per mount and share exact, phase-scoped cloud visibility results. Preserve hostility, arcs, range, frozen positions and stable tie order. Verify with 200/400-hull combat traces and deterministic replay.
3. **Scene preparation:** Cull before per-hull work, share pose data across the world and preview, and narrow the portrait's preparation to what its camera can see. Re-run the stopped control and live samples rather than relying on draw-call counts.
4. **Logistics and networking:** Separate first-dispatch search cost from steady movement. Re-profile snapshot CPU and payload at the recovered tick rate, then verify rendered host/guest windows with real opponents, AI and logistics. Start at 200 hulls, then 400 and 800; use 1,600+ to learn where the next limit moves, not to set a gameplay cap.

## v0.136.13 — AI strategy query reuse (unmeasured)

Pirate defense totals are memoized only during a single strategic decision, preserving frozen positions, sample order and defense arithmetic. AI task forces query only their explicit entity targets instead of building full hull/station service dictionaries for every strategic turn. These reduce repeated work in pirate-heavy and multi-fleet scenarios, not necessarily the synthetic non-AI fleet benchmark. Compare v0.136.12 and v0.136.13 using identical seeded live AI/pirate scenarios, 100/200/400/800 hulls where practical, 1× and 5× separately, record AI / routing setup and Combat / repair p50/p95 and overall batch deadline misses. Also verify deterministic replay and actual peers. Godot not available in the editing environment; no speedup measured.

## v0.130.1 — combat and lighting work reduction (unmeasured)

Compare identical `battle` and `swarm` fixtures against v0.130.0; the per-combat-frame candidate cache is capped at 256 neighborhoods and 65,536 entries, and cooling mounts avoid unused candidate construction. Also compare real match draw timings with identical fog, camera and lighting conditions. No measured speedup or runtime acceptance yet.

## v0.130.0 — overlap movement experiment (unmeasured)

The live movement phase no longer builds or runs post-movement separation/contact batches. Existing capped navigation steering and formations remain; steering deflection is bounded to 32.4 degrees. Compare v0.129.4 and v0.130.0 using the same Godot build, hardware, backend, seed and options. Start with `--ships=500 --scenario=swarm --ticks=100 --speed=1`, then repeat with `--ships=2000` and `--scenario=dispersed`; compare movement phase p50/p95, total deadline misses and live match FPS with identical zoom and lenses. This changes gameplay trajectories, so compare deterministic replays within each version, not hashes across versions. No measured result yet.

Run from the project root with Godot 4.7.2:

```sh
godot --headless --path . --script res://tests/fleet_benchmark.gd -- --ships=500 --scenario=dispersed --ticks=100
```

Omit --ships or --scenario to run all five sizes (500, 1000, 2500, 5000, 10000) or all four scenarios (dispersed, battle, swarm, logistics). Options: --seed=827, --ticks=100, --speed=1 or --speed=5. Add --profile-detail for opt-in miner/freighter subphase timings; this adds timer overhead and should not be used for comparable throughput samples. Start with small isolated runs; dense cases may be expensive. Save FLEET_BENCH JSON lines and compare identical options/build configuration/hardware. Each sample is a batch of one or five 0.1-year simulation substeps; a deadline miss is a batch above 100 ms. Percentiles use nearest rank. Phase timing is existing simulation instrumentation, not an exhaustive breakdown; the slowest_tick field records the worst batch's index and phase times. Initial population is synthetic, not paid construction; casualties are not replaced and actual hull counts are reported. Static memory may be unavailable in release builds. No rendering, AI, ENet or background workload is measured by this harness.

## Initial headless samples (2026-11-24)

Godot 4.7.2 stable, Windows, AMD Ryzen 5 7600X (12 logical processors), seed 827, eight synthetic non-AI players, 100 ticks per run. Samples were measured at project v0.97.75; v0.97.76 changes only test fixtures, documentation and the version. These are direct headless `EconomyRules.step` timings, not threaded-session, rendering, AI, ENet or background-load results. `p95`/`p99`/`max` are milliseconds per benchmark batch; a batch above 100 ms counts as a deadline miss.

| Scenario | Ships | Speed | p50 ms | p95 ms | p99 ms | max ms | Misses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| dispersed | 500 | 1x | 75.929 | 85.841 | 128.207 | 186.253 | 2/100 |
| dispersed | 500 | 5x | 326.613 | 397.066 | 408.865 | 485.562 | 100/100 |
| dispersed | 1,000 | 5x | 614.284 | 779.307 | 808.902 | 914.837 | 100/100 |
| dispersed | 2,000 | 1x | 315.714 | 341.421 | 353.447 | 543.060 | 100/100 |
| battle | 500 | 1x | 73.557 | 79.403 | 80.486 | 96.618 | 0/100 |
| swarm | 500 | 1x | 82.129 | 95.734 | 99.865 | 108.289 | 1/100 |
| logistics | 500 | 1x | 68.208 | 83.006 | 114.293 | 2,571.718 | 2/100 |

The 2,000-ship 1x and 1,000-ship 5x dispersed targets miss the 100 ms batch budget on every measured tick. The logistics run had one large outlier (2,474.214 ms in its Civilian logistics phase); investigate with repeated profiles before attributing it to a stable hotspot. These samples establish a headless baseline only, not a graphics or real-time acceptance result.

## Repeated target samples and native parity (2026-11-24)

Godot 4.7.2, Windows, AMD Ryzen 5 7600X, seed 827, eight synthetic non-AI players, 100 ticks. `native` uses the optional Windows x86_64 extension; `GDScript` is the reference path. Times are milliseconds per batch; combat and movement columns are phase p50.

| Scenario | Ships | Speed | Backend | p50 ms | p95 ms | p99 ms | max ms | Combat p50 | Movement p50 | Misses |
| --- | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| dispersed | 2,000 | 1x | GDScript | 313.385 | 339.465 | 467.357 | 515.077 | 130.977 | 106.239 | 100/100 |
| dispersed | 2,000 | 1x | native | 312.762 | 336.487 | 437.967 | 439.151 | 128.842 | 106.808 | 100/100 |
| dispersed | 1,000 | 5x | GDScript | 575.027 | 777.689 | 816.518 | 925.608 | 241.928 | 194.215 | 100/100 |
| dispersed | 1,000 | 5x | native | 579.165 | 771.278 | 786.455 | 971.661 | 245.728 | 196.036 | 100/100 |

The optional extension built and its targeting-parity tests passed. The same-machine runs show less than a 1% p95 difference, within run-to-run variation; they do not demonstrate a native speedup, so the backend remains opt-in. The largest measured phases are Combat / repair and Other movement. Both target workloads still exceed the 100 ms batch budget on every tick.

## Broader 1,000-ship profiles (2026-11-24)

Godot 4.7.2, project v0.97.78, the same Windows/Ryzen 5 7600X system, seed 827, eight synthetic players, and 100 batches per run. These remain headless simulation measurements. Phase columns are p50 milliseconds per batch.

| Scenario | Speed | p50 ms | p95 ms | p99 ms | max ms | Combat p50 | Other movement p50 | Misses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| battle | 1x | 146.459 | 162.447 | 171.402 | 180.991 | 56.436 | 57.396 | 100/100 |
| swarm | 1x | 162.395 | 193.896 | 198.021 | 199.727 | 36.599 | 88.784 | 100/100 |
| logistics | 1x | 133.845 | 171.946 | 181.315 | 5,168.152 | 30.383 | 58.829 | 100/100 |
| battle | 5x | 657.433 | 750.979 | 760.932 | 766.313 | 262.399 | 245.030 | 100/100 |
| swarm | 5x | 745.313 | 917.316 | 978.028 | 987.283 | 191.905 | 350.973 | 100/100 |
| logistics | 5x | 957.403 | 1,077.075 | 1,143.770 | 5,614.859 | 152.194 | 438.823 | 100/100 |

The 1x logistics case was repeated three times: each slowest batch was tick 0, with 4.9–5.0 seconds attributed to Civilian logistics. The 5x case also spikes at tick 0 (5.0 seconds in Civilian logistics). Later batches are much lower, but still miss the 100 ms budget; this synthetic cold-start workload is not a steady-state measurement. The exact subroutine behind the initial route/work selection spike remains unprofiled.

Two-/three-/eight-peer normal ENet and threaded-authority smokes pass locally, as do the two-peer loading/host-disconnect cases. The earlier `max channels: 0` errors were reproduced when the smoke clients disconnected simultaneously after the lobby transition; staggering their test teardown produced clean host/client logs in both eight-peer normal and threaded runs. This was a harness teardown race, not a match simulation failure. Higher-count battle/swarm/logistics profiles and combined live-simulation/rendering capture remain outstanding. The current initiative acceptance target is 60 FPS and sustained 10 Hz at 2,000 ships at 1x and 1,000 ships at 5x; do not infer this from isolated graphics or headless results.

## Initial match-scene render samples (v0.97.79)

Run with the project window (not `--headless`) to exercise the real match renderer. The harness stops the economy timer, disables fog, injects a seeded synthetic fleet, disables camera panning, warms up for 30 frames, measures frame intervals, and writes a screenshot under Godot's `user://` directory. It does not measure live simulation, AI, ENet, or background workload.

```sh
godot --path . --script res://tests/fleet_render_benchmark.gd -- --ships=2000 --frames=300 --zoom=5
```

Godot 4.7.2 stable, Windows, Compatibility renderer, 1280×720, AMD Ryzen 5 7600X, NVIDIA GeForce RTX 5060 Ti, seed 827. All 2,000 synthetic fighter poses were visible.

| Ships | Zoom | Frames | p50 ms | p95 ms | p99 ms | max ms | Frames >16.67 ms | Avg draw calls |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 5 | 100 | 8.331 | 8.353 | 8.394 | 8.402 | 0/100 | 368 |
| 100 | 5 | 300 | 8.329 | 9.166 | 10.325 | 11.467 | 0/300 | 467 |
| 2,000 | 5 | 300 | 82.916 | 92.407 | 99.621 | 105.171 | 300/300 | 2,367 |
| 2,000 | 0.1 | 100 | 78.115 | 86.553 | 99.569 | 106.264 | 100/100 | 2,225 |

The 100-ship sample remained below the 16.67 ms frame budget. The 2,000-ship sample improved from a prior 107.968 ms p95 capture to 92.407 ms p95 after pose-cache and drawing-loop changes, but still misses 60 FPS on every measured frame. The lower-zoom diagnostic is not directly comparable in sample length; it indicates that simply reducing detailed hull size does not remove the large-fleet cost. Screenshot paths are printed by the harness. These are isolated renderer measurements, not initiative acceptance results.

## Miner startup follow-up (v0.97.80)

Godot 4.7.2, Windows, Ryzen 5 7600X, seed 827, eight synthetic players. The per-step mining candidate cache retains original chunk order and checks live depletion; station positions are evaluated once per resource/access search rather than once per rock. The economy rule regression fixture passed, including miner target, multi-access anchor, depleted-field and route cases.

| Scenario | Ships | Speed | Ticks | p50 ms | p95 ms | max ms | Misses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| logistics | 1,000 | 1x | 100 | 135.853 | 167.942 | 1,852.020 | 100/100 |
| logistics | 1,000 | 5x | 100 | 946.480 | 1,056.529 | 2,432.823 | 100/100 |

The 1x cold-start batch is 1,852.020 ms, down from the earlier 5,237.772 ms sample. An opt-in three-tick subprofile attributes 1,724.985 ms of the first batch to Civilian logistics, with 1,538.844 ms in miner field selection: 653.207 ms candidate scoring, 371.957 ms depot search, and 20.228 ms access-path work. This identifies the startup bottleneck but does not meet the 100 ms budget; steady 1x batches also miss it. The 5x logistics run likewise misses on all measured batches. A per-rock depot-distance cache experiment increased the startup batch to 2,342.356 ms and was discarded.

## Mining access deduplication (v0.97.82)

Depot choice and rock scores are anchor-independent when a field-center origin is supplied. Evaluate them only for the first reachable access anchor; retain original field/chunk order and live depot/storage/ore checks. Focused validation: `tests/economy_rules_test.gd -- --mining-selection-only` passes skipped access anchors, access/rock ties, preferred rocks, depletion and full-storage recovery.

Same Godot/hardware/seed and 1,000 ships throughout each 100-batch sample:

| Scenario | Speed | p50 ms | p95 ms | p99 ms | max ms | Misses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| logistics | 1x | 99.652 | 126.916 | 134.819 | 1,179.527 | 49/100 |
| logistics | 5x | 720.295 | 823.579 | 871.301 | 1,564.590 | 100/100 |

A separate three-tick detailed run measured miner selection at 1,013.250 ms, including 411.215 ms scoring, 335.132 ms depot search and 16.841 ms access checks. Both throughput samples still fail acceptance. Other phases also ran faster than the previous session, so these sequential measurements are not a controlled estimate of the optimization's isolated speedup. No combined rendering, worker, AI or ENet workload is measured here.

## Combined live-threaded captures (v0.97.83)

Use `--live` to start an independent authority worker on the seeded synthetic render fleet; omit it to retain the simulation-stopped mode.

```sh
godot --path . --script res://tests/fleet_render_benchmark.gd -- --ships=2000 --frames=300 --zoom=5 --live --speed=1
godot --path . --script res://tests/fleet_render_benchmark.gd -- --ships=1000 --frames=300 --zoom=5 --live --speed=5
```

Godot 4.7.2, Windows, Ryzen 5 7600X, RTX 5060 Ti, Compatibility renderer, 1280x720, seed 827. These are dense, same-owner Fighter fleets in a solo match, with synthetic treasury funding to avoid unpaid/defection behavior. Renderer warmup occurs before starting simulation; the measurement includes simulation startup, movement, snapshot publication and interpolation. No AI, opposing combat, logistics or ENet is included. All ships remain alive throughout each sample. These are short target-scale probes, not sustained late-game acceptance.

| Ships | Speed | Seconds | Frames | Frame p50 ms | Frame p95 ms | Frames >16.67 ms | Completed batches | Batches/s | Sim p95 ms | Batches >100 ms | Worker overruns | Copy p95 ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2,000 | 1x | 30.636 | 300 | 78.180 | 176.752 | 300/300 | 93 | 3.036 | 251.687 | 93/93 | 200 | 15.148 |
| 1,000 | 5x | 12.560 | 300 | 38.255 | 79.562 | 300/300 | 21 | 1.672 | 583.574 | 21/21 | 103 | 6.785 |

Published simulation advance was 9.3 and 10.5 years respectively; one 1x batch advances 0.1 years and one 5x batch advances 0.5 years. Every frame and observed batch misses its budget. Completed throughput is far below 10 batches/s; worker overload coalescing slows simulation. Snapshot-copy time is reported separately from simulation work. Screenshots confirm the dense fleet and HUD are rendered; they do not establish long-session interaction or internet behavior.

The small 100-ship live startup/teardown check completed nine batches at 11.612 ms maximum simulation time with zero worker overruns. The unchanged paused mode completed 100 frames with 8.358 ms p95 and no frames over 16.67 ms. No full suite or CI run was performed for this test-harness increment.

## Render path batching (v0.97.84)

Same harness and hardware as above, 200 measured frames.

| Mode | Ships | Speed | Frame p50 ms | Frame p95 ms | 2D draw calls | Batches/s | Sim p50 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Simulation stopped | 2,000 | - | 32.3 | 35.8 | 368 | - | - |
| Live threaded | 2,000 | 1x | 36.9 | 156.5 | 370 | 3.04 | 231.1 |
| Live threaded | 1,000 | 5x | 18.5 | 25.2 | 370 | 1.66 | 530.3 |

Before this change the stopped 2,000-ship sample measured 74.8 ms p95 with about 2,367 draw calls. Temporary probes showed the minimap at 20 ms (one draw call per hull), pose rebuild at 16.7 ms and the ship loop at 10.9 ms. The minimap now submits all hull dots in one triangle array from the frame pose cache; poses use one frozen projection and a per-owner shared-vision memo; service targets are cached per snapshot/motion revision; the ship loop caches hull textures per kind/owner. Live 2,000-ship p95 is dominated by frames that coincide with batch publication; simulation throughput is unchanged and both targets still fail.

## Publish-frame spikes (v0.97.85)

Same harness, 200 measured live frames. Temporary probes showed frames coinciding with a batch publication spent about 80 ms in the territory/fog refresh, mainly `team_vision` at about 63 ms. Ship vision now stamps per-row cell spans of the same disk predicate, with per-owner share/sensor memoization (economy-rules parity test against per-cell stamping). Selected-unit command-card refreshes scan only selected roster entries rather than calling `selected_units.has()` for every hull.

| Ships | Speed | Frame p50 ms | Frame p95 ms | Frame p99 ms | Batches/s |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 2,000 | 1x | 35.1 | 99.4 | 105.2 | 3.48 |
| 1,000 | 5x | 18.1 | 23.1 | 54.6 | 1.55 |

Fog per publication fell from about 66 to 17 ms. Remaining per-publication main-thread work is about 55 ms (fog 17, HUD/inspector refresh about 15, territory warnings about 10, motion sync about 8, tactical alerts about 4). Simulation throughput is unchanged and is now the dominant unmet target.

## Simulation profile (v0.97.86)

Headless step probe, 2,000 same-owner fighters on 1x (about 218 ms per batch): movement 92 ms (`_step_hull` 57, settlement 36), combat/repair 69 ms with no enemies present (frame build 21, per-hull combat 21, withdrawals 8, threat reuse 7), formations/orders 31 ms, conquest/exploration 12 ms, economy 11 ms. Nearly every fighter steers through `_move_formation` ? `_navigate` (about 16 ?s each); the predictive direct-travel fast path never qualifies in this dense converging fleet. Cost is diffuse per-hull Dictionary work, roughly 100 ?s per hull per tick.

v0.97.86 replaces per-call literal containers (`ship_max_hp` table and 38 military/armed kind arrays) with constants and avoids a per-hull `range()` allocation in the combat frame sector fallback.

| Ships | Speed | Frame p50 ms | Frame p95 ms | Frame p99 ms | Batch p50 ms | Batches/s |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2,000 | 1x | 35.7 | 96.1 | 106.4 | 214.2 | 3.56 |
| 1,000 | 5x | ? | ? | ? | ? | 1.82 |

Meeting 10 Hz at 2,000 hulls requires roughly a 2x simulation speedup at 1x and about 5x at 1,000 hulls on 5x. Further constant-factor GDScript trimming yields only a few percent; the remaining path is structural (packed per-hull arrays for movement/combat/formations, or native kernels enabled by default after parity).


## Local Linux packed movement batches (v0.97.87–88)

Godot 4.7.2, Linux container, Intel Xeon Platinum 8573C (5 logical processors exposed), seed 827, eight synthetic players, headless only. The user supplied the executable and matching checkout. Sequential short samples from the v0.97.86 baseline and staged v0.97.87–88 code (version string was bumped after measurement). Do not compare absolute times with the Windows/GPU captures above; shared-container timing is variable.

| Scenario | Ships | Speed | Batches | Version | p50 ms | p95 ms | Other movement p50 ms | Misses |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| swarm | 2,000 | 1x | 40 | 0.97.86 | 649.367 | 808.978 | 442.813 | 40/40 |
| swarm | 2,000 | 1x | 40 | 0.97.87 | 580.122 | 655.443 | 412.794 | 40/40 |
| swarm | 2,000 | 1x | 40 | 0.97.88 | 494.189 | 546.051 | 329.954 | 40/40 |
| dispersed | 1,000 | 5x | 20 | 0.97.86 | 981.321 | 1073.165 | 351.653 | 20/20 |
| dispersed | 1,000 | 5x | 20 | 0.97.87 | 881.947 | 1930.334 | 341.500 | 20/20 |
| dispersed | 1,000 | 5x | 20 | 0.97.88 | 903.210 | 1317.648 | 347.357 | 20/20 |

All 2,000 swarm hulls survived; all dispersed samples ended with 977 hulls. Swarm median falls 24% across both changes, movement median 25%. Dispersed medians improve 8% across both changes but tail timings are variable and the second pass alone did not improve the median. Neither workload achieves the 100 ms batch budget; no FPS claim. Packed contact and separation are reusable phase-local computational batches, not authoritative storage.


## Packed steering candidates (v0.97.89)

Same Linux container, Godot 4.7.2, seed 827 and benchmark options as the preceding section. Sequential headless runs; shared-container timing variance remains. Full economy regression and original battle replay hashes at 50/100 ticks match.

| Scenario | Ships | Speed | Batches | p50 ms | p95 ms | Other movement p50 ms | Misses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| swarm | 2,000 | 1x | 40 | 470.074 | 526.333 | 311.504 | 40/40 |
| dispersed | 1,000 | 5x | 20 | 938.362 | 1029.791 | 379.314 | 20/20 |

Swarm keeps 2,000 hulls and dispersed ends with 977, matching prior samples. Swarm median is 4.9% below v0.97.88 and 27.6% below v0.97.86; dispersed median is 3.9% higher than v0.97.88 despite a lower p95. No graphical FPS claim; both workloads miss the deadline. Packed steering slots are a derived snapshot, not authoritative state.


## Grouped vision coverage (v0.97.90)

Local Linux Godot 4.7.2, supplied v0.97.86 checkout plus the isolated vision patch. Compare original row-span kernel and grouped kernel in the same process, 15 alternating runs, seed 827, 2,000 randomly sampled source coordinates with 1000/1500 world-unit radii, duplicate cells collapsed. The dense case samples integer cells from [-30,30] on both axes, sparse [-200,200]. Exact mask equality verified.

| Workload | Unique cells | Coverage cells | Before median ms | After median ms |
| --- | ---: | ---: | ---: | ---: |
| Dense source union | 1537 | 8767 | 22.194 | 6.940 |
| Sparse source union | 1990 | 177979 | 57.657 | 54.267 |
| Stationary 2,000-fighter full vision (grouped uncached vs cached) | — | — | 9.931 | 6.040 |

The cache sample uses generated Grid map, two empires, 2,000 same-owner fighters sampled in a 4800×4800 world-unit square, advancing elapsed 0.1 per call. Structures remain live. The isolated patch passes focused coverage/diplomacy/removal/alias parity, full economy, worker and solo regression on the supplied older checkout; exact integrated main, ENet and graphics not rerun. No FPS or full-simulation throughput claim.


## Indexed Voronoi region queries (v0.97.91)

Godot 4.7.2 Linux, supplied v0.97.86 checkout with isolated vision/region patches, seed 827, eight-player generated maps. Each layout compares the indexed path with the original linear query on identical uniformly sampled positions, bin boundaries ±0.001 and adjacent site midpoints. All 85,276 queries match. One sequential timing of each workload; exact original site order/tie handling retained.

| Layout | Sites | Queries | Linear ms | Indexed ms | Mean candidates/bin |
| --- | ---: | ---: | ---: | ---: | ---: |
| Grid | 315 | 21286 | 420.472 | 36.573 | 14.04 |
| Radial | 288 | 21154 | 392.908 | 43.047 | 18.16 |
| Hex Grid | 368 | 21567 | 499.767 | 40.163 | 15.49 |
| Scramble | 298 | 21269 | 391.068 | 42.995 | 18.29 |

Grid index construction median of five runs 14.035 ms (whole geometry including index 266.592 ms in one separate run). Complete territory_influence on 2,000 synthetic fighters uniformly distributed across the Grid map, eight owners, fresh region cache each call, 15 alternating reference/indexed samples: median 44.022→9.723 ms; exact influence equality. These are not whole-simulation or graphical frame timings. Focused region/territory tests and worker regression pass on isolated local checkout. Main integration, ENet and graphical acceptance remain open.


## Retained private authority hull index (v0.97.93)

Local Godot 4.7.2 Linux; supplied v0.97.86 checkout with isolated retained-index and selective service query patch. Reproduce with `godot --headless --path . --script res://tests/retained_index_probe.gd`. 2,000 synthetic same-owner fighter dictionaries, eight requested hull IDs in scrambled order, 15 samples of 100 calls each; median per-call microseconds on same process, alternating unscoped and retained paths. Both paths include the same equality assertions; retained index construction is outside reuse measurements. Both service cases use the same hull-only structure-skip optimization. This is an isolated kernel/query comparison, not a whole-engine performance result.

| Query | Defensive scan/rebuild (µs) | Retained/indexed (µs) |
| --- | ---: | ---: |
| Stable-ID index preparation | 583.31 | 0.54 |
| Ownership validation, eight selected hulls | 200.40 | 12.66 |
| Service references, eight requested hulls | 385.41 | 18.90 |

The private scope built its roster index once in the probe. Focused lifecycle tests check launch/removal, live references, owner changes, mixed hull/structure target order, deadline restoration/expiry and scope teardown. Seed 827 400-hull battle replay with/without `--retained-hull-scope` matches complete state hashes at tick 50 (261 survivors, 2283687648) and tick 100 (198 survivors, 2608373067). Worker reference parity and 2-peer threaded ENet checks pass; existing ObjectDB exit warnings remain. Latest-main integration and combined fleet deadlines/FPS not measured. OPT-2 remains open: no canonical packed hot fields or stable dense slot compaction yet.


## Peaceful combat phase elimination (v0.97.94)

Godot 4.7.2 Linux, same supplied v0.97.86 checkout on Xeon Platinum 8573C (5 exposed logical CPUs) plus the existing v0.97.87 demand-driven combat-threat gate on both sides, with the isolated v0.97.94 patch on the second side. Affected combat source regions of v0.97.93 main were verified identical to the local pre-patch regions, and the resulting patch and added regression body match locally tested text. This does not establish whole-current-main runtime parity. Same seed 827, eight players, sequential reference then optimized samples, no concurrent benchmark/test runs. `tests/fleet_benchmark.gd` and `tools/profile_simulation.py` now accept opt-in `peaceful_mixed`: distinct neutral empires, dispersed fighters and roughly 10% miners/freighters distributed across the eight owners, fog disabled as for other fixtures. Default benchmark scenarios unchanged.

| Scenario | Ships | Speed | Batches | Path | Total p50 ms | Total p95 ms | Combat/repair p50 ms | Combat/repair p95 ms |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| swarm | 2000 | 1x | 20 | reference | 564.553 | 658.267 | 83.817 | 95.866 |
| swarm | 2000 | 1x | 20 | peaceful path | 545.184 | 784.261 | 50.259 | 88.718 |
| peaceful_mixed | 1000 | 5x | 12 | reference | 1072.342 | 1674.710 | 294.073 | 322.073 |
| peaceful_mixed | 1000 | 5x | 12 | peaceful path | 975.013 | 1822.525 | 197.310 | 400.960 |
| battle | 1000 | 1x | 12 | reference | 216.879 | 343.055 | 72.040 | 138.282 |
| battle | 1000 | 1x | 12 | patched fallback | 218.099 | 633.273 | 75.484 | 257.715 |

All samples retained the initial ship count, all batches missed 100 ms. Peaceful median combat/repair fell 40% (33.558 ms per 1x batch) and 33% (96.763 ms per 5x batch) respectively, while total medians fell 3.4% and 9.1%. Active battle total median rose 0.6%; tail times are worse in all three whole-batch samples. Small sample count and shared-container variation limit inference; do not claim improved tails, graphics or general speedup. Repeat same-machine integrated workloads for acceptance. Focused regressions verify exact serialized hull/structure state and threat snapshots with bilateral neutrality, legacy teams, cloaking, war declaration, previous target, pirates, explicit orders, hostile structures, retreat/move-only and mixed civilian readers. Full economy and actual worker, solo and 50/100-tick AI/battle reference replays pass on isolated checkout. Two-peer threaded ENet host and client returned PASS/exit 0; the host reported two ObjectDB instances leaked at exit. Native dependencies unavailable; full current-main integration remains open.


## Shared empty-rock halos and accepted sweep reuse (v0.97.95)

Godot 4.7.2 Linux, AMD EPYC 9V74 (5 reported logical CPUs; container CPU quota 4), supplied v0.97.86 checkout at 72d96f4 plus isolated patch. Verified exact affected source regions against v0.97.94 main before and after applying the patch. All comparisons use the same local checkout and seed 827, eight players, original fleet harness, sequential baseline and patched runs; no concurrent tests during performance runs. This is not a combined v0.97.95 main benchmark.

| Scenario | Ships | Speed | Batches | Path | Total p50 ms | Total p95 ms | Other movement p50 ms | Other movement p95 ms | Misses |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| swarm | 2000 | 1x | 16 | reference | 419.844 | 465.501 | 285.646 | — | 16/16 |
| swarm | 2000 | 1x | 16 | patched | 388.262 | 454.520 | 257.396 | 314.650 | 16/16 |
| swarm | 2000 | 1x | 20 | reference | 470.303 | 526.129 | 310.239 | 371.332 | 20/20 |
| swarm | 2000 | 1x | 20 | patched | 431.067 | 474.280 | 288.024 | 341.891 | 20/20 |
| dispersed | 1000 | 5x | 12 | reference | 677.266 | 715.400 | 220.144 | 255.058 | 12/12 |
| dispersed | 1000 | 5x | 12 | patched | 683.307 | 780.090 | 221.827 | 248.653 | 12/12 |

Swarm retains all 2,000 hulls, dispersed ends at 991 in both paths. Swarm total median improves 7.5% and 8.3% in two short sequential runs; repeat movement median improves 7.2%. Dispersed total median worsens 0.9%, p95 worsens; no universal improvement claim. All miss the 100 ms budget; no graphical measurements. Focused 600-case exact crowded navigation comparisons across cell boundaries/budgets plus cached-route and obstacle insertion/depletion parity pass. Full economy regression exits 0 with no script/assertion errors; seeded battle checkpoints match original at ticks 50 and 100 (261/198 survivors, hashes 2283687648/2608373067). Authority-worker and solo tests exit 0 and print PASS; solo reports two leaked ObjectDB instances at exit. Real 2-peer threaded smoke host/client exit 0 and print PASS. Current-main integrated validation, native build and performance acceptance remain open.


## Shared operation and lane formation batches (v0.97.96)

Godot 4.7.2 Linux, AMD EPYC 9V74, 5 exposed logical CPUs, supplied v0.97.86 checkout plus isolated formation patch. Exact affected main source region matches the tested baseline and patch. Seed 827, eight same-team players, ordinary simulation and physics-independent fixed steps. The added opt-in `formation` scenario places eight independently ordered groups on real map lanes, with assigned slots and staggered initial progress. All existing scenario defaults unchanged; run `godot --headless --path . --script res://tests/fleet_benchmark.gd -- --ships=2000 --scenario=formation --ticks=20 --speed=1` or select formation in tools/profile_simulation.py.

| Scenario | Ships | Speed | Batches | Path | Total p50 ms | Total p95 ms | Formations/orders p50 ms | Conquest/exploration p50 ms |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| formation | 2000 | 1x | 20 | reference | 312.234 | 344.340 | 53.224 | 14.758 |
| formation | 2000 | 1x | 20 | patched | 300.765 | 345.561 | 48.068 | 12.702 |
| swarm | 2000 | 1x | 16 | reference | 408.440 | 474.208 | 32.621 | 13.999 |
| swarm | 2000 | 1x | 16 | patched | 408.368 | 490.321 | 32.083 | 12.174 |

Sequential short same-checkout samples, no concurrent tests during benchmark runs. All retain 2,000 hulls and miss every 100 ms deadline. Formation total median improves 3.7%, formation/order phase 9.7%; final conquest/exploration phase includes the second operation sync. Swarm median essentially flat. Neither total p95 improves; short shared-container samples do not establish universal speedup or improved tail latency. Focused exact state/serialized insertion-order parity includes unsorted IDs, large owner fallback, stable slots, casualty/reinforcement and non-cardinal lane projections; full economy suite, actual worker, solo and 2-peer threaded ENet pass, seed 827 battle checkpoint hashes identical at ticks 50 and 100. Solo, host and client each report two ObjectDB instances leaked at exit. Current-main integrated validation, native dependencies, graphical FPS and canonical packed hot fields remain open.

## Current-checkout Linux native contact comparison (2026-11-26, v0.97.97)

Godot 4.7.2, Intel Xeon Platinum 8573C (5 logical CPUs), Linux, pinned godot-cpp and SCons 4.11.1, seed 827, eight synthetic empires, 20 sequential uncontended 1x batches per backend, no detailed profiling. Native includes the existing targeting kernels and new contact accumulation. Timings are milliseconds, not FPS.

| Scenario | Backend | p50 | p95 | p99 / max | Other movement p50 | Misses | Final hulls |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2,000 swarm | GDScript | 415.342 | 653.209 | 666.339 | 293.565 | 20/20 | 2000 |
| 2,000 swarm | Native | 384.633 | 427.720 | 480.902 | 256.214 | 20/20 | 2000 |
| 2,000 dispersed | GDScript | 417.291 | 455.155 | 467.677 | 163.778 | 20/20 | 1994 |
| 2,000 dispersed | Native | 407.247 | 489.529 | 521.031 | 153.732 | 20/20 | 1994 |

Short sample supports a dense movement benefit but dispersed tail regresses; repeat and validate Windows before default activation. No render, 5x, or integrated scale acceptance. Initial concurrent samples discarded. Exact replay and focused parity on current checkout; native full economy timed out near final case, solo and two-peer threaded ENet passed. Latest GitHub Actions run #395 remains historical failure; CI remains manual-only.

## Linux native separation A/B (2026-11-26, v0.97.98)

Godot 4.7.2, Linux Xeon Platinum 8573C (5 logical CPUs), seed 827, eight synthetic empires, 20 sequential 1x batches per backend. Same v0.97.98 source in both runs; swap the v0.97.97 contact-only library (separation method absent, GDScript fallback) for v0.97.98 contact+separation library. Other Godot tests paused during timing. Native opt-in in both cases. Times in ms, not FPS.

| Scenario | Backend | p50 | p95 | p99 / max | Other movement p50 | Misses | Final hulls |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2,000 swarm | Contact only | 382.841 | 463.059 | 469.268 | 256.986 | 20/20 | 2000 |
| 2,000 swarm | Contact + separation | 337.891 | 359.832 | 376.529 | 211.076 | 20/20 | 2000 |
| 2,000 dispersed | Contact only | 438.731 | 1002.334 | 1601.755 | 166.744 | 20/20 | 1994 |
| 2,000 dispersed | Contact + separation | 399.732 | 440.118 | 450.998 | 150.611 | 20/20 | 1994 |

Swarm p50 drops 11.7%, movement p50 17.9%; dispersed median lower but severe baseline spikes confound tail comparison. Short single-machine sample, no FPS or 100ms deadline acceptance. Native full economy reached final PASS and exited 0 with no assertion errors; focused force/state parity, exact 50/100-tick battle checkpoints, native worker, solo, two- and three-peer threaded ENet, two-peer loading-disconnect and host-leave pass. Some peer exits still report ObjectDB leaks. No Windows build, graphical or 5x scale comparison in this slice.

## Revised-scale steering and publication profiling (2026-11-26, v0.97.99)

User reports >30 FPS during real 1v1 50-v-50 play; guest lag infrequent if any (hardware/build and frame percentiles unspecified). Primary target is stable 60 FPS for realistic multiplayer, not 2,000–5,000 ships. Linux Godot 4.7.2, Xeon Platinum 8573C, 5 logical CPUs, seed 827, 8 synthetic empires, 40 sequential 1x swarm batches at each size. Same v0.97.99 code and native flag; swap old contact/separation-only library with new steering blocker library. Times in ms.

| Hulls | Library | Total p50 | Total p95 | Movement p50 | Misses (>100 ms) |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | Old | 16.708 | 21.889 | 8.567 | 0/40 |
| 100 | New | 19.346 | 33.665 | 8.332 | 0/40 |
| 400 | Old | 66.773 | 108.213 | 39.509 | 5/40 |
| 400 | New | 63.001 | 83.655 | 33.601 | 2/40 |
| 800 | Old | 163.645 | 271.437 | 102.116 | 40/40 |
| 800 | New | 124.175 | 142.269 | 71.061 | 40/40 |

Small-count total median regresses; dense 400/800 results improve, but short sequential samples are noisy. Native remains opt-in, Windows build pending.

Live graphical diagnostic: same Linux CPU, Xvfb/llvmpipe software OpenGL, 1280x720, zoom 5, 180 measured frames, seed 827, native enabled, solo synthetic allied fleet, 1x. This is not a hardware FPS or multiplayer acceptance test. Publication includes synchronous UI callbacks; main-thread application includes publication (not additive); per-observed-batch samples include zero on nonpublication batches.

| Hulls | Frame p95 | Sim batch p95 | Worker snapshot p95 | Main-thread apply p95 | Publication p95 | Batches/s |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 181.068 | 43.138 | 8.017 | 49.185 | 49.164 | 8.85 |
| 400 | 181.604 | 112.499 | 9.426 | 46.365 | 46.347 | 7.07 |

Publication is a measured main-thread stall worth isolating by subscriber and reducing without changing urgent updates. No graphical FPS acceptance claim. Focused native geometry, exact battle replay, authority worker, solo and two-peer threaded ENet passed; full economy not repeated for this slice, Windows and broader peer/5x acceptance open; ObjectDB exit warnings persist.

## Developer speed control publication invalidation (2026-11-26, v0.97.100)

Same Linux Godot 4.7.2/Xeon 8573C software OpenGL (Xvfb/llvmpipe), 1280x720, zoom 5, seed 827, 120 measured frames per run, live solo threaded synthetic allied fleet, 1x, native enabled throughout. Same instrumented source and native library; only swap the previous unconditional speed control refresh vs guarded writes. The hidden developer speed buttons previously wrote theme overrides on every publication, even unchanged; these invalidate theme/layout caches. The new code checks actual button state/style, rather than skipping whole refreshes by time. No simulation or network cadence changes.

| Hulls | Refresh | Speed controls p50 | Inspector p50 | Publication p95 | Frame p50 | Frame p95 | Batches/s |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | Old | 10.918 | 14.768 | 29.407 | 54.186 | 80.991 | 9.93 |
| 100 | Guarded | 0.018 | 3.542 | 16.095 | 51.868 | 80.552 | 9.96 |
| 400 | Old | 11.734 | 18.261 | 39.842 | 97.846 | 144.028 | 6.58 |
| 400 | Guarded | 0.018 | 5.965 | 33.066 | 93.477 | 146.741 | 7.43 |

Times in ms. Subscriber stats sample the last synchronous callback on observed publishing batches; nested fog and speed-control values are subsets, not additive. Publication includes all callbacks, per-observed-batch with zeros on nonpublishing batches. Fog p50 in guarded runs 6.950/8.060 ms, territory+fog p50 8.100/11.466 ms. 400 frame maximum rises 177.197→227.831 ms and publication maximum rises 50.875→71.013 ms; short sequential measurements do not establish improved frame tails or stable hardware FPS. Focused speed-control test checks theme invalidations, local toggle recovery, authority speed and match eligibility; no pixel or layout assertions. Added to manual validation. Import, changed-script parsing, exact 50/100-tick battle replay, authority worker, solo, two-peer threaded ENet passed (exit 0); peer ObjectDB warnings and live-render exit resource warnings persist. Full economy, 3/8-peer, Windows and hardware acceptance not rerun. Next isolate fog observation and visibility stamp costs; retain immediate authoritative state and discovery semantics.

## Static sensor and unchanged fog mask reuse (2026-11-26, v0.97.101)

Linux Godot 4.7.2, software OpenGL Xvfb/llvmpipe, same instrumented live benchmark as preceding slice, seed 827, 1280x720, zoom 5, 180 measured frames each, solo 1x, native flag in all runs. Sequential A/B swaps the previous vision and fog implementation with exact static coverage cache, base-radius cache and equal-mask guard. Fog observations are not skipped. All runs exit 0.

| Hulls | Variant | Fog p50 | Fog p95 | Vision p95 | Mask p95 | Publication p95 | Frame p95 | Batches/s |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | Reference | 5.319 | 10.447 | 5.573 | 3.127 | 16.729 | 71.835 | 10.05 |
| 100 | Cached | 5.216 | 7.483 | 3.935 | 2.420 | 13.218 | 59.640 | 9.98 |
| 400 | Reference | 6.385 | 28.569 | 16.092 | 6.535 | 26.868 | 167.607 | 7.71 |
| 400 | Cached | 6.007 | 9.618 | 5.790 | 2.181 | 21.963 | 107.820 | 9.06 |

Times in ms; fog subphases overlap the total fog timing and should not be added to it. Median fog changes modestly; reference 400-hull tail spikes make magnitude uncertain. Software rendering is diagnostic, not hardware or real-peer FPS acceptance. Focused exact vision union, detached cache, changing coverage pixel alpha and unchanged-coverage live observation regression passed; import, worker, solo and two-peer threaded ENet passed. 50/100-tick battle checkpoints match v0.97.100 exactly (2283687648 / 2608373067). Solo still reports two ObjectDB exit leaks. Full economy and 3/8-peer tests not rerun.


## v0.97.102 — bounded snapshot and territory closeout

Snapshot-only A/B, before territory cache, Godot 4.7.2 Linux, Xeon Platinum 8573C (5 logical CPUs), llvmpipe software OpenGL/Xvfb, 1280x720, zoom 5, seed 827, solo allied fighter swarm, 1x, native enabled, 120 frames. All values ms except batches/s.

| Ships | Copy p50 old/new | Copy p95 old/new | Publication p95 old/new | Frame p95 old/new | Batches/s old/new |
| --- | --- | --- | --- | --- | --- |
| 100 | 2.322 / 1.494 | 8.240 / 6.428 | 21.588 / 15.053 | 142.279 / 62.006 | 9.15 / 10.02 |
| 400 | 4.562 / 4.443 | 8.323 / 5.974 | 26.188 / 25.741 | 108.527 / 117.733 | 8.53 / 8.38 |

100-ship baseline had severe spikes; 400-ship overall frame tail and throughput worsened. Copy improvement is measurable, global FPS improvement is not established. Territory spillover tested for exact parity and invalidation, not separately timed. No hardware FPS acceptance.

v0.97.102 (optimization implementation closeout): Reuse a detached recursively read-only map in worker publications while exact map values match; mutable gameplay records remain independently copied. Ore/geometry edits replace the map and worker stop clears it. Client territory reuses identical spillover inputs with graph identity, visibility, direct region sums and key order checks; authoritative uncached path unchanged. Full native-enabled economy, focused territory and snapshot lifecycle, import, lobby, construction, fog, speed, snapshot codec, worker, solo, exact native/reference 50/100-tick battle hashes, and 2/4/8-peer threaded ENet gameplay checks pass on Linux Godot 4.7.2. ObjectDB warnings and post-round packet-send errors remain. Snapshot-only live software-rendered A/B at 100/400 ships improves copy p95 8.240→6.428 / 8.323→5.974 ms; no standalone territory timing or hardware FPS acceptance. Manual pinned Windows/Linux native workflow prepared, not run; native remains opt-in. Stop speculative optimization implementation; retain validation and measured regression fixes only. Defer broader packed authority, prediction/scheduling, GPU, replication and multicore redesigns until realistic profiling justifies them.

## v0.111.2–3 construction and wall validation (2026-11-26)

Godot 4.7.2 official Linux, AMD EPYC 9V74, 5 logical CPUs available. Forty 1x seeded headless battle batches (seed 827, GDScript, other local tests running): 100 hulls p50 14.123 ms, p95 36.329 ms, 0/40 deadline misses; 400 hulls p50 73.505 ms, p95 118.369 ms, 8/40 misses. These are informational absolute results, not an isolated before/after comparison.

Run `godot --headless --path . --script res://tests/wall_navigation_benchmark.gd` for the isolated navigation-only workload. It uses 20-unit steps, a 1600-unit vertical wall of four 400-unit segments, four new plans per step, no rocks, hull contacts, economy, rendering or network. All hulls reached their goals. Nearest-rank p95 (ms): 100 hulls unobstructed 0.207, blocked 2.484; 400 hulls unobstructed 0.785, blocked 10.790 (maximum 14.283). Arrival steps including final observation: 51/102 and 51/204 respectively. Concurrent local tests may affect timing. Not an integrated frame-rate or hardware acceptance result.

A frozen two-hull Cruiser/wall render fixture at zoom 18 in the real 1280x720 match scene on Mesa llvmpipe visibly terminated the beam at the wall. No in-game hardware FPS claim; ObjectDB/resource shutdown warnings remain.
