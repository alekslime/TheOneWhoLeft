shader_type canvas_item;

// PSX crunch messes up your screen real good
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_nearest;

// rez controls - don't push too high or it'll look clean we don't want that lol
uniform int resolution_x = 320; // psx standard
uniform int resolution_y = 240; 
uniform int color_bit_depth = 4; // 16 colors per channel feels right
uniform float dither_strength = 0.03; // grain to hide banding

// jitter section - this is where the magic happens
uniform float jitter_amount = 0.008;
uniform float jitter_speed = 1.2;
uniform float jitter_frequency = 180.0;

// chromatic mess & vignette
uniform float chromatic_aberration_strength : hint_range(0.0, 0.1) = 0.015;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.8;
uniform float vignette_radius : hint_range(0.0, 2.0) = 0.9;

// colour grade: near-black, cold shadows, bone highlights, blood kept saturated
uniform float saturation : hint_range(0.0, 1.0) = 0.2;        // everything that isn't red
uniform float red_keep : hint_range(0.0, 2.0) = 1.2;          // how much red survives the desaturation
uniform float exposure : hint_range(0.5, 3.0) = 1.1;           // overall brightness before the grade
uniform float black_crush : hint_range(0.0, 0.3) = 0.03;
uniform float gamma : hint_range(0.5, 2.0) = 1.25;            // above 1 = darker mid-tones, more contrast
uniform vec3 shadow_tint : source_color = vec3(0.7, 0.76, 1.0);
uniform vec3 shadow_tint_hell : source_color = vec3(1.0, 0.65, 0.65);
uniform vec3 highlight_tint : source_color = vec3(1.0, 0.88, 0.78);
uniform float hell : hint_range(0.0, 1.0) = 0.0;              // set by the ArenaBuilder, 0 in the nave to 1 in the breach
uniform float grain_amount : hint_range(0.0, 0.3) = 0.09;     // signed grain (fine + coarse), leaves pure black alone
uniform float sharpen : hint_range(0.0, 3.0) = 1.2;           // crunches texture detail
uniform float scratch_amount : hint_range(0.0, 0.01) = 0.0015; // vertical film scratches
uniform float speck_amount : hint_range(0.0, 0.01) = 0.0005;   // dust flecks

// light rays from a bright sun, broken up by whatever stands in front of it (Heaven only)
uniform float rays : hint_range(0.0, 2.0) = 0.0;
uniform vec2 sun_uv = vec2(0.5);

// space going wrong (SpaceFX sets these; at 0 they cost nothing)
uniform float warp : hint_range(0.0, 2.0) = 0.0;     // the picture ripples like heat over a stove
uniform float swirl : hint_range(-3.0, 3.0) = 0.0;   // turns the middle of the picture more than the edges
uniform float pinch : hint_range(-1.0, 1.0) = 0.0;   // above 0 pulls the middle in, below 0 bulges it out
uniform float split : hint_range(0.0, 0.1) = 0.0;    // red and blue pulled apart
uniform float negative : hint_range(0.0, 1.0) = 0.0; // a flash of the photographic negative

float hash(vec2 p){
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

vec2 psx_jitter(vec2 uv){
    float t = floor(TIME * jitter_speed * 8.0) / 8.0; // snap time
    
    // horizontal shake per scanline
    float h_shake = hash(vec2(floor(uv.y * jitter_frequency), t)) - 0.5;
    h_shake *= jitter_amount * 0.75;
    
    // vertical wobble
    float v_shake = hash(vec2(floor(uv.x * jitter_frequency * 0.4), t)) - 0.5;
    v_shake *= jitter_amount * 0.35;
    
    // micro-shake for crunchy feel
    float micro = hash(uv * 600.0 + t) - 0.5;
    micro *= jitter_amount * 0.1;
    
    return uv + vec2(h_shake + micro, v_shake + micro);
}

vec2 space_wrong(vec2 uv){
    vec2 d = uv - 0.5;
    float r = length(d * vec2(1.6, 1.0));
    if(abs(swirl) > 0.001){
        float a = swirl * (1.0 - smoothstep(0.0, 0.75, r)) * (1.0 - smoothstep(0.0, 0.75, r));
        d = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d;
    }
    if(abs(pinch) > 0.001){
        d *= 1.0 + pinch * (0.35 - r * r);
    }
    uv = d + 0.5;
    if(warp > 0.001){
        uv += vec2(sin(uv.y * 23.0 + TIME * 3.1) + sin(uv.y * 7.0 - TIME * 1.7),
                   cos(uv.x * 19.0 + TIME * 2.3)) * warp * 0.006;
    }
    return uv;
}

void fragment(){
    // snap to pixel grid
    vec2 px = vec2(1.0 / float(resolution_x), 1.0 / float(resolution_y));
    vec2 suv = SCREEN_UV;
    if(warp > 0.001 || abs(swirl) > 0.001 || abs(pinch) > 0.001){
        suv = clamp(space_wrong(suv), px, 1.0 - px);
    }
    vec2 uv = floor(suv / px) * px + px * 0.5;
    
    uv = psx_jitter(uv); // apply that sweet jitter
    
    vec3 col;
    float ca = chromatic_aberration_strength + split;
    if(ca > 0.001){
        vec2 offset = (uv - 0.5) * ca;
        col.r = texture(SCREEN_TEXTURE, uv + offset).r;
        col.g = texture(SCREEN_TEXTURE, uv).g;
        col.b = texture(SCREEN_TEXTURE, uv - offset).b;
    }else{
        col = texture(SCREEN_TEXTURE, uv).rgb;
    }
    
    // sharpen: push each pixel away from its neighbours (0 skips the four extra reads)
    if(sharpen > 0.001){
        vec3 blur = (texture(SCREEN_TEXTURE, uv + vec2(px.x, 0.0)).rgb + texture(SCREEN_TEXTURE, uv - vec2(px.x, 0.0)).rgb
                   + texture(SCREEN_TEXTURE, uv + vec2(0.0, px.y)).rgb + texture(SCREEN_TEXTURE, uv - vec2(0.0, px.y)).rgb) * 0.25;
        col = max(col + (col - blur) * sharpen, 0.0);
    }
    
    if(rays > 0.001){
        vec2 stride = (sun_uv - uv) * 0.085;
        vec2 at = uv + stride * hash(uv * 911.0);
        float sum = 0.0;
        float weight = 1.0;
        for(int i = 0; i < 10; i++){
            sum += smoothstep(0.94, 1.0, dot(textureLod(SCREEN_TEXTURE, at, 0.0).rgb, vec3(0.333))) * weight;
            at += stride;
            weight *= 0.93;
        }
        col += vec3(1.0, 0.93, 0.82) * sum * 0.05 * rays;
    }
    
    // grade
    col *= exposure;
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    float red = clamp((col.r - max(col.g, col.b)) * 3.0 * red_keep, 0.0, 1.0);
    col = mix(vec3(luma), col, mix(saturation, 1.15, red));
    col *= mix(mix(shadow_tint, shadow_tint_hell, hell), highlight_tint, smoothstep(0.05, 0.6, luma));
    col = max(col - black_crush, 0.0) / (1.0 - black_crush);
    col = pow(col, vec3(gamma));
    
    col = mix(col, vec3(1.0) - clamp(col, 0.0, 1.0), negative);

    // crush colors
    float levels = pow(2.0, float(color_bit_depth));
    col = floor(col * levels) / levels;
    
    // grain: signed, on the pixel grid, fades out in the deepest blacks
    float gl = dot(col, vec3(0.2126, 0.7152, 0.0722));
    vec2 g = uv * vec2(float(resolution_x), float(resolution_y));
    float fine = hash(g + floor(TIME * 20.0)) - 0.5;
    float coarse = hash(floor(g * 0.5) + floor(TIME * 12.0) + 7.0) - 0.5;
    col += (fine * 0.7 + coarse * 0.6) * grain_amount * smoothstep(0.02, 0.25, gl);
    
    // film scratches (thin vertical lines that break up) and dust flecks, both flicker
    float tick = floor(TIME * 10.0);
    float scratch = step(1.0 - scratch_amount, hash(vec2(floor(g.x * 0.5), tick))) * step(0.35, hash(vec2(floor(g.y * 0.05), tick + 3.0)));
    float fleck = step(1.0 - speck_amount, hash(floor(g * 0.5) + floor(TIME * 14.0) * 13.0));
    col += vec3(0.9, 0.88, 0.84) * (scratch * 0.3 + fleck * 0.6);
    
    // vignette
    if(vignette_strength > 0.0){
        float dist = distance(SCREEN_UV, vec2(0.5));
        float vignette = 1.0 - vignette_strength * smoothstep(vignette_radius * 0.5, vignette_radius, dist);
        col *= vignette;
    }
    
    // dither noise
    if(dither_strength > 0.0){
        float noise = hash(SCREEN_UV * 80.0 + floor(TIME * 50.0));
        col += (noise - 0.5) * dither_strength;
    }
    
    COLOR = vec4(col, 1.0);
}