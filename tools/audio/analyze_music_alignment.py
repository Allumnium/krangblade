#!/usr/bin/env python3
"""Offline cover alignment; print a JSON report and candidate runtime maps.

Requires numpy, scipy and ffmpeg. No paid services or asset mutations.
Run from repository root: python tools/audio/analyze_music_alignment.py
"""
import argparse
import hashlib
import os
import tempfile
import scipy
import itertools
import json
import pathlib
import subprocess

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.distance import cdist

SR = 22050
HOP = 2205  # 100 ms
FFT = 8192
STEP = HOP / SR
MIN_CONFIDENCE = 0.70
TIERS = ("Peace", "Mobilization", "Combat")


def features(path):
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR),
        "-f", "f32le", "-"
    ])
    audio = np.frombuffer(raw, dtype="<f4")
    duration = len(audio) / SR
    if duration < 5:
        raise ValueError(f"Too short: {path}")
    padded = np.pad(audio, FFT // 2)
    frames = np.lib.stride_tricks.sliding_window_view(padded, FFT)[::HOP]
    spec = np.abs(np.fft.rfft(frames * np.hanning(FFT), axis=1))
    freqs = np.fft.rfftfreq(FFT, 1 / SR)
    usable = (freqs >= 55) & (freqs <= 2200)
    midi = 69 + 12 * np.log2(freqs[usable] / 440)
    # Weighted soft pitch-class accumulation limits sensitivity to instrumentation.
    weights = np.exp(-0.5 * ((midi[:, None] - np.arange(24, 109)) / 0.35) ** 2)
    pitch = np.sqrt(spec[:, usable]) @ weights
    chroma = np.stack([pitch[:, np.arange(24, 109) % 12 == pc].sum(axis=1)
                       for pc in range(12)], axis=1)
    chroma = gaussian_filter1d(chroma, 1.4, axis=0)
    chroma /= np.maximum(np.linalg.norm(chroma, axis=1, keepdims=True), 1e-9)
    flux = np.maximum(0, np.diff(np.log1p(spec), axis=0, prepend=np.log1p(spec[:1]))).mean(axis=1)
    flux = np.clip(flux / max(np.percentile(flux, 90), 1e-9), 0, 2) / 2
    rms = np.sqrt(np.mean(frames ** 2, axis=1))
    active = rms > max(np.percentile(rms, 90) * 0.03, 1e-6)
    return duration, chroma, flux, active


def align(first, second):
    da, a, fa, aa = first
    db, b, fb, ab = second
    n, m = len(a), len(b)
    # Banded monotonic DTW, allowing local drift but discouraging repeated frames.
    # Feature cost is primarily harmonic; rhythm is a weaker tie-breaker.
    cost = 0.85 * cdist(a, b, metric="sqeuclidean") / 2
    cost += 0.15 * np.abs(fa[:, None] - fb[None, :])
    band = max(5, int(12 / STEP))
    dp = np.full((n, m), np.inf, dtype=np.float32)
    prev = np.zeros((n, m), dtype=np.uint8)
    dp[0, 0] = cost[0, 0]
    for i in range(n):
        center = round(i * (m - 1) / max(1, n - 1))
        for j in range(max(0, center - band), min(m, center + band + 1)):
            if i == j == 0:
                continue
            choices = (dp[i-1, j-1] if i and j else np.inf,
                       dp[i-1, j] + 0.10 if i else np.inf,
                       dp[i, j-1] + 0.10 if j else np.inf)
            k = int(np.argmin(choices))
            dp[i, j] = choices[k] + cost[i, j]
            prev[i, j] = k
    i, j = n - 1, m - 1
    path = []
    while True:
        path.append((i, j))
        if i == j == 0:
            break
        k = prev[i, j]
        if k == 0 and i and j:
            i, j = i - 1, j - 1
        elif k == 1 and i:
            i -= 1
        elif j:
            j -= 1
        else:
            i -= 1
    path = np.array(path[::-1])
    # Compare aligned harmony with unrelated nearby time shifts and the
    # proportional baseline. Silent passages provide no alignment evidence.
    x, y = path.T
    mask = aa[x] & ab[y]
    x, y = x[mask], y[mask]
    if len(x) < 50:
        return {"confidence": 0.0, "durations": [da, db], "anchors": [], "reason": "insufficient active audio"}
    similarity = float(np.mean(np.sum(a[x] * b[y], axis=1)))
    baseline_y = np.clip(np.round(x * (m - 1) / max(n - 1, 1)).astype(int), 0, m - 1)
    baseline = float(np.mean(np.sum(a[x] * b[baseline_y], axis=1)))
    shifted = []
    for offset in (-80, -40, 40, 80):
        z = y + offset
        valid = (z >= 0) & (z < m)
        if valid.any():
            shifted.append(float(np.mean(np.sum(a[x[valid]] * b[z[valid]], axis=1))))
    contrast = similarity - max(shifted, default=similarity)
    coverage = len(np.unique(x)) / n
    # Heuristic, not a calibrated probability. Reject repetitive/ambiguous
    # matches and maps that do not improve on the proportional baseline.
    confidence = min(1.0, max(0.0, (similarity - 0.55) / 0.30),
                     max(0.0, contrast / 0.10), coverage / 0.65)
    if similarity - baseline < 0.008:
        confidence = min(confidence, 0.69)
    anchors = []
    for frame in range(20, n - 20, 40):
        near = np.abs(x - frame) <= 10
        if near.sum() < 5:
            continue
        target = float(np.median(y[near])) * STEP
        source = frame * STEP
        if not (0 <= source <= da and 0 <= target <= db):
            continue
        if anchors and (source <= anchors[-1][0] or target <= anchors[-1][1]):
            continue
        anchors.append([round(source, 3), round(target, 3)])
    if len(anchors) < 3:
        confidence = 0.0
    return {"confidence": round(confidence, 3), "durations": [round(da, 3), round(db, 3)],
            "anchors": anchors, "similarity": round(similarity, 4),
            "proportional_similarity": round(baseline, 4), "contrast": round(contrast, 4),
            "coverage": round(coverage, 3)}


def affine_fit(first, second):
    """Estimate target_time = offset + rate * source_time.

    Independent local feature matching is deliberately conservative. The 100 ms
    feature grid limits precision: errors are landmark estimates, not sample alignment.
    """
    da, a, fa, aa = first
    db, b, fb, ab = second
    n, m = len(a), len(b)
    # Local 8-second harmonic/novelty windows, searched near proportional time.
    # Centered features reduce false positives from sustained similar harmony.
    points = []
    half = 40
    for center in range(half + 20, n - half - 20, 60):
        ix = np.arange(center-half, center+half)
        if aa[ix].mean() < .7:
            continue
        expected = round(center * db / da)
        candidates = np.arange(max(half, expected-100), min(m-half, expected+101))
        if len(candidates) < 10:
            continue
        iy = candidates[:, None] + np.arange(-half, half)
        av = a[ix] - a[ix].mean(axis=0)
        bv = b[iy] - b[iy].mean(axis=1, keepdims=True)
        av_norm = np.linalg.norm(av)
        bv_norm = np.linalg.norm(bv, axis=(1,2))
        if av_norm < .25:
            continue
        harmonic = np.einsum("ij,kij->k", av, bv) / np.maximum(av_norm*bv_norm, 1e-8)
        ar = fa[ix] - fa[ix].mean()
        br = fb[iy] - fb[iy].mean(axis=1, keepdims=True)
        rhythm = (br @ ar) / np.maximum(np.linalg.norm(ar)*np.linalg.norm(br, axis=1), 1e-8)
        score = .85*harmonic + .15*rhythm
        score[ab[iy].mean(axis=1) < .7] = -1
        k = int(np.argmax(score))
        separated = np.abs(candidates - candidates[k]) >= 8
        runner = np.max(score[separated]) if separated.any() else 1
        if score[k] < .35 or score[k] - runner < .045:
            continue
        # Quadratic peak interpolation, not a claim of sub-frame accuracy.
        frac = 0.0
        if 0 < k < len(score)-1:
            l, c, rr = score[k-1:k+2]
            if l+c+rr > -2.0 and l-2*c+rr < -1e-6:
                frac = float(np.clip(.5*(l-rr)/(l-2*c+rr), -.5, .5))
        points.append((center*STEP, (candidates[k]+frac)*STEP, float(score[k])))
    result = {"accepted": False, "durations": [round(da,3), round(db,3)],
              "landmarks": len(points), "resolution_ms": STEP*1000}
    if len(points) < 8:
        return {**result, "reason": "insufficient distinctive matching windows"}
    x, y, scores = np.asarray(points).T
    # Robust initial estimate; final metrics include ALL matched windows.
    from scipy.stats import theilslopes
    rate, offset, _, _ = theilslopes(y, x)
    residual = y - (offset + rate*x)
    coverage = (x.max()-x.min()) / da
    median = float(np.median(np.abs(residual)))
    p95 = float(np.percentile(np.abs(residual),95))
    max_error = float(np.max(np.abs(residual)))
    accepted = (coverage >= .70 and len(x) >= max(8, int(da/12))
                and .97 <= rate <= 1.03 and abs(offset) <= 5
                and median <= .08 and p95 <= .15 and max_error <= .25
                and np.median(scores) >= .50)
    return {**result, "accepted": bool(accepted), "offset": round(float(offset),6),
            "rate": round(float(rate),8), "median_ms": round(median*1000,1),
            "p95_ms": round(p95*1000,1), "max_ms": round(max_error*1000,1),
            "coverage": round(float(coverage),3), "median_similarity": round(float(np.median(scores)),3),
            "reason": "passes affine gate" if accepted else "inconsistent or insufficient timing evidence"}


def predictive(first, second):
    """Local 6-second windows centered on prospective fade midpoints.
    Independent subwindows reject drift/ambiguous repeated phrases. No global
    affine acceptance requirement; both directions use the same landmarks.
    """
    da, a, fa, aa = first
    db, b, fb, ab = second
    points = []
    half = 30
    for center in range(half, len(a)-half, 10):
        ix = np.arange(center-half, center+half)
        if aa[ix].mean() < .65:
            continue
        expected = round(center * db / da)
        candidates = np.arange(max(half, expected-100), min(len(b)-half, expected+101))
        if len(candidates) < 5:
            continue
        iy = candidates[:, None] + np.arange(-half, half)
        def scores(x, y):
            av = a[x] - a[x].mean(axis=0)
            bv = b[y] - b[y].mean(axis=1, keepdims=True)
            harmonic = np.einsum("ij,kij->k", av, bv) / np.maximum(np.linalg.norm(av)*np.linalg.norm(bv, axis=(1,2)), 1e-8)
            ar = fa[x] - fa[x].mean()
            br = fb[y] - fb[y].mean(axis=1, keepdims=True)
            rhythm = (br @ ar) / np.maximum(np.linalg.norm(ar)*np.linalg.norm(br, axis=1), 1e-8)
            return .85*harmonic + .15*rhythm
        score = scores(ix, iy)
        score[ab[iy].mean(axis=1) < .65] = -1
        k = int(np.argmax(score))
        distant = np.abs(candidates-candidates[k]) >= 5
        runner = max(score[distant], default=1.)
        if score[k] < .48 or score[k]-runner < .045:
            continue
        # Check both halves independently near the candidate. Require local
        # timing agreement within 200ms instead of extrapolating a global fit.
        nearby = np.abs(candidates-candidates[k]) <= 5
        left = scores(ix[:half], iy[nearby,:half])
        right = scores(ix[half:], iy[nearby,half:])
        local = candidates[nearby]
        lk, rk = int(np.argmax(left)), int(np.argmax(right))
        drift = max(abs(local[lk]-candidates[k]), abs(local[rk]-candidates[k]), abs(local[lk]-local[rk]))*STEP
        if drift > .20001 or min(left[lk],right[rk]) < .35:
            continue
        points.append([round(center*STEP,3), round(float(candidates[k])*STEP,3), round(float(score[k]),3), round(float(drift),3)])
    def availability(axis, horizon):
        # An immediate fade of 2*horizon centers at the future landmark;
        # runtime uses a shorter fade if the landmark is closer.
        positions = np.arange(0, (da,db)[axis], .1)
        covered = np.zeros(len(positions), dtype=bool)
        for point in points:
            lead = point[axis]-positions
            covered |= (lead >= .25) & (lead <= horizon)
        return round(float(covered.mean()),3) if len(positions) else 0.
    return {"durations":[round(da,3),round(db,3)],"landmarks":points,
            "availability_2s":[availability(i,2) for i in range(2)],
            "availability_4s":[availability(i,4) for i in range(2)]}


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


class AnalysisCache:
    def __init__(self, root, namespace):
        self.root = root / namespace
        self.root.mkdir(parents=True, exist_ok=True)
        self.stats = {"feature_hits":0,"feature_misses":0,"pair_hits":0,"pair_misses":0}

    def feature(self, path, key):
        dest = self.root / (key + ".npz")
        try:
            with np.load(dest, allow_pickle=False) as z:
                result = (float(z["duration"]), z["chroma"], z["flux"], z["active"])
            if result[1].ndim != 2 or result[1].shape[1] != 12 or len(result[1]) != len(result[2]) or len(result[1]) != len(result[3]):
                raise ValueError("invalid feature shape")
            self.stats["feature_hits"] += 1
            return result
        except (OSError, ValueError, KeyError, EOFError):
            result = features(path)
            self.stats["feature_misses"] += 1
            with tempfile.NamedTemporaryFile(dir=self.root, suffix=".npz", delete=False) as tmp:
                np.savez_compressed(tmp, duration=result[0], chroma=result[1], flux=result[2], active=result[3])
                name = tmp.name
            os.replace(name, dest)
            return result

    def pair(self, keys, compute):
        dest = self.root / ("pair-" + "-".join(keys) + ".json")
        try:
            result = json.loads(dest.read_text())
            if not all(k in result for k in ("dtw","affine","predictive")):
                raise ValueError("invalid pair")
            self.stats["pair_hits"] += 1
            return result
        except (OSError, ValueError, TypeError):
            result = compute()
            self.stats["pair_misses"] += 1
            with tempfile.NamedTemporaryFile(dir=self.root, mode="w", delete=False) as tmp:
                json.dump(result, tmp, allow_nan=False)
                name = tmp.name
            os.replace(name, dest)
            return result


def self_test():
    rng = np.random.default_rng(19)
    # A distinctive sequence with a known 1.2-second delay.
    a = np.repeat(rng.random((50, 12)), 8, axis=0)
    a /= np.linalg.norm(a, axis=1, keepdims=True)
    b = np.vstack([np.zeros((12, 12)), a[:-12]])
    zeros = np.zeros(len(a))
    active = np.ones(len(a), dtype=bool)
    test = align((40.0, a, zeros, active), (40.0, b, zeros, active))
    assert test["confidence"] >= MIN_CONFIDENCE, test
    offsets = [y - x for x, y in test["anchors"]]
    assert abs(np.median(offsets) - 1.2) < 0.3, offsets
    flat = np.tile(a[0], (len(a), 1))
    ambiguous = align((40.0, flat, zeros, active), (40.0, flat, zeros, active))
    assert ambiguous["confidence"] < MIN_CONFIDENCE, ambiguous
    # Longer distinctive sequence for the independent affine fit.
    seq = np.repeat(rng.random((200,12)), 6, axis=0)
    seq /= np.linalg.norm(seq, axis=1, keepdims=True)
    shift = 12
    delayed = np.vstack([np.zeros((shift,12)),seq[:-shift]])
    z = np.zeros(len(seq))
    active2 = np.ones(len(seq),dtype=bool)
    fit = affine_fit((120.,seq,z,active2),(120.,delayed,z,active2))
    assert fit["accepted"] and abs(fit["offset"]-1.2) < .15, fit
    inconsistent = np.vstack([delayed[:600],seq[600:]])
    bad = affine_fit((120.,seq,z,active2),(120.,inconsistent,z,active2))
    assert not bad["accepted"], bad
    local = predictive((120.,seq,z,active2),(120.,delayed,z,active2))
    assert local["landmarks"] and abs(np.median([y-x for x,y,_,_ in local["landmarks"]])-1.2) < .15, local
    assert not predictive((40.,flat,zeros,active),(40.,flat,zeros,active))["landmarks"]
    with tempfile.TemporaryDirectory() as root:
        cache = AnalysisCache(pathlib.Path(root), "test")
        value = {"dtw": {}, "affine": {}, "predictive": {}}
        assert cache.pair(["a","b"], lambda: value) == value
        assert cache.pair(["a","b"], lambda: None) == value
        assert cache.pair(["a","c"], lambda: value) == value
        assert cache.stats["pair_hits"] == 1 and cache.stats["pair_misses"] == 2
    print("Synthetic delay, ambiguity, affine, local landmark and cache checks passed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--music-dir", type=pathlib.Path, default=pathlib.Path("assets/music"))
    parser.add_argument("--output", type=pathlib.Path, default=pathlib.Path("music-alignment-report.json"))
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--cache-dir", type=pathlib.Path, default=pathlib.Path(".music-alignment-cache"))
    args = parser.parse_args()
    self_test()
    if args.self_test:
        return
    fingerprint = hashlib.sha256(pathlib.Path(__file__).read_bytes() + np.__version__.encode() + scipy.__version__.encode() + subprocess.check_output(["ffmpeg","-version"])).hexdigest()
    cache = AnalysisCache(args.cache_dir, fingerprint)
    report = {"maps": {}, "pairs": {}, "affine_pairs": {}, "synchronized": {}, "predictive": {}, "asset_hashes": {}}
    for path in sorted(args.music_dir.glob("* — Peace.mp3")):
        family = path.name.removesuffix(" — Peace.mp3")
        files = [args.music_dir / f"{family} — {tier}.mp3" for tier in TIERS]
        if not all(f.is_file() for f in files):
            continue
        keys = [digest(f) for f in files]
        report["asset_hashes"][family] = keys
        data = [cache.feature(f,k) for f,k in zip(files,keys)]
        report["predictive"][family] = {}
        pairs = {}
        affine_pairs = {}
        accepted = {}
        for i, j in itertools.combinations(range(3), 2):
            key = f"{i+1}:{j+1}"
            measured = cache.pair([keys[i], keys[j]], lambda: {"dtw":align(data[i],data[j]),"affine":affine_fit(data[i],data[j]),"predictive":predictive(data[i],data[j])})
            entry, affine, local = measured["dtw"], measured["affine"], measured["predictive"]
            report["predictive"][family][key] = local
            print(f"{family} {key}: local landmarks={len(local['landmarks'])} availability_2s={local['availability_2s']} availability_4s={local['availability_4s']}", flush=True)
            affine_pairs[key] = affine
            print(f"{family} {key}: affine={json.dumps(affine, separators=(chr(44), chr(58)))}", flush=True)
            pairs[key] = entry
            if entry["confidence"] >= MIN_CONFIDENCE:
                accepted[key] = {k: entry[k] for k in ("confidence", "durations", "anchors")}
            print(f"{family} {key}: confidence={entry['confidence']}", flush=True)
        report["pairs"][family] = pairs
        report["affine_pairs"][family] = affine_pairs
        if all(v["accepted"] for v in affine_pairs.values()):
            ab, ac, bc = (affine_pairs[k] for k in ("1:2","1:3","2:3"))
            # All three independently estimated pairs must agree across the timeline.
            expected_rate = ac["rate"]/ab["rate"]
            expected_offset = ac["offset"]-expected_rate*ab["offset"]
            span = data[1][0]
            disagreement = max(abs(expected_offset-bc["offset"]),
                               abs(expected_offset-bc["offset"]+(expected_rate-bc["rate"])*span))
            if disagreement <= .15:
                report["synchronized"][family] = {
                    "durations": [round(d[0],3) for d in data],
                    "offsets": [0.0, ab["offset"], ac["offset"]],
                    "rates": [1.0, ab["rate"], ac["rate"]],
                    "cycle_error_ms": round(disagreement*1000,1)}
            else:
                print(f"{family}: rejected cycle disagreement {disagreement:.3f}s", flush=True)
        if accepted:
            report["maps"][family] = accepted
    if not report["pairs"]:
        raise SystemExit("No complete music families found")
    report["cache"] = cache.stats
    print("CACHE_STATS=" + json.dumps(cache.stats), flush=True)
    args.output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("PREDICTIVE_MAPS=" + json.dumps(report["predictive"], ensure_ascii=False, separators=(",", ":")), flush=True)
    print("SYNC_FAMILIES=" + json.dumps(report["synchronized"], ensure_ascii=False, separators=(",", ":")), flush=True)
    print("RUNTIME_MAPS=" + json.dumps(report["maps"], ensure_ascii=False, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    main()
