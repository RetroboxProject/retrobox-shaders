// NTSC-Adaptive-Lite  -  Faster for 2-Phase games (only 15 taps!)
// based on Themaister's NTSC shader
// GLSL port of ntsc-lite-pass1.slang (RetroArch GLSL / Nintendo Switch).

#pragma parameter ntsc_nonono              "NTSC-ADAPTIVE-LITE:"                  0.0 0.0 0.0 1.0
#pragma parameter quality                  "    Preset (Svideo=0 Composite=1 RF=2 Custom=-1)" 1.0 -1.0 2.0 1.0
#pragma parameter ntsc_fields              "    Merge Fields"                                  0.0 0.0 1.0 1.0
#pragma parameter ntsc_phase               "    Phase: Auto | 2 phase | 3 phase"               1.0 1.0 3.0 1.0
#pragma parameter ntsc_scale               "    Resolution Scaling"                            1.0 0.20 3.0 0.05
#pragma parameter ntsc_sat                 "    Color Saturation"                              1.0 0.0 2.0 0.01
#pragma parameter ntsc_bright              "    Brightness"                                    1.0 0.0 1.5 0.01
#pragma parameter cust_fringing            "    Custom Fringing Value"                         0.0 0.0 5.0 0.1
#pragma parameter cust_artifacting         "    Custom Artifacting Value"                      0.0 0.0 5.0 0.1
#pragma parameter ntsc_artifacting_rainbow "    Artifacting Rainbow Effect"                    0.0 -1.0 1.0 0.1

#define PI 3.14159265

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
COMPAT_VARYING vec2 pix_no;
COMPAT_VARYING float phase;
COMPAT_VARYING float BRIGHTNESS;
COMPAT_VARYING float SATURATION;
COMPAT_VARYING float FRINGING;
COMPAT_VARYING float ARTIFACTING;
COMPAT_VARYING float CHROMA_MOD_FREQ;
COMPAT_VARYING float MERGE;

uniform mat4 MVPMatrix;
uniform COMPAT_PRECISION int FrameDirection;
uniform COMPAT_PRECISION int FrameCount;
uniform COMPAT_PRECISION vec2 OutputSize;
uniform COMPAT_PRECISION vec2 TextureSize;
uniform COMPAT_PRECISION vec2 InputSize;
uniform COMPAT_PRECISION vec2 OrigInputSize;

// compatibility #defines
#define SourceSize vec4(TextureSize, 1.0 / TextureSize)

#ifdef PARAMETER_UNIFORM
uniform COMPAT_PRECISION float quality;
uniform COMPAT_PRECISION float ntsc_sat;
uniform COMPAT_PRECISION float cust_fringing;
uniform COMPAT_PRECISION float cust_artifacting;
uniform COMPAT_PRECISION float ntsc_bright;
uniform COMPAT_PRECISION float ntsc_scale;
uniform COMPAT_PRECISION float ntsc_fields;
uniform COMPAT_PRECISION float ntsc_phase;
#else
#define quality 1.0
#define ntsc_sat 1.0
#define cust_fringing 0.0
#define cust_artifacting 0.0
#define ntsc_bright 1.0
#define ntsc_scale 1.0
#define ntsc_fields 0.0
#define ntsc_phase 1.0
#endif

void main()
{
	float res = ntsc_scale;
	float OriginalWidth = OrigInputSize.x;
	gl_Position = MVPMatrix * VertexCoord;
	COL0 = COLOR;
	TEX0.xy = TexCoord.xy;
	if (res < 1.0) pix_no = TexCoord.xy * SourceSize.xy * (res * OutputSize.xy / SourceSize.xy); else
                   pix_no = TexCoord.xy * SourceSize.xy * (      OutputSize.xy / SourceSize.xy);
	phase = (ntsc_phase < 1.5) ? ((OriginalWidth > 300.0) ? 2.0 : 3.0) : ((ntsc_phase > 2.5) ? 3.0 : 2.0);

	res = max(res, 1.0);
	CHROMA_MOD_FREQ = (phase < 2.5) ? (4.0 * PI / 15.0) : (PI / 3.0);
	ARTIFACTING = (quality > -0.5) ? quality * 0.5*(res+1.0) : cust_artifacting;
	FRINGING = (quality > -0.5) ? quality : cust_fringing;
	SATURATION = ntsc_sat;
	BRIGHTNESS = ntsc_bright;
	pix_no.x = pix_no.x * res;

	MERGE = (int(quality) == 2 || phase < 2.5) ? 0.0 : 1.0;
	MERGE = (int(quality) == -1) ? ntsc_fields : MERGE;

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
COMPAT_VARYING vec2 pix_no;
COMPAT_VARYING float phase;
COMPAT_VARYING float BRIGHTNESS;
COMPAT_VARYING float SATURATION;
COMPAT_VARYING float FRINGING;
COMPAT_VARYING float ARTIFACTING;
COMPAT_VARYING float CHROMA_MOD_FREQ;
COMPAT_VARYING float MERGE;

// compatibility #defines
#define Source Texture
#define vTexCoord TEX0.xy

#ifdef PARAMETER_UNIFORM
uniform COMPAT_PRECISION float ntsc_artifacting_rainbow;
#else
#define ntsc_artifacting_rainbow 0.0
#endif

#define mix_mat mat3(BRIGHTNESS, FRINGING, FRINGING, ARTIFACTING, 2.0 * SATURATION, 0.0, ARTIFACTING, 0.0, 2.0 * SATURATION)

const mat3 yiq2rgb_mat = mat3(
   1.0, 0.956, 0.6210,
   1.0, -0.2720, -0.6474,
   1.0, -1.1060, 1.7046);

vec3 yiq2rgb(vec3 yiq)
{
   return yiq * yiq2rgb_mat;
}

const mat3 yiq_mat = mat3(
      0.2989, 0.5870, 0.1140,
      0.5959, -0.2744, -0.3216,
      0.2115, -0.5229, 0.3114
);

vec3 rgb2yiq(vec3 col)
{
   return col * yiq_mat;
}

void main()
{
   vec3 col = COMPAT_TEXTURE(Source, vTexCoord).rgb;
   vec3 yiq = rgb2yiq(col);
   vec3 yiq2 = yiq;

   float mod1 = 2.0;
   float mod2 = 3.0;

if (MERGE > 0.5)
{
   float chroma_phase2 = (phase < 2.5) ? PI * (mod(pix_no.y, mod1) + mod(float(FrameCount + 1), 2.0)) : 0.6667 * PI * (mod(pix_no.y, mod2) + mod(float(FrameCount + 1), 2.0));
   float mod_phase2 = (ntsc_artifacting_rainbow + 1.0) * chroma_phase2 + pix_no.x * CHROMA_MOD_FREQ;
   float i_mod2 = cos(mod_phase2);
   float q_mod2 = sin(mod_phase2);
   yiq2.yz *= vec2(i_mod2, q_mod2); // Modulate.
   yiq2 *= mix_mat; // Cross-talk.
   yiq2.yz *= vec2(i_mod2, q_mod2); // Demodulate.
}

   float chroma_phase = (phase < 2.5) ? PI * (mod(pix_no.y, mod1) + mod(float(FrameCount), 2.0)) : 0.6667 * PI * (mod(pix_no.y, mod2) + mod(float(FrameCount), 2.0));
   float mod_phase = (ntsc_artifacting_rainbow + 1.0) * chroma_phase + pix_no.x * CHROMA_MOD_FREQ;

   float i_mod = cos(mod_phase);
   float q_mod = sin(mod_phase);

   yiq.yz *= vec2(i_mod, q_mod); // Modulate.
   yiq *= mix_mat; // Cross-talk.
   yiq.yz *= vec2(i_mod, q_mod); // Demodulate.

   yiq = (MERGE < 0.5) ? yiq : 0.5*(yiq+yiq2);

   FragColor = vec4(yiq, 1.0);
}
#endif
