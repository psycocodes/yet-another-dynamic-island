#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 u_size;    // width, height, backingScale, opacity
    vec4 u_plate;   // pose.width, pose.height, pose.scale, pose.softness
    vec4 u_grid;    // pitch, columns, rows, fieldRadius
    vec4 u_state;   // pose.glow, pose.grid, pose.live, pose.cool
    vec4 u_wave;    // carrier, rest, flowOffset, flowSpacing
    vec4 u_phases;  // phase0, phase1, phase2, phase3
    vec4 u_scan;    // stage (0=rec,1=proc,2=done,3=fail), elapsed, speedAtDone, shimmer
    vec4 u_base;    // palette.base
    vec4 u_core;    // palette.core
    vec4 u_hist0;   // history[0..3]
    vec4 u_hist1;   // history[4..7]
    vec4 u_hist2;   // history[8..11]
    vec4 u_hist3;   // history[12..15]
};

const float PI = 3.14159265;
const float TAU = 6.28318530;

float sstep(float edge0, float edge1, float x) {
    float t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

float rounded_box(vec2 point, vec2 half_size, float radius) {
    vec2 q = abs(point) - half_size + radius;
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

float coverage(float distance, float softness) {
    return sstep(softness, -softness, distance);
}

float bump(float d, float w) {
    float r = d / w;
    return exp(-(r * r));
}

float tanh_approx(float x) {
    float cx = clamp(x, -10.0, 10.0);
    float e = exp(2.0 * cx);
    return (e - 1.0) / (e + 1.0);
}

void composite(inout vec4 destination, vec3 color, float alpha_in) {
    float alpha = clamp(alpha_in, 0.0, 1.0);
    destination = vec4(
        color * alpha + destination.rgb * (1.0 - alpha),
        alpha + destination.a * (1.0 - alpha)
    );
}

vec4 dithered(vec4 result_in, vec2 position) {
    vec4 result = result_in;
    if (result.a > 0.0) {
        vec2 pixel = floor(position);
        float n1 = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
        float n2 = fract(52.9829189 * fract(dot(pixel + vec2(17.0, 31.0), vec2(0.06711056, 0.00583715))));
        float dither = ((n1 - n2) / 255.0) * result.a;
        result = vec4(clamp(result.rgb + vec3(dither), vec3(0.0), vec3(result.a)), result.a);
    }
    return result;
}

float hist_at(int idx) {
    int i = clamp(idx, 0, 15);
    if (i < 4) return u_hist0[i];
    if (i < 8) return u_hist1[i - 4];
    if (i < 12) return u_hist2[i - 8];
    return u_hist3[i - 12];
}

float sample_hist(float delay_sec) {
    float f = clamp(delay_sec / 0.40 * 15.0, 0.0, 15.0);
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 15);
    return mix(hist_at(i0), hist_at(i1), fract(f));
}

vec3 eval_scan(float x, float half_width) {
    float stage = u_scan.x;
    float e = u_scan.y;
    if (stage < 0.5) {
        float p = 0.5 - 0.5 * cos(PI * clamp(e / 0.42, 0.0, 1.0));
        float reach = (half_width + 12.0) * p;
        float head = 2.8 * (1.0 - sstep(0.08, 0.42, e));
        float unfold = sstep(0.0, 0.10, e);
        float d = abs(x);
        float drawn = unfold * (1.0 - sstep(max(reach - 14.0, 0.0), max(reach, 0.001), d));
        float amp = drawn * (1.0 - sstep(max(reach - 22.0, 0.0), max(reach - 3.0, 0.001), d));
        float beam = head * bump(d - reach, 6.0);
        float swell = 1.8 * unfold * (head / 2.8) * bump(d - max(reach - 14.0, 0.0), 14.0);
        return vec3(amp, amp + beam, swell);
    } else if (stage < 1.5) {
        float enter = sstep(0.0, 0.35, e);
        float spacing = max(u_wave.w, 1.0);
        float d = mod(x - u_wave.z + spacing * 0.5, spacing) - spacing * 0.5;
        float light = bump(d, 7.0);
        float head = 2.5 * sstep(0.05, 0.30, e) * u_scan.w;
        return vec3(1.0, 1.0 + head * light, 0.9 * enter * light);
    } else if (stage < 2.5) {
        float target = half_width + 8.0;
        float t = clamp(e / 0.30, 0.0, 1.0);
        float t2 = t * t;
        float t3 = t2 * t;
        float front = (t3 - 2.0 * t2 + t) * 0.30 * u_scan.z + (3.0 * t2 - 2.0 * t3) * target;
        float dc = abs(x);
        float keep = sstep(front - 12.0, front - 2.0, dc);
        float spacing = max(u_wave.w, 1.0);
        float dl = mod(x - u_wave.z + spacing * 0.5, spacing) - spacing * 0.5;
        float light = bump(dl, 7.0);
        float head = 2.8 * sstep(0.0, 0.04, e) * (1.0 - sstep(0.22, 0.32, e));
        float glow_f = 2.5 * u_scan.w * (1.0 - sstep(0.0, 0.18, e));
        return vec3(keep, keep * (1.0 + glow_f * light) + head * bump(dc - front, 6.0), keep * 0.9 * light);
    }
    return vec3(1.0, 1.0, 0.0);
}

vec2 eval_dot(int i, int j, float columns, float rows, float pitch, float half_width) {
    float x = (float(i) - (columns - 1.0) * 0.5) * pitch;
    if (abs(x) > half_width) return vec2(0.0);

    vec3 sc = eval_scan(x, half_width);
    float amp = sc.x;
    float bright = sc.y;
    float swell = sc.z;

    float mid = (rows - 1.0) * 0.5;
    float half_r = mid - 0.55;
    float own = abs(x);
    float xn = (x + half_width) / max(u_plate.x, 1.0);
    float ends = min(
        sstep(-half_width + 3.0, -half_width + 17.0, x),
        sstep(-half_width + 3.0, -half_width + 17.0, -x)
    );
    float reach = 1.0 - 0.8 * sstep(14.0, half_width, own);
    float delay = own / 150.0;
    float a = sample_hist(delay);
    float emphasis = 0.35 + 0.65 * min(a / (a + 0.06), 2.0);

    float helix = (u_wave.y + swell + half_r * 0.55 * a * reach)
        * sin(TAU * 1.6 * xn - u_wave.x);

    float spread0 = a * emphasis * (
        0.55 * sin(TAU * 1.4 * xn - u_phases.x) +
        0.42 * sin(TAU * 2.4 * xn - u_phases.y) +
        0.30 * sin(TAU * 3.8 * xn - u_phases.z) +
        0.20 * sin(TAU * 5.6 * xn - u_phases.w)
    );
    float spread1 = a * emphasis * (
        0.55 * sin(TAU * 1.4 * xn - u_phases.x - 2.3) +
        0.42 * sin(TAU * 2.4 * xn - u_phases.y + 1.1) +
        0.30 * sin(TAU * 3.8 * xn - u_phases.z - 1.8) +
        0.20 * sin(TAU * 5.6 * xn - u_phases.w + 2.7)
    );

    float y0 = mid - half_r * tanh_approx((helix + half_r * 0.7 * spread0 * reach) / half_r) * ends * amp;
    float y1 = mid + half_r * tanh_approx((helix + half_r * 0.7 * spread1 * reach) / half_r) * ends * amp;

    float spatial = (0.3 + 0.7 * min(a * 1.8, 1.0)) * (0.45 + 0.55 * ends);
    float bness = spatial * amp + 0.36 * max(bright - amp, 0.0);

    float d0 = abs(float(j) - y0);
    float d1 = abs(float(j) - y1);
    float l0 = min(exp(-d0 * d0 / 0.38) + 0.45 * exp(-d0 / 0.8), 1.2) * bness;
    float l1 = min(exp(-d1 * d1 / 0.38) + 0.45 * exp(-d1 / 0.8), 1.2) * bness;

    float power = clamp(1.0 - (1.0 - min(l0, 1.0)) * (1.0 - min(l1, 1.0)), 0.0, 1.0);
    float fresh = clamp((l0 + l1) * 0.55, 0.0, 1.0);
    return vec2(power, fresh);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 position = uv * u_size.xy * max(u_size.z, 1.0);
    float scale = max(u_plate.z, 0.001);
    vec2 point = ((uv - 0.5) * u_size.xy) / scale;
    float pixel = 1.0 / (max(u_size.z, 1.0) * scale);
    float aa = pixel * 0.75 + max(u_plate.w, 0.0) * 0.72;
    vec2 half_size = u_plate.xy * 0.5;
    float radius = clamp(u_grid.w, 0.0, u_plate.y * 0.5);
    float distance = rounded_box(point, half_size, radius);
    float shape = coverage(distance, aa);

    vec4 result = vec4(0.0);

    if (u_state.x > 0.01) {
        float reach = 34.0 + 20.0 * u_state.x;
        float t = clamp(length(point) / reach, 0.0, 1.0);
        float strength = 0.3 * 0.55 * min(1.0, u_state.x);
        vec3 middle = mix(u_base.rgb, u_core.rgb, 0.5);
        composite(result, mix(middle, u_base.rgb, t), strength * (1.0 - t) * shape);
    }

    int columns = int(u_grid.y + 0.5);
    int rows = int(u_grid.z + 0.5);
    float pitch = u_grid.x;
    vec2 center_offset = vec2(float(columns) - 1.0, float(rows) - 1.0) * 0.5;
    int i0 = int(round(point.x / pitch + center_offset.x));
    int j0 = int(round(point.y / pitch + center_offset.y));

    if (i0 >= 0 && j0 >= 0 && i0 < columns && j0 < rows) {
        vec2 center = (vec2(float(i0), float(j0)) - center_offset) * pitch;
        float cap = -rounded_box(center, half_size, radius);
        float mask = sstep(1.4, 4.6, cap);
        if (mask > 0.0) {
            vec2 val = eval_dot(i0, j0, float(columns), float(rows), pitch, half_size.x);
            float power = max(val.x, 1e-5);
            float fresh = val.y;
            float row_norm = abs(center.y) / max(half_size.y, 1e-4);
            float presence = 0.5 + 0.5 * max(u_state.z, u_state.w);
            float floor_alpha = 0.07 * (1.0 - 0.7 * sstep(0.35, 0.95, row_norm)) * presence * u_state.y;
            float alpha = floor_alpha + (0.96 - floor_alpha) * pow(power, 0.9 * mix(1.4, 1.0, fresh));
            float dot_radius = (0.25 + 0.17 * pow(power, 0.6))
                * mix(1.0, mix(0.82, 1.0, fresh), sstep(0.03, 0.2, power)) * pitch;
            float core = clamp(power * power * 1.1, 0.0, 0.9) * mix(0.3, 1.0, fresh);
            vec3 color = mix(u_base.rgb, u_core.rgb, core);
            float from_center = length(point - center);
            if (power > 0.05) {
                composite(
                    result,
                    color,
                    0.132 * power * power * mask * shape * coverage(from_center - pitch * 0.48, aa * 1.8)
                );
            }
            composite(result, color, alpha * mask * shape * coverage(from_center - dot_radius, aa));
        }
    }

    result *= u_size.w * qt_Opacity;
    fragColor = dithered(result, position);
}
