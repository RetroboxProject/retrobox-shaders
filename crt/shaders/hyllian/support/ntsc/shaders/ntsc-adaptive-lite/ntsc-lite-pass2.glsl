// NTSC-Adaptive-Lite
// based on Themaister's NTSC shader
// GLSL port of ntsc-lite-pass2.slang (RetroArch GLSL / Nintendo Switch).
// The filter taps are unrolled (same coefficients as the slang version) so the
// shader does not depend on GLSL array constructors.

#pragma parameter chroma_scale "    Chroma Scaling"                  1.0 0.2 4.0 0.1
#pragma parameter ntsc_scale   "    Resolution Scaling"              1.0 0.20 3.0 0.05
#pragma parameter ntsc_phase   "    Phase: Auto | 2 phase | 3 phase" 1.0 1.0 3.0 1.0
#pragma parameter linearize    "    Linearize Output Gamma"          0.0 0.0 1.0 1.0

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

// compatibility #defines
#define SourceSize vec4(TextureSize, 1.0 / TextureSize)

void main()
{
   gl_Position = MVPMatrix * VertexCoord;
   COL0 = COLOR;
   TEX0.xy = TexCoord.xy - vec2(0.5 / SourceSize.x, 0.0); // Compensate for decimate-by-2.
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
uniform COMPAT_PRECISION vec2 OrigInputSize;
uniform sampler2D Texture;
COMPAT_VARYING vec4 TEX0;

// compatibility #defines
#define Source Texture
#define vTexCoord TEX0.xy

#define SourceSize vec4(TextureSize, 1.0 / TextureSize)

#ifdef PARAMETER_UNIFORM
uniform COMPAT_PRECISION float linearize;
uniform COMPAT_PRECISION float ntsc_scale;
uniform COMPAT_PRECISION float ntsc_phase;
uniform COMPAT_PRECISION float chroma_scale;
#else
#define linearize 0.0
#define ntsc_scale 1.0
#define ntsc_phase 1.0
#define chroma_scale 1.0
#endif

vec3 fetch_offset(float offset, vec2 one_x)
{
   /* Insert chroma scaling. Thanks to guest.r ideas. */

   vec3 yiq;

   yiq.x  = COMPAT_TEXTURE(Source, vTexCoord + vec2((offset) * (one_x.x), 0.0)).x;
   yiq.yz = COMPAT_TEXTURE(Source, vTexCoord + vec2((offset) * (one_x.y), 0.0)).yz;

   return yiq;
}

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
   float res = ntsc_scale;
   float OriginalWidth = OrigInputSize.x;
   vec3 signal = vec3(0.0);
   float phase = (ntsc_phase < 1.5) ? ((OriginalWidth > 300.0) ? 2.0 : 3.0) : ((ntsc_phase > 2.5) ? 3.0 : 2.0);

   float chroma_scale_eff = phase > 2.5 ? min(chroma_scale, 2.2) : chroma_scale/2.0;
   vec2 one_x = (SourceSize.z / res) * vec2(1.0, 1.0 / chroma_scale_eff);


   if(phase < 2.5)
   {
      vec3 sums = fetch_offset(0.0 - 15.0, one_x) + fetch_offset(15.0 - 0.0, one_x);
      signal += sums * vec3(0.00134372867555492, 0.00406084767413046, 0.00406084767413046);
      sums = fetch_offset(1.0 - 15.0, one_x) + fetch_offset(15.0 - 1.0, one_x);
      signal += sums * vec3(0.00294231678339247, 0.00578573638571078, 0.00578573638571078);
      sums = fetch_offset(2.0 - 15.0, one_x) + fetch_offset(15.0 - 2.0, one_x);
      signal += sums * vec3(0.00399617683765551, 0.00804447474387669, 0.00804447474387669);
      sums = fetch_offset(3.0 - 15.0, one_x) + fetch_offset(15.0 - 3.0, one_x);
      signal += sums * vec3(0.00303632635732925, 0.0109152541019797, 0.0109152541019797);
      sums = fetch_offset(4.0 - 15.0, one_x) + fetch_offset(15.0 - 4.0, one_x);
      signal += sums * vec3(-0.00110556727614119, 0.0144533032717188, 0.0144533032717188);
      sums = fetch_offset(5.0 - 15.0, one_x) + fetch_offset(15.0 - 5.0, one_x);
      signal += sums * vec3(-0.00839970341605087, 0.0186765858322351, 0.0186765858322351);
      sums = fetch_offset(6.0 - 15.0, one_x) + fetch_offset(15.0 - 6.0, one_x);
      signal += sums * vec3(-0.0169515379999301, 0.0235518468184291, 0.0235518468184291);
      sums = fetch_offset(7.0 - 15.0, one_x) + fetch_offset(15.0 - 7.0, one_x);
      signal += sums * vec3(-0.0229874881474188, 0.0289834149989225, 0.0289834149989225);
      sums = fetch_offset(8.0 - 15.0, one_x) + fetch_offset(15.0 - 8.0, one_x);
      signal += sums * vec3(-0.0217113019865528, 0.034807373222651, 0.034807373222651);
      sums = fetch_offset(9.0 - 15.0, one_x) + fetch_offset(15.0 - 9.0, one_x);
      signal += sums * vec3(-0.00889151239892142, 0.0407934139180355, 0.0407934139180355);
      sums = fetch_offset(10.0 - 15.0, one_x) + fetch_offset(15.0 - 10.0, one_x);
      signal += sums * vec3(0.0173269874254282, 0.0466558344725586, 0.0466558344725586);
      sums = fetch_offset(11.0 - 15.0, one_x) + fetch_offset(15.0 - 11.0, one_x);
      signal += sums * vec3(0.0550969075027442, 0.0520737649339226, 0.0520737649339226);
      sums = fetch_offset(12.0 - 15.0, one_x) + fetch_offset(15.0 - 12.0, one_x);
      signal += sums * vec3(0.098655909675851, 0.0567190701585739, 0.0567190701585739);
      sums = fetch_offset(13.0 - 15.0, one_x) + fetch_offset(15.0 - 13.0, one_x);
      signal += sums * vec3(0.139487291941771, 0.0602887575746322, 0.0602887575746322);
      sums = fetch_offset(14.0 - 15.0, one_x) + fetch_offset(15.0 - 14.0, one_x);
      signal += sums * vec3(0.168591277052964, 0.0625375226221969, 0.0625375226221969);
      signal += COMPAT_TEXTURE(Source, vTexCoord).xyz *
         vec3(0.17914037794465, 0.0633055985408521, 0.0633055985408521);
   }
   else if(phase > 2.5)
   {
      vec3 sums = fetch_offset(0.0 - 24.0, one_x) + fetch_offset(24.0 - 0.0, one_x);
      signal += sums * vec3(-0.0000120203033684164, -0.000135741056915795, -0.000135741056915795);
      sums = fetch_offset(1.0 - 24.0, one_x) + fetch_offset(24.0 - 1.0, one_x);
      signal += sums * vec3(-0.0000221465589348544, -0.000568115749081878, -0.000568115749081878);
      sums = fetch_offset(2.0 - 24.0, one_x) + fetch_offset(24.0 - 2.0, one_x);
      signal += sums * vec3(-0.0000131553320142694, -0.00130605691082327, -0.00130605691082327);
      sums = fetch_offset(3.0 - 24.0, one_x) + fetch_offset(24.0 - 3.0, one_x);
      signal += sums * vec3(-0.0000120203033684164, -0.00231369942971182, -0.00231369942971182);
      sums = fetch_offset(4.0 - 24.0, one_x) + fetch_offset(24.0 - 4.0, one_x);
      signal += sums * vec3(-0.0000499802614018372, -0.00350569685928248, -0.00350569685928248);
      sums = fetch_offset(5.0 - 24.0, one_x) + fetch_offset(24.0 - 5.0, one_x);
      signal += sums * vec3(-0.000113942875690297, -0.00474731062446688, -0.00474731062446688);
      sums = fetch_offset(6.0 - 24.0, one_x) + fetch_offset(24.0 - 6.0, one_x);
      signal += sums * vec3(-0.000122153082899506, -0.00585980203774502, -0.00585980203774502);
      sums = fetch_offset(7.0 - 24.0, one_x) + fetch_offset(24.0 - 7.0, one_x);
      signal += sums * vec3(-5.61214E-06, -0.00663114046295865, -0.00663114046295865);
      sums = fetch_offset(8.0 - 24.0, one_x) + fetch_offset(24.0 - 8.0, one_x);
      signal += sums * vec3(0.000170520303591422, -0.00683148404964774, -0.00683148404964774);
      sums = fetch_offset(9.0 - 24.0, one_x) + fetch_offset(24.0 - 9.0, one_x);
      signal += sums * vec3(0.000237204986579451, -0.00623234997205773, -0.00623234997205773);
      sums = fetch_offset(10.0 - 24.0, one_x) + fetch_offset(24.0 - 10.0, one_x);
      signal += sums * vec3(0.000169644281482376, -0.00462792764511295, -0.00462792764511295);
      sums = fetch_offset(11.0 - 24.0, one_x) + fetch_offset(24.0 - 11.0, one_x);
      signal += sums * vec3(0.000285695210375719, -0.00185665431957684, -0.00185665431957684);
      sums = fetch_offset(12.0 - 24.0, one_x) + fetch_offset(24.0 - 12.0, one_x);
      signal += sums * vec3(0.000984598849305758, 0.00217899013894782, 0.00217899013894782);
      sums = fetch_offset(13.0 - 24.0, one_x) + fetch_offset(24.0 - 13.0, one_x);
      signal += sums * vec3(0.0020187339488074, 0.00749647783836479, 0.00749647783836479);
      sums = fetch_offset(14.0 - 24.0, one_x) + fetch_offset(24.0 - 14.0, one_x);
      signal += sums * vec3(0.00200232553469184, 0.0140227874371299, 0.0140227874371299);
      sums = fetch_offset(15.0 - 24.0, one_x) + fetch_offset(24.0 - 15.0, one_x);
      signal += sums * vec3(-0.000909904964181485, 0.021590863169257, 0.021590863169257);
      sums = fetch_offset(16.0 - 24.0, one_x) + fetch_offset(24.0 - 16.0, one_x);
      signal += sums * vec3(-0.00704925890919635, 0.0299437436530477, 0.0299437436530477);
      sums = fetch_offset(17.0 - 24.0, one_x) + fetch_offset(24.0 - 17.0, one_x);
      signal += sums * vec3(-0.0132231937269633, 0.0387464461271303, 0.0387464461271303);
      sums = fetch_offset(18.0 - 24.0, one_x) + fetch_offset(24.0 - 18.0, one_x);
      signal += sums * vec3(-0.0126072491817548, 0.0476049759842373, 0.0476049759842373);
      sums = fetch_offset(19.0 - 24.0, one_x) + fetch_offset(24.0 - 19.0, one_x);
      signal += sums * vec3(0.00246092210875218, 0.0560911497485196, 0.0560911497485196);
      sums = fetch_offset(20.0 - 24.0, one_x) + fetch_offset(24.0 - 20.0, one_x);
      signal += sums * vec3(0.0358691302651096, 0.0637713405314321, 0.0637713405314321);
      sums = fetch_offset(21.0 - 24.0, one_x) + fetch_offset(24.0 - 21.0, one_x);
      signal += sums * vec3(0.0840185734607569, 0.0702368383153846, 0.0702368383153846);
      sums = fetch_offset(22.0 - 24.0, one_x) + fetch_offset(24.0 - 22.0, one_x);
      signal += sums * vec3(0.135566921437963, 0.0751333078160781, 0.0751333078160781);
      sums = fetch_offset(23.0 - 24.0, one_x) + fetch_offset(24.0 - 23.0, one_x);
      signal += sums * vec3(0.175265691355518, 0.0781868487834974, 0.0781868487834974);
      signal += COMPAT_TEXTURE(Source, vTexCoord).xyz *
         vec3(0.190181351796957, 0.0792244191487085, 0.0792244191487085);
   }

   vec3 rgb = yiq2rgb(signal);
   FragColor = vec4(rgb, 1.0);
   if(linearize < 0.5) return;
   else FragColor = pow(FragColor, vec4(2.2));
}
#endif
