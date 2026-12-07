/*
    Hyllian's CRT Shader

    Copyright (C) 2011-2024 Hyllian - sergiogdb@gmail.com

    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in
    all copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
    THE SOFTWARE.
*/

// GLSL port of crt-hyllian-pass1.slang (RetroArch GLSL / Nintendo Switch).
// The mask tables use index-select helpers instead of (nested) GLSL arrays,
// which need GLSL 1.20 / 4.30 respectively.

#pragma parameter H_OUTPUT_GAMMA    "    Output Gamma"    2.2 1.0 3.0 0.05
#pragma parameter BRIGHTBOOST       "    Brightboost"     1.0 0.5 2.0 0.01

#pragma parameter scan_nonono        "SCANLINES SETTINGS:"                         0.0  0.0 0.0 1.0
#pragma parameter BEAM_MIN_WIDTH     "    Min Beam Width"                        0.72 0.0 1.0 0.01
#pragma parameter BEAM_MAX_WIDTH     "    Max Beam Width"                        1.0  0.0 1.0 0.01
#pragma parameter SCANLINES_STRENGTH "    Scanlines Strength"                    0.72 0.0 1.0 0.01
#pragma parameter SCANLINES_SHAPE    "    Scanlines Shape [ SHARP, SOFT ]"       1.0  0.0 1.0 1.0

#pragma parameter msk_nonono        "MASK SETTINGS:"                                             0.0 0.0  0.0 1.0
#pragma parameter PHOSPHOR_LAYOUT   "    Mask [1-6 APERT, 7-10 DOT, 11-14 SLOT, 15-17 LOTTES]" 1.0 0.0 17.0 1.0
#pragma parameter MASK_STRENGTH     "    Mask Strength"                                          1.0 0.0  1.0 0.02
#pragma parameter H_MaskGamma       "    Mask Gamma"                                             2.4 1.0  3.0 0.05
#pragma parameter MONITOR_SUBPIXELS "    Monitor Subpixels Layout [ RGB, BGR ]"                  0.0 0.0  1.0 1.0

#pragma parameter fil_nonono        "FILTERING SETTINGS:"                            0.0 0.0 0.0 1.0
#pragma parameter SHARPNESS_HACK    "    Sharpness Hack"                             1.0 1.0 4.0 1.0
#pragma parameter CRT_ANTI_RINGING  "    Anti Ringing"                               1.0 0.0 1.0 1.0

#pragma parameter h_nonono        "CURVATURE SETTINGS:"                 0.0  0.0  0.0 1.0
#pragma parameter CURVATURE         "    Curvature Toggle" 0.0 0.0 1.0 1.0
#pragma parameter WARP_X            "        Curvature-X" 0.015 0.0 0.125 0.005
#pragma parameter WARP_Y            "        Curvature-Y" 0.015 0.0 0.125 0.005
#pragma parameter CORNER_SIZE       "        Corner Size" 0.02 0.001 1.0 0.005
#pragma parameter CORNER_SMOOTHNESS "        Corner Smoothness" 1.10 1.0 2.2 0.02

#if defined(VERTEX)

#if __VERSION__ >= 130
#define COMPAT_VARYING out
#define COMPAT_ATTRIBUTE in
#define COMPAT_TEXTURE texture
#else
#define COMPAT_VARYING varying
#define COMPAT_ATTRIBUTE attribute
#define COMPAT_TEXTURE texture2D
#endif

#ifdef GL_ES
#define COMPAT_PRECISION mediump
#else
#define COMPAT_PRECISION
#endif

COMPAT_ATTRIBUTE vec4 VertexCoord;
COMPAT_ATTRIBUTE vec4 COLOR;
COMPAT_ATTRIBUTE vec4 TexCoord;
COMPAT_VARYING vec4 COL0;
COMPAT_VARYING vec4 TEX0;

uniform mat4 MVPMatrix;
uniform COMPAT_PRECISION int FrameDirection;
uniform COMPAT_PRECISION int FrameCount;
uniform COMPAT_PRECISION vec2 OutputSize;
uniform COMPAT_PRECISION vec2 TextureSize;
uniform COMPAT_PRECISION vec2 InputSize;

void main()
{
   gl_Position = MVPMatrix * VertexCoord;
   COL0 = COLOR;
   TEX0.xy = TexCoord.xy * 1.0001;
}

#elif defined(FRAGMENT)

#if __VERSION__ >= 130
#define COMPAT_VARYING in
#define COMPAT_TEXTURE texture
out vec4 FragColor;
#else
#define COMPAT_VARYING varying
#define FragColor gl_FragColor
#define COMPAT_TEXTURE texture2D
#endif

#ifdef GL_ES
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
#define COMPAT_PRECISION mediump
#else
#define COMPAT_PRECISION
#endif

uniform COMPAT_PRECISION int FrameDirection;
uniform COMPAT_PRECISION int FrameCount;
uniform COMPAT_PRECISION vec2 OutputSize;
uniform COMPAT_PRECISION vec2 TextureSize;
uniform COMPAT_PRECISION vec2 InputSize;
uniform sampler2D Texture;
COMPAT_VARYING vec4 TEX0;

// compatibility #defines
#define Source Texture
#define vTexCoord TEX0.xy

#define SourceSize vec4(TextureSize, 1.0 / TextureSize)

#ifdef PARAMETER_UNIFORM
uniform COMPAT_PRECISION float H_OUTPUT_GAMMA;
uniform COMPAT_PRECISION float PHOSPHOR_LAYOUT;
uniform COMPAT_PRECISION float MASK_STRENGTH;
uniform COMPAT_PRECISION float MONITOR_SUBPIXELS;
uniform COMPAT_PRECISION float BRIGHTBOOST;
uniform COMPAT_PRECISION float SCANLINES_SHAPE;
uniform COMPAT_PRECISION float SCANLINES_STRENGTH;
uniform COMPAT_PRECISION float BEAM_MIN_WIDTH;
uniform COMPAT_PRECISION float BEAM_MAX_WIDTH;
uniform COMPAT_PRECISION float CURVATURE;
uniform COMPAT_PRECISION float WARP_X;
uniform COMPAT_PRECISION float WARP_Y;
uniform COMPAT_PRECISION float CORNER_SIZE;
uniform COMPAT_PRECISION float CORNER_SMOOTHNESS;
uniform COMPAT_PRECISION float H_MaskGamma;
#else
#define H_OUTPUT_GAMMA 2.2
#define PHOSPHOR_LAYOUT 1.0
#define MASK_STRENGTH 1.0
#define MONITOR_SUBPIXELS 0.0
#define BRIGHTBOOST 1.0
#define SCANLINES_SHAPE 1.0
#define SCANLINES_STRENGTH 0.72
#define BEAM_MIN_WIDTH 0.72
#define BEAM_MAX_WIDTH 1.0
#define CURVATURE 0.0
#define WARP_X 0.015
#define WARP_Y 0.015
#define CORNER_SIZE 0.02
#define CORNER_SMOOTHNESS 1.10
#define H_MaskGamma 2.4
#endif

// Derived values (the slang version redefines the parameter names as macros).
#define CRT_OutputGamma H_OUTPUT_GAMMA
#define SCANLINES_STRENGTH_EFF (-0.16*SCANLINES_SHAPE+SCANLINES_STRENGTH)
#define CORNER_SMOOTHNESS_EFF (80.0*pow(CORNER_SMOOTHNESS,10.0))

#define GAMMA_OUT(color)   pow(color, vec3(1.0 / CRT_OutputGamma, 1.0 / CRT_OutputGamma, 1.0 / CRT_OutputGamma))

const vec2 corner_aspect   = vec2(1.0,  0.75);

float corner(vec2 coord)
{
    coord = (coord - vec2(0.5)) + vec2(0.5, 0.5);
    coord = min(coord, vec2(1.0) - coord) * corner_aspect;
    vec2 cdist = vec2(CORNER_SIZE);
    coord = (cdist - min(coord, cdist));
    float dist = sqrt(dot(coord, coord));

    return clamp((cdist.x - dist)*CORNER_SMOOTHNESS_EFF, 0.0, 1.0);
}

/* Curvature code. Credits to torridgristle! */

#define SQRT_OF_2  1.4142135623730950488016887242097

// Radius of Convergence = 1.0 - SQRT_OF_2 / 2

#define CONVERGENCE_RADIUS 0.29289321881345247559915563789515

vec2 Warp(vec2 texCoord)
{
   // Non-constant global initializers are not allowed in older GLSL, so this
   // lives inside the function (slang: global CRT_Distortion).
   vec2 CRT_Distortion = vec2(0.0, WARP_Y) * 15.;

   vec2 cCoords = texCoord * 2.0 - 1.0;
   float cCoordsDist = sqrt(cCoords.x * cCoords.x + cCoords.y * cCoords.y);
   cCoords = cCoords / cCoordsDist;
   cCoords = cCoords * (1.0 - pow(vec2(1.0 - (cCoordsDist/SQRT_OF_2)),(1.0/(1.0+CRT_Distortion*0.2))));
   cCoords = cCoords / (1.0-pow(vec2(CONVERGENCE_RADIUS),(1.0/(vec2(1.0)+CRT_Distortion*0.2))));
   cCoords = cCoords * 0.5 + 0.5;

   return cCoords;
}

// Shadow mask.
vec3 Mask(vec2 pos, float shadowMask)
{
    const float maskDark  = 0.0;
    const float maskLight = 1.0;

    vec3 mask = vec3(maskDark, maskDark, maskDark);

    // Very compressed TV style shadow mask.
    if (shadowMask == 15.0)
    {
        float line = maskLight;
        float odd = 0.0;

        if (fract(pos.x*0.166666666) < 0.5) odd = 1.0;
        if (fract((pos.y + odd) * 0.5) < 0.5) line = maskDark;

        pos.x = fract(pos.x*0.333333333);

        if      (pos.x < 0.333) mask.b = maskLight;
        else if (pos.x < 0.666) mask.g = maskLight;
        else                    mask.r = maskLight;
        mask*=line;
    }

    // Stretched VGA style shadow mask (same as prior shaders).
    else if (shadowMask == 16.0)
    {
        pos.x += pos.y*3.0;
        pos.x  = fract(pos.x*0.166666666);

        if      (pos.x < 0.333) mask.b = maskLight;
        else if (pos.x < 0.666) mask.g = maskLight;
        else                    mask.r = maskLight;
    }

    // VGA style shadow mask.
    else if (shadowMask == 17.0)
    {
        pos.xy  = floor(pos.xy*vec2(1.0, 0.5));
        pos.x  += pos.y*3.0;
        pos.x   = fract(pos.x*0.166666666);

        if      (pos.x < 0.333) mask.b = maskLight;
        else if (pos.x < 0.666) mask.g = maskLight;
        else                    mask.r = maskLight;
    }

    return mask;
}

// Index-select helpers. i is an integer-valued float (0.0, 1.0, ...).
vec3 pick2(float i, vec3 a, vec3 b)
{
    return (i < 0.5) ? a : b;
}

vec3 pick3(float i, vec3 a, vec3 b, vec3 c)
{
    return (i < 0.5) ? a : ((i < 1.5) ? b : c);
}

vec3 pick4(float i, vec3 a, vec3 b, vec3 c, vec3 d)
{
    return (i < 0.5) ? a : ((i < 1.5) ? b : ((i < 2.5) ? c : d));
}

vec3 pick6(float i, vec3 a, vec3 b, vec3 c, vec3 d, vec3 e, vec3 f)
{
    return (i < 2.5) ? pick3(i, a, b, c) : pick3(i - 3.0, d, e, f);
}

vec3 pick8(float i, vec3 a, vec3 b, vec3 c, vec3 d, vec3 e, vec3 f, vec3 g, vec3 h)
{
    return (i < 3.5) ? pick4(i, a, b, c, d) : pick4(i - 4.0, e, f, g, h);
}

vec3 pick10(float i, vec3 a, vec3 b, vec3 c, vec3 d, vec3 e, vec3 f, vec3 g, vec3 h, vec3 j, vec3 k)
{
    return (i < 7.5) ? pick8(i, a, b, c, d, e, f, g, h) : pick2(i - 8.0, j, k);
}

/* Mask code pasted from subpixel_masks.h. Masks 3 and 4 added. */
vec3 mask_weights(vec2 coord, float phosphor_layout){

//   if (lottes_mask > 0.5) return Mask(coord);

   if (phosphor_layout > 14.0) return Mask(coord, phosphor_layout);

   vec3 weights = vec3(1.,1.,1.);

   const float on  = 1.;
   const float off = 0.;

   const vec3 red     = vec3(off, off, on );
   const vec3 green   = vec3(off, on,  off);
   const vec3 blue    = vec3(on,  off, off);
   const vec3 magenta = vec3(on,  off, on );
   const vec3 yellow  = vec3(off, on,  on );
   const vec3 cyan    = vec3(on,  on,  off);
   const vec3 black   = vec3(off, off, off);
   const vec3 white   = vec3(on,  on,  on );

   float w, z;

   // This pattern is used by a few layouts, so we'll define it here
   vec3 aperture_classic = mix(magenta, green, floor(mod(coord.x, 2.0)));

   if(phosphor_layout == 0.) return weights;

   else if(phosphor_layout == 1.){
      // classic aperture for RGB panels; good for 1080p, too small for 4K+
      // aka aperture_1_2_bgr
      weights  = aperture_classic;
      return weights;
   }

   else if(phosphor_layout == 2.){
      // Classic RGB layout; good for 1080p and lower
      z = floor(mod(coord.x, 3.0));

      weights = pick3(z, red, green, blue);
      return weights;
   }

   else if(phosphor_layout == 3.){
      // black and white aperture; good for weird subpixel layouts and low brightness; good for 1080p and lower
      z = floor(mod(coord.x, 3.0));

      weights = pick3(z, black, white, black);
      return weights;
   }

   else if(phosphor_layout == 4.){
      // reduced TVL aperture for RGB panels. Good for 4k.
      // aperture_2_4_rgb
      w = floor(mod(coord.x, 4.0));

      weights = pick4(w, red, yellow, cyan, blue);
      return weights;
   }


   else if(phosphor_layout == 5.){
      // black and white aperture; good for weird subpixel layouts and low brightness; good for 4k
      z = floor(mod(coord.x, 4.0));

      weights = pick4(z, black, black, white, white);
      return weights;
   }


   else if(phosphor_layout == 6.){
      // aperture_1_4_rgb; good for simulating lower
      z = floor(mod(coord.x, 4.0));

      weights = pick4(z, red, green, blue, black);
      return weights;
   }

   else if(phosphor_layout == 7.){
      // 2x2 shadow mask for RGB panels; good for 1080p, too small for 4K+
      // aka delta_1_2x1_bgr
      vec3 inverse_aperture = mix(green, magenta, floor(mod(coord.x, 2.0)));
      weights               = mix(aperture_classic, inverse_aperture, floor(mod(coord.y, 2.0)));
      return weights;
   }

   else if(phosphor_layout == 8.){
      // delta_2_4x1_rgb
      w = floor(mod(coord.y, 2.0));
      z = floor(mod(coord.x, 4.0));

      weights = pick2(w, pick4(z, red,  yellow, cyan, blue),
                         pick4(z, cyan, blue,   red,  yellow));
      return weights;
   }

   else if(phosphor_layout == 9.){
      // delta_1_4x1_rgb; dunno why this is called 4x1 when it's obviously 4x2 /shrug
      w = floor(mod(coord.y, 2.0));
      z = floor(mod(coord.x, 4.0));

      weights = pick2(w, pick4(z, red,  green, blue, black),
                         pick4(z, blue, black, red,  green));
      return weights;
   }

   else if(phosphor_layout == 10.){
      // delta_2_4x2_rgb
      w = floor(mod(coord.y, 4.0));
      z = floor(mod(coord.x, 4.0));

      weights = pick4(w, pick4(z, red,  yellow, cyan, blue),
                         pick4(z, red,  yellow, cyan, blue),
                         pick4(z, cyan, blue,   red,  yellow),
                         pick4(z, cyan, blue,   red,  yellow));
      return weights;
   }

   else if(phosphor_layout == 11.){
      // slot mask for RGB panels; looks okay at 1080p, looks better at 4K
      w = floor(mod(coord.y, 4.0));
      z = floor(mod(coord.x, 6.0));

      // use the indexes to find which color to apply to the current pixel
      weights = pick4(w, pick6(z, red,   green, blue,   red,   green, blue),
                         pick6(z, red,   green, blue,   black, black, black),
                         pick6(z, red,   green, blue,   red,   green, blue),
                         pick6(z, black, black, black,  red,   green, blue));
      return weights;
   }

   else if(phosphor_layout == 12.){
      // slot mask for RGB panels; looks okay at 1080p, looks better at 4K
      w = floor(mod(coord.y, 4.0));
      z = floor(mod(coord.x, 6.0));

      // use the indexes to find which color to apply to the current pixel
      weights = pick4(w, pick6(z, black, white, black,  black, white, black),
                         pick6(z, black, white, black,  black, black, black),
                         pick6(z, black, white, black,  black, white, black),
                         pick6(z, black, black, black,  black, white, black));
      return weights;
   }

   else if(phosphor_layout == 13.){
      // based on MajorPainInTheCactus' HDR slot mask
      w = floor(mod(coord.y, 4.0));
      z = floor(mod(coord.x, 8.0));

      weights = pick4(w, pick8(z, red,   green, blue,  black, red,   green, blue,  black),
                         pick8(z, red,   green, blue,  black, black, black, black, black),
                         pick8(z, red,   green, blue,  black, red,   green, blue,  black),
                         pick8(z, black, black, black, black, red,   green, blue,  black));
      return weights;
   }

   else if(phosphor_layout == 14.){
      // same as above but for RGB panels
      w = floor(mod(coord.y, 4.0));
      z = floor(mod(coord.x, 10.0));

      weights = pick4(w, pick10(z, red,   yellow, green, blue,  blue,  red,   yellow, green, blue,  blue ),
                         pick10(z, black, green,  green, blue,  blue,  red,   red,    black, black, black),
                         pick10(z, red,   yellow, green, blue,  blue,  red,   yellow, green, blue,  blue ),
                         pick10(z, red,   red,    black, black, black, black, green,  green, blue,  blue ));
      return weights;
   }

   else return weights;
}




#define pi    3.1415926535897932384626433832795
#define wa    (0.5*pi)
#define wb    (pi)

vec3 resampler3(vec3 x)
{
    vec3 res;

    res.x = (x.x<=0.001) ?  1.0  :  sin(x.x*wa)*sin(x.x*wb)/(wa*wb*x.x*x.x);
    res.y = (x.y<=0.001) ?  1.0  :  sin(x.y*wa)*sin(x.y*wb)/(wa*wb*x.y*x.y);
    res.z = (x.z<=0.001) ?  1.0  :  sin(x.z*wa)*sin(x.z*wb)/(wa*wb*x.z*x.z);

    return res;
}

vec3 get_scanlines(vec3 d0, vec3 d1, vec3 color0, vec3 color1)
{
    if (SCANLINES_SHAPE > 0.5) {
        d0 = exp(-16.0*d0*d0);
        d1 = exp(-16.0*d1*d1);
    }
    else {
        d0 = clamp(2.0*d0, 0.0, 1.0);
        d1 = clamp(2.0*d1, 0.0, 1.0);
        d0 = resampler3(d0);
        d1 = resampler3(d1);
    }

    return (color0*d0+color1*d1);
}

void main()
{
    vec2 texture_size = SourceSize.xy;

    vec3 color;
    vec2 dy = vec2(0.0, 1.0/texture_size.y);

    vec2 WarpedTexCoord = vTexCoord.xy;

    WarpedTexCoord = (CURVATURE > 0.5) ? Warp(WarpedTexCoord) : WarpedTexCoord;

    vec2 pix_coord = WarpedTexCoord.xy*texture_size + vec2(0.0, -0.5);

    vec2 tc = (floor(pix_coord)+vec2(0.5,0.5))/texture_size;

    vec2 fp = fract(pix_coord);

    vec3 color0 = COMPAT_TEXTURE(Source, tc     ).xyz;
    vec3 color1 = COMPAT_TEXTURE(Source, tc + dy).xyz;

    float pos0 = fp.y;
    float pos1 = 1.0 - fp.y;

    vec3 lum0 = mix(vec3(BEAM_MIN_WIDTH), vec3(BEAM_MAX_WIDTH), color0);
    vec3 lum1 = mix(vec3(BEAM_MIN_WIDTH), vec3(BEAM_MAX_WIDTH), color1);

    vec3 d0 = SCANLINES_STRENGTH_EFF*pos0/(lum0*lum0+0.00001);
    vec3 d1 = SCANLINES_STRENGTH_EFF*pos1/(lum1*lum1+0.00001);

    color  = BRIGHTBOOST*get_scanlines(d0, d1, color0, color1);

    color  = clamp(color, 0.0, 1.0);
    color  = GAMMA_OUT(color);

    vec2 mask_coords =vTexCoord.xy * OutputSize.xy;

    vec3 mask = mask_weights(mask_coords, PHOSPHOR_LAYOUT);

    mask = (MONITOR_SUBPIXELS > 0.5) ? mask.bgr : mask;

    color = mask + (1.0 - 2.0*mask)*pow(abs(mask - color), mask*MASK_STRENGTH*(vec3(H_MaskGamma) - 1.0) + 1.0);

    FragColor = vec4(color, 1.0);

    FragColor *= (CURVATURE > 0.5) ? corner(WarpedTexCoord) : 1.0;
}
#endif
