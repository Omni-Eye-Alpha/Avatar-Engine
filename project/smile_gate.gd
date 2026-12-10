extends RefCounted
# Only fresh MouthSmile samples can activate a smile. Upper-face motion is a
# possible confounder, never a veto or positive smile evidence.
const CALIBRATION_SAMPLES: int = 16
const ACTIVATION_SAMPLES: int = 3
const MIN_ON: float = 0.065
const MAX_ON: float = 0.12
const MIN_OFF: float = 0.06
const FULL_DELTA: float = 0.20
const BROW_ON: float = 0.045
const BROW_OFF: float = 0.025
const EYE_ON: float = 0.08
const EYE_OFF: float = 0.045
const UPPER_HOLD_SAMPLES: int = 5
const ISOLATION_SAMPLES: int = 120
const ISOLATION_RAISED_MIN: int = 20
const ISOLATION_QUIET_MIN: int = 12
const ISOLATION_MARGIN: float = 0.025
var samples: Array[float] = []
var ready: bool = false
var baseline: float = 0.0
var on_threshold: float = MIN_ON
var off_threshold: float = MIN_OFF
var active: bool = false
var above_count: int = 0
var weight: float = 0.0
var full_delta: float = FULL_DELTA
var neutral_noise: float = 0.0
var fit_running: bool = false
var fit_samples: Array[float] = []
var fit_note: String = "Default smile range"
var fit_count: int = 0
var delta: float = 0.0
var raw_delta: float = 0.0
var upper_active: bool = false
var upper_quiet: int = 0
var blocked: bool = false
var needs_neutral: bool = false
var isolation_running: bool = false
var isolation_ready: bool = false
var isolation_count: int = 0
var isolation_raised: int = 0
var isolation_quiet: int = 0
var isolation_peak: float = 0.0
var isolation_brow_peak: float = 0.0
var isolation_eye_peak: float = 0.0
var isolation_offset: float = 0.0
var isolation_note: String = "Default protection"
var brow_raise: float = 0.0
var eye_raise: float = 0.0

func begin_calibration() -> void:
    ready = false
    samples.clear()
    baseline = 0.0
    on_threshold = MIN_ON
    off_threshold = MIN_OFF
    full_delta = FULL_DELTA
    neutral_noise = 0.0
    fit_note = "Default smile range"
    fit_running = false
    fit_samples.clear()
    fit_count = 0
    isolation_ready = false
    isolation_offset = 0.0
    isolation_note = "Default protection"
    needs_neutral = false
    upper_active = false
    interrupt()

func _clear_smile() -> void:
    active = false
    above_count = 0
    weight = 0.0
    delta = 0.0

func interrupt() -> void:
    needs_neutral = ready and (needs_neutral or upper_active or isolation_running)
    _clear_smile()
    raw_delta = 0.0
    upper_active = false
    upper_quiet = 0
    blocked = false
    brow_raise = 0.0
    eye_raise = 0.0
    if fit_running:
        fit_running = false
        fit_samples.clear()
        fit_note = "Smile fit interrupted"
    if isolation_running:
        isolation_running = false
        isolation_note = "Interrupted; repeat isolation"
    if not ready:
        samples.clear()

func begin_isolation() -> void:
    if not ready:
        isolation_note = "Finish neutral calibration first"
        return
    fit_running = false
    fit_samples.clear()
    isolation_running = true
    isolation_ready = false
    isolation_count = 0
    isolation_raised = 0
    isolation_quiet = 0
    isolation_peak = 0.0
    isolation_brow_peak = 0.0
    isolation_eye_peak = 0.0
    isolation_offset = 0.0
    isolation_note = "Raise brows / widen eyes; keep mouth relaxed"
    needs_neutral = true
    _clear_smile()

func _median(values: Array[float]) -> float:
    var sorted_values: Array[float] = values.duplicate()
    sorted_values.sort()
    var middle: int = int(sorted_values.size() / 2.0)
    return (sorted_values[middle-1] + sorted_values[middle])*0.5 if sorted_values.size()%2 == 0 else sorted_values[middle]

func _update_upper(brow: float, eye: float) -> void:
    brow_raise = maxf(0.0,brow)
    eye_raise = maxf(0.0,eye)
    if brow_raise >= BROW_ON or eye_raise >= EYE_ON:
        upper_active = true
        upper_quiet = 0
    elif upper_active:
        if brow_raise <= BROW_OFF and eye_raise <= EYE_OFF:
            upper_quiet += 1
            if upper_quiet >= UPPER_HOLD_SAMPLES:
                upper_active = false
                upper_quiet = 0
        else:
            upper_quiet = 0

func _learn_isolation() -> void:
    # Explicit, session-only negative examples. Never learn a smile as neutral
    # during ordinary operation. Keep conservative fallback on poor coverage.
    isolation_count += 1
    isolation_peak = maxf(isolation_peak,raw_delta)
    isolation_brow_peak = maxf(isolation_brow_peak,brow_raise)
    isolation_eye_peak = maxf(isolation_eye_peak,eye_raise)
    if brow_raise >= BROW_ON or eye_raise >= EYE_ON:
        isolation_raised += 1
    elif brow_raise <= BROW_OFF and eye_raise <= EYE_OFF:
        isolation_quiet += 1
    if isolation_count >= ISOLATION_SAMPLES:
        isolation_running = false
        if isolation_raised >= ISOLATION_RAISED_MIN and isolation_quiet >= ISOLATION_QUIET_MIN:
            isolation_ready = true
            isolation_offset = isolation_peak + ISOLATION_MARGIN
            isolation_note = "Isolation calibrated"
        else:
            isolation_ready = false
            isolation_note = "Not enough raise / relax motion; retry"

func begin_fit() -> void:
    if not ready or isolation_running:
        fit_note = "Finish neutral / isolation first"
        return
    fit_running = true
    fit_samples.clear()
    fit_count = 0
    fit_note = "Hold your natural smile"
    _clear_smile()

func _fit_sample(evidence: float, usable: bool) -> void:
    fit_count += 1
    if usable:
        fit_samples.append(maxf(0.0,evidence))
    else:
        fit_samples.clear()
    if fit_samples.size() >= 18:
        var peak: float = _median(fit_samples)
        var noise_floor: float = maxf(0.025,5.0*neutral_noise+0.012)
        if noise_floor <= MIN_ON and peak >= noise_floor*1.5 and float(fit_samples.max())-float(fit_samples.min()) <= maxf(0.035,peak*0.4):
            on_threshold = clampf(peak*0.28,noise_floor,MIN_ON)
            off_threshold = on_threshold*0.65
            full_delta = maxf(on_threshold+0.025,peak)
            fit_running = false
            fit_note = "Smile range fitted; relax then smile"
            needs_neutral = true
        else:
            fit_samples.pop_front()
    if fit_running and fit_count >= 100:
        fit_running = false
        fit_note = "No distinct smile measured; recenter / retry"
    _clear_smile()

func sample(value: float, brow: float = 0.0, eye: float = 0.0, cheek_support: bool = false) -> void:
    if not is_finite(value) or not is_finite(brow) or not is_finite(eye):
        interrupt()
        return
    if value < -1.01 or value > 1.01:
        interrupt()
        return
    value = clampf(value,-1.0,1.0)
    if not ready:
        samples.append(value)
        if samples.size() < CALIBRATION_SAMPLES:
            return
        var center: float = _median(samples)
        var deviations: Array[float] = []
        for v in samples:
            deviations.append(absf(v-center))
        var mad: float = _median(deviations)
        if mad > 0.025 or float(samples.max())-float(samples.min()) > 0.15:
            samples.pop_front()
            return
        baseline = center
        neutral_noise = mad
        on_threshold = clampf(0.025+5.0*mad,MIN_ON,MAX_ON)
        off_threshold = maxf(MIN_OFF,on_threshold*0.67)
        ready = true
        samples.clear()
        return
    raw_delta = value-baseline
    _update_upper(brow,eye)
    blocked = false
    if isolation_running:
        _learn_isolation()
        blocked = true
        _clear_smile()
        return
    delta = raw_delta
    var isolated: bool = isolation_ready and brow_raise <= isolation_brow_peak+0.025 and eye_raise <= isolation_eye_peak+0.045
    # Corroboration is bilateral partial eye compression, never eye widening or a blink.
    # Mouth evidence is still mandatory. Do not infer a smile from eyes alone.
    var corroborated: bool = cheek_support and eye_raise <= EYE_OFF
    if fit_running:
        var fit_evidence: float = raw_delta-isolation_offset if upper_active and isolated else raw_delta
        _fit_sample(fit_evidence,not upper_active or isolated or corroborated)
        return
    # Continuous mouth evidence. Upper-face activity is not a veto. A bounded
    # estimate of contamination reduces small correlated signals, not an entire smile.
    var interference: float = clampf(0.30*brow_raise+0.18*eye_raise,0.0,0.12)
    if isolated and upper_active:
        interference = isolation_offset
    elif corroborated:
        interference *= 0.35
    delta = raw_delta-interference
    blocked = raw_delta > off_threshold and delta <= off_threshold
    needs_neutral = false
    if delta <= off_threshold:
        _clear_smile()
        return
    if not active:
        if delta >= on_threshold:
            above_count += 1
        else:
            above_count = 0
        if above_count < ACTIVATION_SAMPLES:
            return
        active = true
    weight = pow(clampf((delta-off_threshold)/(full_delta-off_threshold),0.0,1.0),0.8)
