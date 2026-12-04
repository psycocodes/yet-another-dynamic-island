.pragma library

// Lightweight scalar-only Dot Scope state (physics/springs/auto-level).
// The per-dot braided oscilloscope field is evaluated directly on the GPU in dot_scope.frag.

var PI = Math.PI;
var TAU = Math.PI * 2.0;
var SPEEDS = [0.8, 1.25, 1.85, 2.6];
var START_WIDTH = 26.0;
var BREATH_PERIOD = 5.5;
var HIDDEN_SCALE = 0.9;
var HIDDEN_SOFTNESS = 3.0;
var WORK_HELIX = 2.6;
var FLOW_SPACING = 0.7;
var CARRIER_REST = 0.14;

function clamp(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v); }
function smoothstep(a, b, x) { var t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
function loudnessFromRms(rms) { return 20.0 * Math.log(Math.max(rms, 0.0) + 1e-6) / Math.LN10; }

function createSpring(x) { return { x: x, v: 0.0, target: x }; }

function springStepTo(s, target, duration, bounce, dt) {
    s.target = target;
    if (dt <= 0.0 || !isFinite(dt)) return;
    var omega = TAU / Math.max(duration, 0.01);
    var zeta = bounce >= 0.0 ? Math.max(1.0 - bounce, 0.0) : 1.0 / Math.max(1.0 + bounce, 0.01);
    var x0 = s.x - s.target;
    var v0 = s.v;
    if (zeta < 1.0 - 1e-4) {
        var decay = zeta * omega;
        var omegaD = omega * Math.sqrt(1.0 - zeta * zeta);
        var exp = Math.exp(-decay * dt);
        var sin = Math.sin(omegaD * dt);
        var cos = Math.cos(omegaD * dt);
        var sinOverD = sin / omegaD;
        s.x = s.target + exp * (x0 * (cos + decay * sinOverD) + v0 * sinOverD);
        s.v = exp * (-x0 * omega * omega * sinOverD + v0 * (cos - decay * sinOverD));
    } else {
        var expC = Math.exp(-omega * dt);
        var c = v0 + omega * x0;
        s.x = s.target + (x0 + c * dt) * expC;
        s.v = (v0 - omega * c * dt) * expC;
    }
}

function createScope() {
    var hist = [];
    for (var i = 0; i < 16; i++) hist.push(0.0);
    return {
        stage: "recording",
        elapsed: 0.0,
        time: 0.0,
        speedAtDone: 0.0,
        flowOffset: 0.0,
        flowTurn: 0.0,
        carrier: 0.0,
        live: 0.0,
        grid: 0.0,
        autoPeak: -30.0,
        autoRoom: -55.0,
        voiceLevel: 0.0,
        reservoir: 0.0,
        energy: 0.0,
        kick: 0.0,
        kickVel: 0.0,
        envelope: 0.0,
        amplitude: 0.0,
        ampVel: 0.0,
        glowFast: 0.0,
        glowSpring: 0.0,
        glowSpringVel: 0.0,
        glowSlow: 0.0,
        glow: 0.0,
        phases: [0.1, 1.7, 3.3, 4.6],
        hist: hist,
        histTimer: 0.0,
        width: createSpring(START_WIDTH),
        opacity: createSpring(0.0),
        scale: createSpring(HIDDEN_SCALE),
        softness: createSpring(HIDDEN_SOFTNESS),
        cool: createSpring(0.0),
        fail: createSpring(0.0)
    };
}

function restartScope(old) {
    var sc = createScope();
    sc.autoPeak = old.autoPeak;
    sc.autoRoom = old.autoRoom;
    return sc;
}

function advanceScope(sc, dtRaw, stage, visible, loudnessDb) {
    var h = clamp(dtRaw, 0.001, 0.05);
    if (stage !== sc.stage) {
        if (stage === "done") {
            var pulseSpd = (64.0 * 0.5 + 12.0) / (1.4 * 1.1);
            sc.speedAtDone = 1.5 * pulseSpd;
        }
        if (stage === "processing") {
            sc.flowOffset = -sc.width.x * 0.5 - 4.0;
        }
        sc.stage = stage;
        sc.elapsed = 0.0;
    }

    var recording = sc.stage === "recording" && visible;
    var level = 0.0;
    if (recording) {
        var db = Math.max(loudnessDb, -120.0);
        var roomTime = db < sc.autoRoom ? 0.3 : 6.0;
        sc.autoRoom += (db - sc.autoRoom) * (1.0 - Math.exp(-h / roomTime));
        var lowest = Math.max(sc.autoRoom, -60.0) + 16.0;
        if (db > sc.autoPeak) {
            sc.autoPeak += (db - sc.autoPeak) * (1.0 - Math.exp(-h / 0.04));
        } else {
            sc.autoPeak += (lowest - sc.autoPeak) * (1.0 - Math.exp(-h / 3.0));
        }
        sc.autoPeak = Math.max(sc.autoPeak, lowest);
        var low = Math.max(Math.max(sc.autoRoom, -60.0) + 5.0, sc.autoPeak - 24.0);
        level = clamp((db - low) / Math.max(sc.autoPeak - low, 1.0), 0.0, 1.0);
    }

    var prevV = sc.voiceLevel;
    var vTime = level > sc.voiceLevel ? 0.035 : 0.095;
    sc.voiceLevel += (level - sc.voiceLevel) * (1.0 - Math.exp(-h / vTime));
    var rise = Math.max((sc.voiceLevel - prevV) / h, 0.0);
    sc.reservoir += (1.75 * sc.voiceLevel * sc.voiceLevel - sc.reservoir / 1.8) * h;
    sc.energy = 1.0 - Math.exp(-sc.reservoir * 1.45);
    var kw = TAU * 1.3;
    sc.kickVel += (-kw * kw * sc.kick - 2.0 * 0.22 * kw * sc.kickVel + 15.0 * rise + 2.2 * sc.voiceLevel) * h;
    sc.kick += sc.kickVel * h;

    sc.live += ((recording ? 1.0 : 0.0) - sc.live) * (1.0 - Math.exp(-h / 0.55));

    var envT = sc.voiceLevel > sc.envelope ? 0.022 : 0.15;
    sc.envelope += (sc.voiceLevel - sc.envelope) * (1.0 - Math.exp(-h / envT));
    var aw = TAU * 6.5;
    sc.ampVel += (-aw * aw * (sc.amplitude - sc.envelope) - 2.0 * 0.52 * aw * sc.ampVel) * h;
    sc.amplitude += sc.ampVel * h;

    var gfT = sc.voiceLevel > sc.glowFast ? 0.045 : 0.13;
    sc.glowFast += (sc.voiceLevel - sc.glowFast) * (1.0 - Math.exp(-h / gfT));
    var gw = TAU * 3.6;
    sc.glowSpringVel += (-gw * gw * (sc.glowSpring - sc.glowFast) - 2.0 * 0.5 * gw * sc.glowSpringVel) * h;
    sc.glowSpring += sc.glowSpringVel * h;
    var gsT = sc.voiceLevel > sc.glowSlow ? 0.15 : 0.7;
    sc.glowSlow += (sc.voiceLevel - sc.glowSlow) * (1.0 - Math.exp(-h / gsT));
    var swell = 0.8 * Math.max(sc.glowSpring - 0.25, 0.0) + 0.04 * Math.max(sc.kick, -0.5);
    sc.glow = Math.min(Math.max(swell, 0.0) + 0.42 * sc.glowSlow + 0.2 * sc.energy, 1.15) * sc.live;

    var go = 0.6 + 1.1 * Math.min(sc.envelope * 1.6, 1.0);
    for (var p = 0; p < 4; p++) {
        sc.phases[p] = (sc.phases[p] + h * TAU * SPEEDS[p] * go) % TAU;
    }

    var ampNow = Math.max(sc.amplitude, 0.0) * sc.live;
    sc.histTimer += h;
    var slice = 0.40 / 15.0;
    while (sc.histTimer >= slice) {
        sc.histTimer -= slice;
        sc.hist.pop();
        sc.hist.unshift(ampNow);
    }
    sc.hist[0] = ampNow;

    var working = sc.stage === "processing" || sc.stage === "done";
    sc.flowTurn += ((working ? 1.0 : 0.0) - sc.flowTurn) * (1.0 - Math.exp(-h / 0.25));
    var flowSp = FLOW_SPACING * 64.0;
    var flowSpd = flowSp / 1.1;
    if (working) {
        sc.flowOffset += flowSpd * h;
    }
    var restTurn = CARRIER_REST + 0.22 * sc.energy;
    var flowTurnHz = flowSpd * 1.6 / Math.max(sc.width.x, 1.0);
    var turn = restTurn + (flowTurnHz - restTurn) * sc.flowTurn;
    sc.carrier = (sc.carrier + h * TAU * turn) % TAU;

    var targetWidth = sc.stage === "recording" ? 92.0 : (sc.stage === "failed" ? sc.width.target : 64.0);
    springStepTo(sc.width, targetWidth, 0.30, 0.15, h);
    springStepTo(sc.opacity, visible ? 1.0 : 0.0, 0.30, 0.0, h);
    springStepTo(sc.scale, visible ? 1.0 : HIDDEN_SCALE, 0.30, 0.15, h);
    springStepTo(sc.softness, visible ? 0.0 : HIDDEN_SOFTNESS, 0.30, 0.0, h);
    springStepTo(sc.cool, working ? 1.0 : 0.0, 0.30, 0.0, h);
    springStepTo(sc.fail, sc.stage === "failed" ? 1.0 : 0.0, 0.30, 0.0, h);

    if (sc.stage === "recording") sc.grid = Math.min(sc.elapsed / 0.3, 1.0);
    else if (sc.stage === "done") sc.grid = 1.0 - smoothstep(0.2, 0.4, sc.elapsed);
    else sc.grid = 1.0;

    sc.elapsed += h;
    sc.time += h;
}

function mix3(a, b, t) {
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

function scopeUniforms(sc) {
    var cool = clamp(sc.cool.x, 0.0, 1.0);
    var fail = clamp(sc.fail.x, 0.0, 1.0);
    var base = mix3(mix3([0.86, 0.83, 0.77], [0.70, 0.78, 0.90], cool), [1.0, 0.38, 0.31], fail);
    var core = mix3(mix3([0.98, 0.96, 0.92], [0.92, 0.95, 1.0], cool), [1.0, 0.66, 0.6], fail);
    var breath = 0.5 + 0.5 * Math.sin(sc.time * TAU / BREATH_PERIOD);
    var helix = sc.stage === "processing"
        ? 1.0 + (WORK_HELIX - 1.0) * smoothstep(0.0, 0.35, sc.elapsed)
        : (sc.stage === "done" ? WORK_HELIX : 1.0);
    var rest = (0.55 + 0.35 * breath) * (0.4 + 0.6 * sc.live) * helix;
    var stageNum = sc.stage === "recording" ? 0.0 : (sc.stage === "processing" ? 1.0 : (sc.stage === "done" ? 2.0 : 3.0));
    return {
        width: Math.max(sc.width.x, 21.0),
        height: 21.0,
        opacity: clamp(sc.opacity.x, 0.0, 1.0),
        scale: Math.max(sc.scale.x, 0.01),
        softness: clamp(sc.softness.x, 0.0, HIDDEN_SOFTNESS),
        glow: sc.glow,
        grid: sc.grid,
        live: sc.live,
        cool: cool,
        carrier: sc.carrier,
        rest: rest,
        flowOffset: sc.flowOffset,
        flowSpacing: FLOW_SPACING * 64.0,
        phases: sc.phases,
        stageNum: stageNum,
        elapsed: sc.elapsed,
        speedAtDone: sc.speedAtDone,
        base: base,
        core: core,
        hist: sc.hist
    };
}
