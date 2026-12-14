// Pulsar — distances in apparent stellar radii, +z toward the observer.
// The clock is deliberately slowed. All passes see the same rotating dipole.
import sk.gpu;
import sk.gpu.fullscreen;
import sk.gpu.sample;
import sk.noise;
import sk.math;
import sk.tone;
import sk.color;

struct Pulsar
{
    float2 size;
    float2 viewport;
    float seconds;
    float spin;
    float phase;
    float tilt;
    float inclination;
    float obliquity;
    float compactness;
    float aperture;
    float beams;
    float pulse;
    float plasma;
    float field;
    float lightCylinder;
    float sweep;
    float particles;
    float wind;
    float nebula;
    float stars;
    float zoom;
    float palette;
    float bloom;
    float exposure;
    uint segments;
    Texture2D<float4> image;
    Texture2D<float4> glow;
    SamplerState bilinear;
};
ParameterBlock<Pulsar> psr;

float sq(float x) { return x*x; }
float noise(float3 p) { return Simplex.at(p); }
float2 turn(float2 p, float angle)
{
    float c = cos(angle), s = sin(angle);
    return float2(c*p.x-s*p.y, s*p.x+c*p.y);
}

float pixel() { return 2.0/(min(psr.size.x,psr.size.y)*psr.zoom); }
float2 planeAt(float2 uv)
{
    return turn((uv-0.5)*psr.size*float2(1,-1)*pixel(),-radians(psr.tilt));
}

struct Basis
{
    float3 axis;    // Spin axis
    float3 pole;    // Magnetic north
    float3 east;
    float3 north;
};

Basis rotatingFrame()
{
    float i = radians(psr.inclination), a = radians(psr.obliquity);
    float phase = psr.spin+radians(psr.phase);
    float3 side = float3(1,0,0);
    float3 meridian = float3(0,-cos(i),sin(i));
    float3 radial = meridian*cos(phase)+side*sin(phase);
    Basis b;
    b.axis = float3(0,sin(i),cos(i));
    b.pole = b.axis*cos(a)+radial*sin(a);
    b.east = side*cos(phase)-meridian*sin(phase);
    b.north = cross(b.east,b.pole);
    return b;
}

// Linear sRGB chromaticities, integrated against the visible CIE colour
// matching functions, normalized to blue. Brightness is in scene units.
// Rayleigh-Jeans F_lambda ~ lambda^-4 and flat F_nu (F_lambda ~ lambda^-2).
static const float3 thermal = float3(0.299,0.438,1.0);
static const float3 continuum = float3(0.629,0.680,1.0);

// Only the background remnant and the wind wisps use false colour.
struct Gas
{
    float3 rim;
    float3 body;
    float3 dust;
};
Gas gasPalette()
{
    Gas c;
    c.rim = float3(0.15,0.48,1.0);
    c.body = float3(0.19,0.09,1.0);
    c.dust = float3(1.0,0.085,0.47);
    if (psr.palette > 0.5 && psr.palette < 1.5)
    {
        c.rim = float3(1.0,0.42,0.15);
        c.body = float3(0.91,0.22,0.11);
        c.dust = float3(0.19,0.22,1.0);
    }
    else if (psr.palette >= 1.5 && psr.palette < 2.5)
    {
        c.rim = float3(0.79,0.85,1.0);
        c.body = float3(0.29,0.39,0.54);
        c.dust = float3(0.91,0.78,0.7);
    }
    else if (psr.palette >= 2.5)
    {
        c.rim = float3(0.69,0.22,1.0);
        c.body = float3(0.71,0.081,0.39);
        c.dust = float3(0.09,0.31,1.0);
    }
    return c;
}

// A potential dipole with a spherical source surface just inside the light
// cylinder. This approximates the opening of the field without solving the
// rotating magnetosphere. In the untwisted frame Psi = F(r) sin^2(theta).
// F(S) = 1, F'(S) = 0, so open lines continue radially without a kink.
float sourceRadius() { return 0.9*psr.lightCylinder; }

float fluxFactor(float r)
{
    float x = min(1.0,r/sourceRadius());
    return (2.0/x+x*x)/3.0;
}

// A delayed magnetic phase, smoothly approaching d(phi)/dr = -1/R_L
// outside the source surface for unit sweep. Invert it to sample the gas.
float lag(float r)
{
    float reach = sourceRadius()-1.0;
    float t = max(0.0,(r-1.0)/reach);
    float phase = t < 1.0 ? t*t*t/3.0 : t-2.0/3.0;
    return psr.sweep*phase*reach/psr.lightCylinder;
}

float3 rotateAbout(float3 p, float3 axis, float angle)
{
    float c = cos(angle);
    return p*c+cross(axis,p)*sin(angle)+axis*dot(axis,p)*(1.0-c);
}

float3 fieldPoint(Basis b, float3 side, float pole, float flux, float r)
{
    float sin2 = saturate(flux/fluxFactor(r));
    float3 dir = side*sqrt(sin2)+pole*b.pole*sqrt(1.0-sin2);
    return r*rotateAbout(dir,b.axis,-lag(r));
}

// Render emission in a layer around the last closed flux surface. Its two
// branches merge into one rippled current sheet beyond the source surface.
// Modulate the emissivity in magnetic coordinates, never the field geometry.
float3 magnetosphere(float2 xy, Basis b)
{
    float r2 = dot(xy,xy);
    const float extent = 14.0;
    if (r2 >= sq(extent)) return 0.0;
    float zMax = sqrt(sq(extent)-r2);
    float zMin = sqrt(saturate(1.0-r2));
    float start = r2 < 1.0 ? 0.0 : -1.0;
    float range = zMax-zMin;
    float nearSlope = min(range,1.7+sqrt(r2));
    float2 sum = 0.0;
    const int steps = 64;
    float dt = (1.0-start)/float(steps);
    for (int j = 0; j < steps; ++j)
    {
        // Cubic quadrature spends more samples near the stellar surface.
        float t = start+(float(j)+0.5)*dt;
        float z = zMin+t*lerp(nearSlope,range,t*t);
        float dz = (nearSlope+3.0*t*t*(range-nearSlope))*dt;
        float r = sqrt(r2+z*z);
        float3 n = float3(xy,z)/r;
        float angle = lag(r);
        float3 pole = rotateAbout(b.pole,b.axis,-angle);
        float cosTheta = dot(n,pole);
        float x = min(1.0,r/sourceRadius());
        // sqrt(1 - 1/F) factored to stay well behaved at the cusp.
        float f = 2.0+x*x*x;
        float edge = (1.0-x)*sqrt((2.0+x)/f);
        float d = abs(cosTheta)-edge;

        // A ray can cross the whole sheet in one step. Convolve its Gaussian
        // profile with the variance of the step along the normal, conserving
        // column brightness. This also handles the two sides of the cusp.
        float dLag = psr.sweep*sq(saturate((r-1.0)/(sourceRadius()-1.0)))/psr.lightCylinder;
        float dc = (pole.z-n.z*cosTheta)/r-n.z*dLag*dot(n,cross(b.axis,pole));
        float dEdge = x < 1.0 ? -3.0*(1.0+x+x*x)/(sourceRadius()*f*sqrt(f*(2.0+x))) : 0.0;
        float stepWidth = dz*(sign(cosTheta)*dc-n.z*dEdge);
        float width = 0.017+0.026*x;
        float sigma = sqrt(sq(width)+sq(stepWidth)/6.0);
        if (abs(d) > 4.5*sigma+0.07) continue;

        float3 q = rotateAbout(n,b.axis,angle);
        float2 az = float2(dot(q,b.north),dot(q,b.east))*rsqrt(max(1e-5,1.0-sq(cosTheta)));
        float3 uv = float3(az*5.2,0.61*r-psr.seconds*0.68);
        float fold = noise(uv);
        float fine = noise(uv*3.4+0.54*fold);
        float tuft = noise(uv*10.0+fine*0.6);
        float density = sq(max(0.0,0.65+0.65*fold+0.48*fine+0.35*tuft));
        float core = width/sigma*exp(-sq(d/sigma));
        float sheath = exp(-sq(d/(width*3.1)));
        float boost = 1.0/sq(1.0-0.39*n.z);
        float fades = 1.0-smoothstep(8.0,extent,r);
        float light = boost*fades*dz/(r*r);
        sum += light*float2(density*core, (0.32+0.68*density)*sheath);
    }
    return psr.plasma*(1.24*continuum*sum.x+0.16*thermal*sum.y);
}

// A moving, corrugated belt of synchrotron emission in the spin equator.
// Each ray spans only the part of the wind visible in front of the disk.
float3 windLight(float2 xy, Basis b, Gas c)
{
    float r2 = dot(xy,xy);
    float hi = sqrt(max(0.0,sq(sourceRadius()+7.4)-r2));
    float lo = r2 < 1.0 ? sqrt(1.0-r2) : -hi;
    if (hi <= lo) return 0.0;
    float time = psr.seconds;
    float2 intensity = 0.0;
    if (abs(b.axis.z) > 0.25)
    {
        float mid = -xy.y*b.axis.y/b.axis.z;
        float range = (2.1+0.16*sourceRadius())/abs(b.axis.z);
        lo = max(lo,mid-range);
        hi = min(hi,mid+range);
        if (hi <= lo) return 0.0;
    }
    const int steps = 36;
    float dz = (hi-lo)/float(steps);
    for (int j = 0; j < steps; ++j)
    {
        float3 p = float3(xy,lo+(float(j)+0.5)*dz);
        float h = dot(p,b.axis);
        float3 radial = p-h*b.axis;
        float r = length(radial);
        if (r < sourceRadius() || abs(h) > 0.44*r) continue;
        float3 dir = radial/r;
        float offset = r-0.52*time;
        float cloud = noise(3.1*dir+0.53*offset);
        float fold = noise(6.7*dir+offset*1.52+cloud);
        float wave = (offset+0.24*cloud+0.084*fold)*5.7;
        float plane = h/r+0.053*cloud+0.024*fold;
        float centre = exp(-sq(plane*10.0));
        float strands = exp(-sq(plane*21.0))*sq(sq(0.5+0.5*cos(wave)));
        float dust = noise(12.0*dir+float3(h*2.7,offset*2.6,fold));
        float density = sq(max(0.0,0.61+cloud*0.73+fold*0.48+dust*0.51));
        float rim = smoothstep(sourceRadius(),sourceRadius()+1.15,r)*(1.0-smoothstep(sourceRadius()+3.2,sourceRadius()+6.4,r));
        float boost = 1.0/sq(1.0-0.42*dir.z);
        float light = density*rim*boost*dz/(1.0+0.14*r*r);
        intensity += light*float2(0.044*centre+0.16*strands,0.021*exp(-sq(plane*5.5)));
    }
    return psr.wind*(intensity.x*lerp(c.body,c.rim,0.28)+intensity.y*c.dust);
}

float3 clouds(float2 xy, Gas c)
{
    float3 p = float3(xy*0.22,1.45);
    float f = noise(p);
    float g = noise(p*1.83+f*0.63+5.0);
    float3 q = p+float3(f,g,0.0)*0.28;
    float ridges = noise(q*3.1)+0.55*noise(q*6.8)+0.32*noise(q*14.3)+0.23*noise(q*32.0)+0.15*noise(q*64.0);
    float sheet = sq(max(0.0,0.51+0.84*f+0.47*g));
    float blue = sq(max(0.0,0.55+0.56*ridges));
    float red = exp(-abs(g+0.33*ridges)*4.7);
    return psr.nebula*sheet*(0.012*blue*c.body+0.0074*red*c.dust);
}

[SkShader("vertex")]
FullscreenVarying screen(uint id : SV_VertexID) { return fullscreenVertex(id); }

[SkShader("fragment")]
float4 environment(FullscreenVarying v) : SV_Target
{
    float2 xy = planeAt(v.uv);
    Gas c = gasPalette();
    Basis b = rotatingFrame();
    float3 gas = 0.0;
    if (psr.plasma > 0.0) gas = magnetosphere(xy,b);
    if (psr.wind > 0.0) gas += windLight(xy,b,c);
    if (psr.nebula > 0.0) gas += clouds(xy,c)*smoothstep(0.99,1.03,length(xy));
    return float4(gas,0.0);
}

float3 starLayer(float2 p, float size, float seed)
{
    float2 cell = p/size;
    float3 rnd = hash3(floor(cell)+seed);
    float2 v = size*(frac(cell)-0.07-0.86*rnd.xy);
    float power = pow(rnd.z,11.0);
    float r2 = dot(v,v);
    float core = exp(-r2/(0.27+0.71*power));
    float haze = exp(-r2*0.12);
    float3 color = lerp(float3(0.32,0.47,1.0),float3(1.0,0.69,0.47),rnd.y);
    return color*power*(core+0.058*haze);
}

// Clip a camera ray to az + b >= 0. Intersect the two axial planes
// and two flanks of the cone before sampling its circular cross-section.
void clipRay(inout float2 span, float a, float b)
{
    if (abs(a) < 1e-6) { if (b < 0.0) span.y = span.x; }
    else if (a > 0.0) span.x = max(span.x,-b/a);
    else span.y = min(span.y,-b/a);
}

float3 lighthouse(float2 xy, float zMin, Basis b, float signPole)
{
    float3 m = b.pole*signPole;
    float k = tan(radians(psr.aperture));
    float s = length(m.xy);
    float u = s > 1e-6 ? dot(xy,m.xy)/s : xy.x;
    float v = s > 1e-6 ? dot(xy,float2(-m.y,m.x))/s : xy.y;
    float2 span = float2(zMin,24.0);
    clipRay(span, m.z, u*s-0.94);
    clipRay(span,-m.z, 22.0-u*s);
    // Radius of the emission cone at axial height h is 0.135 + k*(h-1).
    float margin = 1.32*(0.135-k+k*u*s);
    clipRay(span, 1.32*k*m.z-s, margin+u*m.z);
    clipRay(span, 1.32*k*m.z+s, margin-u*m.z);
    float hMax = u*s+max(span.x*m.z,span.y*m.z);
    if (span.y <= span.x || abs(v) > 1.32*(0.135+k*(hMax-1.0))) return 0.0;

    const int steps = 26;
    // Near alignment, most of the radiance comes from the cap end of a
    // long ray. Bias quadrature toward it, reversing the far-side cone.
    float bias = 0.92*(1.0-smoothstep(0.06,0.66,s));
    float2 flux = 0.0;
    for (int j = 0; j < steps; ++j)
    {
        float fraction = (float(j)+0.5)/float(steps);
        float dz = (span.y-span.x)*(1.0+bias*(2.0*fraction-1.0))/float(steps);
        float along = lerp(fraction,fraction*fraction,bias);
        float3 p = float3(xy,lerp(span.x,span.y,m.z < 0.0 ? 1.0-along : along));
        float d = dot(p,m)-1.0;
        float radius = 0.135+k*d;
        float2 crossSection = float2(dot(p,b.east),dot(p,b.north))/radius;
        float r = length(crossSection);
        if (r > 1.32) continue;
        float3 q = float3(turn(crossSection,signPole*0.16*d),0.076*d-0.42*psr.seconds+signPole*7.0);
        float streak = noise(q*4.9);
        float detail = noise(q*13.8+0.46*streak);
        float cloud = sq(max(0.0,0.71+0.78*streak+0.52*detail));
        float edge = exp(-sq((r-0.78+0.091*streak)*8.7));
        float knot = 0.6+0.4*sq(sin(1.7*d-psr.seconds*5.2+0.4*streak));
        float spine = exp(-sq(10.5*r+0.24*detail));
        float energy = dz*(1.0-smoothstep(14.0,21.0,d))*smoothstep(-0.06,0.11,d)/sq(1.0+0.39*d);
        energy *= (0.25+0.75*s)*(1.0-smoothstep(0.94,1.32,r));
        flux.x += energy*((1.02*edge+8.1*exp(-sq(3.21*r)))*cloud+0.37*exp(-sq(1.25*r)));
        flux.y += energy*spine*(13.0+29.0*cloud)*knot;
    }
    return psr.beams*(flux.x*thermal+flux.y*continuum);
}

// Beloborodov's Schwarzschild cosine approximation, inverted to map an
// apparent disk position to the emitting surface (astro-ph/0201117).
float3 surface(float2 xy, float mu, Basis b)
{
    float u = psr.compactness;
    float cosine = clamp((mu-u)/(1.0-u),-1.0,1.0);
    float3 n = float3(xy*sqrt(max(0.0,1.0-cosine*cosine)/max(1e-8,dot(xy,xy))),cosine);
    float pole2 = saturate(sq(dot(n,b.pole)));

    // Greenstein-Hartke style temperature law. The local inclination follows
    // Br and Btheta of the same potential dipole used by the flux surfaces.
    float inv = 1.0/sourceRadius();
    float q = inv*inv*inv;
    float br2 = sq(2.0+q)*pole2;
    float bt2 = sq(1.0-q)*(1.0-pole2);
    float temp = pow(lerp(0.15,1.0,br2/(br2+bt2)),0.25);
    // Small temperature variations co-rotate with the crust.
    float3 p = float3(dot(n,b.east),dot(n,b.north),dot(n,b.pole));
    float patch = noise(p*4.6);
    float grain = noise(p*13.0+patch*0.8);
    float fine = noise(p*46.0+grain*0.78);
    temp *= 1.0+0.091*patch+0.067*grain+0.052*fine;
    // First-order rotational Doppler shift in the Rayleigh-Jeans limit.
    float doppler = 1.0+cross(b.axis,n).z/psr.lightCylinder;
    // In the optical Rayleigh-Jeans tail, specific intensity scales with T.
    // Concentrate additional heating inside the two open polar footprints.
    float cap = (1.0-pole2)*fluxFactor(1.0);
    float hot = 2.2*exp(-cap*2.7)+11.0*exp(-cap*25.0);
    return thermal*(2.34*temp+hot)*(0.24+0.80*mu)*doppler;
}

[SkShader("fragment")]
float4 pulsar(FullscreenVarying v) : SV_Target
{
    Basis b = rotatingFrame();
    float2 xy = planeAt(v.uv);
    float r = length(xy);
    float px = pixel();
    float mu = sqrt(saturate(1.0-r*r));
    float disk = 1.0-smoothstep(1.0-px*0.6,1.0+px*0.6,r);
    float3 light = float3(0.00042,0.00065,0.0019);
    if (disk < 1.0 && psr.stars > 0.0)
    {
        float2 at = v.uv*psr.viewport;
        light += psr.stars*(0.16*starLayer(at,12.2,12.41)+0.93*starLayer(at,34.8,74.28));
    }
    if (disk > 0.0) light = lerp(light,surface(xy,mu,b),disk);
    if (psr.plasma > 0.0 || psr.wind > 0.0 || psr.nebula > 0.0)
        light += psr.image.SampleLevel(psr.bilinear,v.uv,0.0).rgb;
    float h = max(0.0,r-1.0);
    light += (1.0-disk)*thermal*(0.26*exp(-h*18.0)+0.095*exp(-h*3.1));
    if (psr.beams > 0.0)
    {
        float zMin = r < 1.0 ? mu : -24.0;
        light += lighthouse(xy,zMin,b,1.0)+lighthouse(xy,zMin,b,-1.0);
    }
    if (psr.pulse > 0.0 && psr.beams > 0.0)
    {
        // Angular response of both poles. A pulse occurs only on a transit,
        // never from a separate oscillator or a change to the whole exposure.
        float width = sin(radians(psr.aperture));
        float alignment = dot(b.pole.xy,b.pole.xy)/sq(width);
        float pulse = exp(-1.37*alignment)*psr.beams*psr.pulse;
        float2 delta = xy-b.pole.xy*sign(b.pole.z);
        float halo = 2.45*exp(-dot(delta,delta)*0.94)+0.16*exp(-r*0.57);
        float2 ray = delta/max(0.001,length(delta));
        float radial = noise(float3(ray*19.0,r*0.18-psr.seconds*0.57));
        float flare = sq(max(0.0,0.51+0.8*radial))*exp(-r*0.87);
        float streak = exp(-abs(turn(delta,radians(psr.tilt)).y)*28.0-r*0.29);
        light += pulse*continuum*(halo+1.42*streak+0.58*flare);
    }
    return float4(light,1.0);
}

struct Filament
{
    float4 position : SV_Position;
    float3 profile : TEXCOORD0;
    float3 color : TEXCOORD1;
};

Filament segment(uint id, float3 a, float3 b, float width, float3 color)
{
    float px = pixel();
    float3 centre = (a+b)*0.5;
    float2 delta = b.xy-a.xy;
    float len = length(delta);
    float2 tangent = len > 1e-6 ? delta/len : float2(1,0);
    float2 normal = float2(-tangent.y,tangent.x);
    float2 corner = float2(float(id%2u),float(id/2u))*2.0-1.0;
    float sigma = sqrt(width*width+sq(0.55*px));
    float along = sqrt(sq(sigma)+sq(0.66*len));
    float2 p = centre.xy+normal*corner.x*(3.75*sigma)+tangent*corner.y*(2.45*along);
    Filament v;
    v.position = float4(turn(p,radians(psr.tilt))*2.0/(psr.size*px),0,1);
    v.profile = float3(corner.x*3.75,corner.y*2.45,centre.z);
    v.color = color*width/sigma*length(b-a)/(1.772454*along);
    return v;
}

// Diagnostic cut through both magnetic poles. Psi > 1 returns to the
// opposite hemisphere, Psi = 1 touches the sheet, Psi < 1 escapes.
float3 traceLine(Basis b, uint line, float u)
{
    // Choose the magnetic meridian containing a tangent to the sky plane.
    // A fixed stellar longitude would periodically collapse into one stroke.
    float3 tangent = float3(b.pole.y,-b.pole.x,0.0);
    float3 side = dot(tangent,tangent) > 1e-8 ? normalize(tangent) : float3(0,b.pole.z,-b.pole.y);
    if (line%2u != 0u) side = -side;
    if (line < 12u)
    {
        float apex = 1.0+(sourceRadius()-1.0)*pow(float(line/2u+1u)/6.0,1.4);
        float t = 1.0-2.0*u;
        float r = 1.0+(apex-1.0)*(1.0-t*t);
        return fieldPoint(b,side,sign(t),fluxFactor(apex),r);
    }
    float pole = line%4u < 2u ? 1.0 : -1.0;
    float flux = 0.075+0.28*float((line-12u)/4u);
    float r = 1.0+(2.6*sourceRadius()-1.0)*u*u;
    return fieldPoint(b,side,pole,flux,r);
}

[SkShader("vertex")]
Filament fieldVertex(uint id : SV_VertexID, uint instance : SV_InstanceID)
{
    Basis b = rotatingFrame();
    uint line = instance/psr.segments;
    float du = 1.0/float(psr.segments);
    float t = float(instance%psr.segments)*du;
    float3 a = traceLine(b,line,t);
    float3 z = traceLine(b,line,t+du);
    float3 color = line < 12u ? float3(0.14,0.42,0.90) : float3(1.0,0.54,0.19);
    float fade = 1.0-smoothstep(1.7,2.6,length(a)/sourceRadius());
    // The overlay is a projected stroke, so edge-on segments must not flare.
    fade *= length(z.xy-a.xy)/max(1e-6,length(z-a));
    return segment(id,a,z,0.007+0.44*pixel(),psr.field*fade*color);
}

// Outgoing tracers stay on open flux surfaces as they cross the boundary.
[SkShader("vertex")]
Filament streamVertex(uint id : SV_VertexID, uint instance : SV_InstanceID)
{
    Basis b = rotatingFrame();
    float3 rnd = hash3(float(instance)+540.0);
    float3 aux = hash3(float(instance)+6200.0);
    float pole = (instance%2u == 0u ? 1.0 : -1.0);
    float phi = 6.2831853*rnd.y;
    float3 side = b.east*cos(phi)+b.north*sin(phi);
    float flux = 1.0-0.98*sq(rnd.z);
    float d = 13.0*frac(rnd.x+psr.seconds*(0.12+0.13*aux.x));
    float extent = (0.03+0.14*sq(aux.y))*(0.42+0.1*d);
    float3 a = fieldPoint(b,side,pole,flux,1.0+d);
    float3 z = fieldPoint(b,side,pole,flux,1.0+d+extent);
    float light = psr.particles*(0.08+1.23*pow(aux.z,5.0))*(1.0-smoothstep(7.5,13.0,d));
    return segment(id,a,z,0.003+0.007*aux.y,light*continuum/(1.0+0.41*d));
}

// Broken, outward-moving wisps trace a shock in the plane normal to the
// spin axis. They keep that plane when the magnetic poles sweep past it.
float3 wispPoint(Basis b, float3 fan, float3 rnd, float age, float a)
{
    float3 side = float3(1,0,0);
    float3 dir = side*cos(a)+cross(side,b.axis)*sin(a);
    float radius = sourceRadius()+0.6+age*5.7;
    float3 q = dir*2.7+float3(fan.x*5.1,rnd.y*0.14,age*3.1);
    float ripple = noise(q)+0.41*noise(2.26*q)+0.17*noise(5.5*q);
    float r = radius+0.20*ripple+0.31*(rnd.x-0.5);
    float h = (0.58*fan.z-0.29)+0.14*noise(q+8.41)+0.21*(rnd.y-0.5);
    return r*dir+h*b.axis;
}

[SkShader("vertex")]
Filament wispVertex(uint id : SV_VertexID, uint instance : SV_InstanceID)
{
    Basis b = rotatingFrame();
    Gas c = gasPalette();
    uint line = instance/psr.segments;
    float3 fan = hash3(float(line/9u)+816.5);
    float3 rnd = hash3(float(line)+137.41);
    float age = frac(fan.y+psr.seconds*0.088);
    float d = (1.36+1.37*fan.z)/float(psr.segments);
    float u = (float(instance%psr.segments)+0.5)/float(psr.segments);
    float a = 6.2831853*fan.x+(u-0.5)*d*float(psr.segments)+age*0.45+0.3*rnd.y;
    float3 start = wispPoint(b,fan,rnd,age,a-d*0.5);
    float3 end = wispPoint(b,fan,rnd,age,a+d*0.5);
    float fold = noise(float3(12.0*u,fan.z*3.8,age*4.3+rnd.x*0.27));
    float fade = smoothstep(0.0,0.18,age)*(1.0-smoothstep(0.5,1.0,age));
    float boost = 1.0/sq(1.0-0.41*normalize(start).z);
    float tufts = noise(27.5*normalize(start)+float3(14.0*age,rnd.y,fan.x));
    float power = sq(max(0.0,0.41+0.92*fold+0.39*tufts))*sq(4.0*u*(1.0-u));
    float3 color = lerp(c.rim,c.dust,fan.z);
    float width = 0.007+0.052*sq(rnd.z);
    float gain = 0.073*psr.wind*fade*boost*power;
    return segment(id,start,end,width,color*gain);
}

[SkShader("fragment")]
float4 filament(Filament v) : SV_Target
{
    float2 xy = planeAt(v.position.xy/psr.size);
    float depth = dot(xy,xy)+sq(max(0.0,v.profile.z))-1.0;
    float show = smoothstep(-pixel(),pixel(),depth);
    float core = exp(-dot(v.profile.xy,v.profile.xy));
    float soft = exp(-sq(v.profile.x)*0.18-sq(v.profile.y));
    return float4(v.color*(core+0.12*soft)*show,0);
}

[SkShader("fragment")]
float4 highlights(FullscreenVarying v) : SV_Target
{
    TextureSource src = TextureSource(psr.image,psr.bilinear);
    float3 light = downsample13Karis(src,v.uv*src.size).rgb;
    return float4(softThreshold(light,0.53,0.41),0.0);
}

[SkShader("fragment")]
float4 reduceLight(FullscreenVarying v) : SV_Target
{
    TextureSource src = TextureSource(psr.image,psr.bilinear);
    return downsample13(src,v.uv*src.size);
}

[SkShader("fragment")]
float4 spread(FullscreenVarying v) : SV_Target
{
    TextureSource src = TextureSource(psr.image,psr.bilinear);
    return upsampleTent(src,v.uv*src.size,1.25)*0.87;
}

[SkShader("fragment")]
float4 display(FullscreenVarying v) : SV_Target
{
    float3 light = psr.image.SampleLevel(psr.bilinear,v.uv,0.0).rgb;
    float3 halo = psr.glow.SampleLevel(psr.bilinear,v.uv,0.0).rgb;
    float3 hdr = (light+halo*0.21*psr.bloom)*psr.exposure;
    float3 film = 1.0-exp(-hdr);
    return float4(saturate(dither(Srgb.encode(saturate(film)),v.position.xy)),1.0);
}
