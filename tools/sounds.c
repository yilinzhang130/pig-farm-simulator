/* Makes every sound in the game from scratch, so there is nothing to license.
   Pig calls are built like real ones: pulses from the voice box, shaped by the throat and snout.
   cc -O2 -o sounds sounds.c -lm && ./sounds <folder>   writes 16-bit files at 44.1 kHz; bake_sound.gd turns them into game files. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define SR 44100
#define TAU 6.283185307179586
static unsigned long long S = 88172645463325252ULL;
static double u01(void){ S ^= S << 13; S ^= S >> 7; S ^= S << 17; return (S >> 11) / 9007199254740992.0; }
static double nz(void){ return u01() * 2 - 1; }
static double rr(double a, double b){ return a + (b - a) * u01(); }
static double cl(double x, double a, double b){ return x < a ? a : x > b ? b : x; }
static double sm(double a, double b, double x){ x = cl((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); }
static float *mk(double secs, int *n){ *n = (int)(secs * SR); return calloc(*n + 1, sizeof(float)); }
/* two-pole resonator with unit gain at its peak */
typedef struct { double a, b, c, y1, y2; } Res;
static void rs(Res *r, double f, double bw){ double R = exp(-M_PI * bw / SR); r->c = -R * R; r->b = 2 * R * cos(TAU * f / SR); r->a = (1 - R * R) * sin(TAU * f / SR); }
static double rt(Res *r, double x){ double y = r->a * x + r->b * r->y1 + r->c * r->y2; r->y2 = r->y1; r->y1 = y; return y; }
typedef struct { double z; } LP; static double lp(LP *l, double x, double f){ double k = 1 - exp(-TAU * f / SR); l->z += (x - l->z) * k; return l->z; }
static double hp(LP *l, double x, double f){ return x - lp(l, x, f); }
static void room(float *v, int n, double wet, double len, double damp){       /* a small, soft echo */
	static const int D[6] = {1187, 1423, 1693, 1999, 2389, 2801}; float *o = calloc(n, sizeof(float));
	for (int k = 0; k < 6; k++){ int d = D[k]; float *b = calloc(d, sizeof(float)); LP l = {0}; double g = pow(0.001, d / (len * SR)); for (int i = 0; i < n; i++){ double y = b[i % d]; b[i % d] = v[i] + lp(&l, y, damp) * g; o[i] += y / 6; } free(b); }
	for (int k = 0; k < 2; k++){ int d = k ? 113 : 341; float *b = calloc(d, sizeof(float)); for (int i = 0; i < n; i++){ double y = b[i % d], x = o[i]; b[i % d] = x + y * 0.6; o[i] = y - x * 0.6; } free(b); }
	for (int i = 0; i < n; i++) v[i] = v[i] * (1 - wet * 0.4) + o[i] * wet; free(o);
}
static const char *dir;
static void out(const char *name, float *v, int n, double peak, int loop){
	double m = 1e-9, dc = 0; for (int i = 0; i < n; i++) dc += v[i]; dc /= n;
	for (int i = 0; i < n; i++){ v[i] -= dc; if (!loop){ v[i] *= sm(0, 0.002 * SR, i) * sm(0, 0.012 * SR, n - 1 - i); } if (fabs(v[i]) > m) m = fabs(v[i]); }
	char p[600]; snprintf(p, 600, "%s/%s.wav", dir, name); FILE *f = fopen(p, "wb"); int by = n * 2, x; short h;
	fwrite("RIFF", 1, 4, f); x = 36 + by; fwrite(&x, 4, 1, f); fwrite("WAVEfmt ", 1, 8, f); x = 16; fwrite(&x, 4, 1, f); h = 1; fwrite(&h, 2, 1, f); fwrite(&h, 2, 1, f); x = SR; fwrite(&x, 4, 1, f); x = SR * 2; fwrite(&x, 4, 1, f); h = 2; fwrite(&h, 2, 1, f); h = 16; fwrite(&h, 2, 1, f); fwrite("data", 1, 4, f); fwrite(&by, 4, 1, f);
	for (int i = 0; i < n; i++){ h = (short)(v[i] / m * peak * 32700); fwrite(&h, 2, 1, f); } fclose(f); free(v);
}
/* ---------------------------------------------------------------- animals */
typedef struct { double t0, len, f0, f1, f2, amp, jit, shim, noise, dbl, open; double F[5], B[5], A[5], G[5]; } Call;   /* pitch goes f0 > f1 > f2, G: where each resonance ends up */
static void voice(float *v, int n, Call c){
	int a = (int)(c.t0 * SR), m = (int)(c.len * SR); LP h1 = {0}, h2 = {0}; double cut = c.f1 < 130 ? 260 : 300; Res r[5] = {{0}}; double ph = 0, per = 1, am = 1, vib = rr(0, 6); LP air = {0}, tilt = {0}, e = {0}; int cyc = 0; double drift = 0;
	for (int i = 0; i < m && a + i < n; i++){
		double t = (double)i / m, f = t < 0.35 ? c.f0 + (c.f1 - c.f0) * sm(0, 0.35, t) : c.f1 + (c.f2 - c.f1) * sm(0.35, 1, t);
		drift += (nz() * (c.f1 > 700 ? 1.6 : 0.5) - drift) * 0.0018; ph += f * per * (1 + drift + 0.012 * sin(vib + TAU * 7.5 * i / SR)) / SR;
		if (ph >= 1){ ph -= 1; cyc++; per = 1 + nz() * c.jit; am = 1 + nz() * c.shim - (cyc % 2 ? c.dbl : 0); }
		double o = c.open, g = ph < o * 0.66 ? 0.5 * (1 - cos(M_PI * ph / (o * 0.66))) : ph < o ? cos(M_PI / 2 * (ph - o * 0.66) / (o * 0.34)) : 0;       /* the voice box opens slowly and snaps shut */
		static double last; double d = (g - last) * SR / (f * 6.0); last = g;
		double x = d * am * (1 - c.noise) + hp(&air, nz(), 500) * c.noise * (0.25 + g) * 1.3;
		double env = sm(0, 0.10, t) * pow(1 - sm(0.45, 1.0, t), 1.15) * (0.92 + 0.08 * sin(TAU * 23 * t)); double y = 0;
		if (i % 32 == 0) for (int k = 0; k < 5; k++) if (c.F[k] > 0) rs(&r[k], c.F[k] + (c.G[k] - c.F[k]) * sm(0.05, 0.75, t), c.B[k]);
		for (int k = 0; k < 5; k++) if (c.F[k] > 0) y += rt(&r[k], x) * c.A[k] * (k % 2 ? -1 : 1);
		y = hp(&h2, hp(&h1, y, cut), cut) * 1.7; y = lp(&tilt, y, 6500); (void)e;        /* sound leaves a snout thin: the lowest notes stay inside */ v[a + i] += tanh(y * 1.6) * env * c.amp;
	}
}
static Call grunt(double t0, double len, double f, double size){       /* size 1: a finished pig. The bigger the pig, the lower every resonance */
	Call c = {t0, len, f * 1.12, f, f * 0.78, 1, 0.10, 0.30, 0.42, 0.22, 0.62, {330, 760, 1380, 2250, 3300}, {110, 190, 260, 380, 600}, {1.0, 0.85, 0.42, 0.20, 0.08}, {300, 840, 1500, 2300, 3300}};
	for (int k = 0; k < 5; k++){ c.F[k] /= size; c.G[k] /= size; } return c;
}
static void snort(float *v, int n, double t0, double len, double amp){ Res a = {0}, b = {0}; int s = (int)(t0 * SR), m = (int)(len * SR); rs(&a, 620, 420); rs(&b, 1750, 900); double fl = 0; for (int i = 0; i < m && s + i < n; i++){ double t = (double)i / m; fl += (nz() - fl) * 0.006; double x = nz() * (0.6 + 3.5 * fabs(fl)); v[s + i] += (rt(&a, x) + 0.6 * rt(&b, x)) * amp * sm(0, 0.18, t) * (1 - sm(0.35, 1, t)); } }
static void animals(void){
	char nm[40]; int n;
	for (int k = 0; k < 8; k++){
		float *v = mk(k < 4 ? 0.55 : 0.95, &n); double f = rr(62, 88);
		if (k < 4){ snort(v, n, 0.01, 0.10, 0.5); voice(v, n, grunt(0.03, rr(0.20, 0.34), f, rr(0.95, 1.08))); }
		else { double t = 0.02; int m = k % 2 ? 3 : 2; for (int i = 0; i < m; i++){ double l = rr(0.13, 0.22); Call c = grunt(t, l, f * rr(0.95, 1.12), 1.0); c.amp = rr(0.7, 1); if (i == m - 1){ c.G[1] *= 1.35; c.G[2] *= 1.2; c.f2 = c.f1 * 1.2; } voice(v, n, c); t += l + rr(0.05, 0.10); } }
		room(v, n, 0.10, 0.35, 2600); snprintf(nm, 40, "grunt%d", k); out(nm, v, n, 0.80, 0);
	}
	for (int k = 0; k < 4; k++){       /* a mother calling her litter to drink: short, soft and even, about 0.2 s each */
		float *v = mk(1.9, &n); double t = 0.02, f = rr(58, 70); while (t < 1.6){ Call c = grunt(t, rr(0.15, 0.20), f * rr(0.96, 1.05), 1.12); c.noise = 0.5; c.amp = rr(0.6, 0.85); voice(v, n, c); t += rr(0.33, 0.40); } room(v, n, 0.12, 0.4, 2200); snprintf(nm, 40, "nurse%d", k); out(nm, v, n, 0.55, 0);
	}
	for (int k = 0; k < 6; k++){       /* piglets: little grunts for company, squeaks when picked up */
		float *v = mk(0.45, &n); double t = 0.01; for (int i = 0; i < 1 + k % 3; i++){ double l = rr(0.07, 0.13), f = k < 3 ? rr(150, 230) : rr(420, 620); Call c = {t, l, f * 0.85, f * (k < 3 ? 1.1 : 1.45), f * 0.9, rr(0.7, 1), 0.04, 0.15, 0.22, 0.08, 0.6, {700, 1650, 2900, 4300, 0}, {200, 320, 480, 700, 0}, {1, 0.8, 0.35, 0.15, 0}, {820, 1900, 3000, 4300, 0}}; voice(v, n, c); t += l + rr(0.03, 0.07); } room(v, n, 0.10, 0.3, 4000); snprintf(nm, 40, "baby%d", k); out(nm, v, n, 0.60, 0);
	}
	for (int k = 0; k < 5; k++){       /* squeals: over 1000 Hz, rough in the middle where the voice breaks */
		double l = k < 3 ? rr(0.28, 0.45) : rr(0.6, 0.85); float *v = mk(l + 0.25, &n); double f = rr(620, 900);
		Call c = {0.01, l, f * 0.72, f * rr(1.25, 1.5), f * 0.8, 1, 0.03, 0.22, 0.20, 0.30, 0.55, {1150, 2150, 3300, 4900, 0}, {260, 380, 560, 900, 0}, {0.9, 1.0, 0.55, 0.22, 0}, {1350, 2500, 3400, 4900, 0}}; voice(v, n, c); room(v, n, 0.13, 0.4, 4500); snprintf(nm, 40, "squeal%d", k); out(nm, v, n, 0.62, 0);
	}
	for (int k = 0; k < 3; k++){       /* a dry cough: one or two hard puffs */
		float *v = mk(0.75, &n); double t = 0.01; for (int i = 0; i < 2 + k % 2; i++){ Res a = {0}, b = {0}; rs(&a, rr(420, 520), 260); rs(&b, rr(1300, 1700), 700); int s = (int)(t * SR), m = (int)(0.15 * SR); for (int j = 0; j < m && s + j < n; j++){ double q = (double)j / SR, x = nz(); v[s + j] += (rt(&a, x) * 1.2 + rt(&b, x) * 0.8) * (exp(-q * 45) + 0.25 * sm(0.03, 0.05, q) * exp(-(q - 0.05) * 26)); } Call c = grunt(t + 0.02, 0.10, 95, 1.0); c.amp = 0.5; c.noise = 0.7; voice(v, n, c); t += rr(0.19, 0.26); } room(v, n, 0.12, 0.35, 3000); snprintf(nm, 40, "cough%d", k); out(nm, v, n, 0.6, 0);
	}
	for (int k = 0; k < 3; k++){       /* eating: wet smacks and crunching grain */
		float *v = mk(1.3, &n); double t = 0.02; while (t < 1.1){ Res a = {0}, b = {0}, d = {0}; rs(&a, rr(380, 520), 160); rs(&b, rr(1500, 2300), 500); rs(&d, rr(3200, 4600), 900); int s = (int)(t * SR), m = (int)(0.13 * SR); double am = rr(0.6, 1); for (int j = 0; j < m && s + j < n; j++){ double q = (double)j / SR, sn = u01() < 0.012 ? nz() * 14 : 0; v[s + j] += am * ((rt(&a, nz()) * 0.9 + rt(&b, nz()) * 0.5) * exp(-q * 60) * 1.6 + rt(&d, sn) * exp(-q * 22) * 0.035 + rt(&b, sn) * 0.10); } t += rr(0.17, 0.24); } room(v, n, 0.08, 0.3, 3000); snprintf(nm, 40, "munch%d", k); out(nm, v, n, 0.40, 0);
	}
}
static void bird_note(float *v, int n, double t0, double len, double a, double b, double c, double amp, double har){ int s = (int)(t0 * SR), m = (int)(len * SR); double ph = 0; for (int i = 0; i < m && s + i < n; i++){ double t = (double)i / m, f = t < 0.5 ? a + (b - a) * sm(0, 0.5, t) : b + (c - b) * sm(0.5, 1, t); ph += f / SR; v[s + i] += (sin(TAU * ph) + har * sin(2 * TAU * ph)) * pow(sin(M_PI * pow(t, 0.7)), 1.4) * amp; } }
static void birds(void){
	int n; char nm[40];
	for (int k = 0; k < 3; k++){ float *v = mk(1.4, &n); double t = 0.02; for (int i = 0; i < 3 + k; i++){ double b = rr(4300, 5400); bird_note(v, n, t, rr(0.05, 0.08), b * 0.72, b, b * 0.68, rr(0.6, 1), 0.10); if (u01() < 0.6) bird_note(v, n, t + 0.06, 0.04, b * 0.9, b * 1.1, b * 0.8, 0.5, 0.05); t += rr(0.13, 0.22); } room(v, n, 0.55, 1.1, 5200); snprintf(nm, 40, "bird%d", k); out(nm, v, n, 0.35, 0); }
	{ float *v = mk(1.9, &n); for (int i = 0; i < 3; i++){ bird_note(v, n, 0.02 + i * 0.36, 0.10, 6100, 6250, 6050, 0.8, 0.02); bird_note(v, n, 0.15 + i * 0.36, 0.15, 4500, 4420, 4380, 1, 0.04); } room(v, n, 0.55, 1.2, 5200); out("bird3", v, n, 0.30, 0); }
	{ float *v = mk(2.4, &n); double t = 0.02; for (int i = 0; i < 11; i++){ double a = rr(2100, 3600); bird_note(v, n, t, rr(0.06, 0.16), a, a * rr(0.75, 1.4), a * rr(0.8, 1.2), rr(0.5, 1), 0.06); t += rr(0.09, 0.2); } room(v, n, 0.6, 1.3, 4600); out("bird4", v, n, 0.32, 0); }
	{ float *v = mk(3.2, &n); for (int i = 0; i < 2; i++){ bird_note(v, n, 0.05 + i * 1.25, 0.20, 680, 672, 662, 1, 0.10); bird_note(v, n, 0.38 + i * 1.25, 0.32, 548, 542, 535, 0.9, 0.08); } room(v, n, 0.7, 1.6, 2600); out("bird5", v, n, 0.34, 0); }
	{ float *v = mk(3.4, &n); Res a = {0}, b = {0}; rs(&a, 5200, 500); rs(&b, 7300, 900); for (int i = 0; i < n; i++){ double t = (double)i / SR, e = sm(0, 0.9, t) * (1 - sm(2.4, 3.3, t)), w = pow(0.5 + 0.5 * sin(TAU * 118 * t), 4) * (0.7 + 0.3 * sin(TAU * 5.3 * t)); double x = nz() * w; v[i] = (rt(&a, x) + 0.5 * rt(&b, x)) * e; } room(v, n, 0.5, 0.9, 6000); out("cicada", v, n, 0.22, 0); }
}
/* ---------------------------------------------------------------- things */
static void ring(float *v, int n, double t0, double f, double tau, double amp){ int s = (int)(t0 * SR); double p = rr(0, 0.4); for (int i = s; i < n; i++){ double t = (double)(i - s) / SR; if (t > tau * 9) break; v[i] += sin(p + TAU * f * t) * exp(-t / tau) * amp * sm(0, 0.0008, t); } }
static void tick(float *v, int n, double t0, double len, double f, double bw, double amp){ Res r = {0}; rs(&r, f, bw); int s = (int)(t0 * SR); for (int i = s; i < n && i < s + (int)(len * 8 * SR); i++) v[i] += rt(&r, nz()) * exp(-(double)(i - s) / SR / len) * amp; }
static void knock(float *v, int n, double t, double f, double amp){ ring(v, n, t, f, 0.045, amp); ring(v, n, t, f * 1.83, 0.028, amp * 0.6); ring(v, n, t, f * 2.9, 0.016, amp * 0.4); ring(v, n, t, f * 4.6, 0.009, amp * 0.25); tick(v, n, t, 0.004, 2400, 2600, amp * 1.4); }
static void bar(float *v, int n, double t, double f, double amp){ ring(v, n, t, f, 0.30, amp); ring(v, n, t, f * 3.93, 0.075, amp * 0.22); ring(v, n, t, f * 9.6, 0.02, amp * 0.07); tick(v, n, t, 0.003, 1500, 1800, amp * 0.35); }      /* a wooden bar, like a marimba */
static void clank(float *v, int n, double t, double f, double amp){ static const double R[6] = {1, 2.32, 4.25, 6.63, 9.38, 12.2}; for (int k = 0; k < 6; k++) ring(v, n, t, f * R[k] * rr(0.985, 1.015), 0.24 / (1 + k * 0.8), amp / (1 + k * 0.7)); tick(v, n, t, 0.003, 4200, 4000, amp); }
static void things(void){
	int n; float *v;
	v = mk(0.09, &n); ring(v, n, 0.001, 1180, 0.007, 0.8); ring(v, n, 0.001, 2650, 0.004, 0.35); ring(v, n, 0.001, 210, 0.012, 0.5); tick(v, n, 0.001, 0.0015, 3000, 3000, 0.8); out("click", v, n, 0.42, 0);
	v = mk(1.3, &n); bar(v, n, 0.01, 392, 0.8); bar(v, n, 0.12, 523.3, 0.85); bar(v, n, 0.23, 659.3, 0.75); room(v, n, 0.22, 0.8, 3500); out("chime", v, n, 0.50, 0);
	v = mk(0.9, &n); bar(v, n, 0.01, 523.3, 0.7); bar(v, n, 0.11, 440, 0.6); room(v, n, 0.22, 0.7, 3200); out("radio", v, n, 0.36, 0);
	v = mk(0.8, &n); { double T[4] = {0.005, 0.055, 0.115, 0.205}; for (int k = 0; k < 4; k++){ double f = rr(2300, 2900), a = rr(0.35, 0.7) * (k == 3 ? 0.5 : 1); ring(v, n, T[k], f, 0.075, a); ring(v, n, T[k], f * 1.59, 0.055, a * 0.7); ring(v, n, T[k], f * 2.31, 0.035, a * 0.45); ring(v, n, T[k], f * 3.08, 0.02, a * 0.25); tick(v, n, T[k], 0.0012, 6000, 5000, a); } } knock(v, n, 0.26, 150, 0.5); room(v, n, 0.14, 0.4, 4500); out("coin", v, n, 0.36, 0);
	v = mk(0.4, &n); knock(v, n, 0.005, 165, 0.8); knock(v, n, 0.12, 138, 0.8); room(v, n, 0.12, 0.3, 2000); out("no", v, n, 0.50, 0);
	v = mk(1.25, &n); { double T[4] = {0.01, 0.27, 0.51, 0.80}; for (int k = 0; k < 4; k++){ knock(v, n, T[k], rr(205, 240) + k * 14, rr(0.75, 1)); ring(v, n, T[k], rr(1900, 2300), 0.03, 0.18); } } room(v, n, 0.18, 0.45, 3000); out("build", v, n, 0.62, 0);
	v = mk(1.0, &n); { double T[3] = {0.01, 0.30, 0.56}; for (int k = 0; k < 3; k++){ clank(v, n, T[k], rr(430, 470), rr(0.5, 0.7)); knock(v, n, T[k], 180, 0.6); } } room(v, n, 0.16, 0.4, 3600); out("hammer", v, n, 0.52, 0);
	v = mk(1.1, &n); clank(v, n, 0.01, 232, 0.7); clank(v, n, 0.13, 305, 0.4); knock(v, n, 0.01, 120, 0.6); clank(v, n, 0.30, 228, 0.18); room(v, n, 0.2, 0.5, 3200); out("gate", v, n, 0.5, 0);
	v = mk(0.28, &n); { Res a = {0}; for (int i = 0; i < n; i++){ double t = (double)i / n; if (i % 32 == 0) rs(&a, 380 + 900 * t, 420); v[i] = rt(&a, nz()) * pow(sin(M_PI * sqrt(t)), 2); } } out("lift", v, n, 0.30, 0);
	for (int q = 0; q < 2; q++){ v = mk(1.5, &n); Res a[4] = {{0}}, g = {0}; double F[4] = {410, 735, 1160, 1890}; for (int k = 0; k < 4; k++) rs(&a[k], F[k] * rr(0.96, 1.04), 60 + 30 * k); rs(&g, 3600, 3200); LP l = {0}; for (int i = 0; i < n; i++){ double t = (double)i / SR, e = sm(0, 0.16, t) * (1 - sm(0.8, 1.42, t)), x = u01() < 0.05 * e ? nz() * 3 : 0; double y = rt(&g, x) * 1.2; for (int k = 0; k < 4; k++) y += rt(&a[k], x) * 0.10; v[i] = y + lp(&l, nz(), 260) * 0.5 * e; } room(v, n, 0.12, 0.35, 3500); char nm[20]; snprintf(nm, 20, "pour%d", q); out(nm, v, n, 0.42, 0); }
	for (int q = 0; q < 3; q++){ v = mk(0.62, &n); Res a = {0}, b = {0}; double fl = 0, ph = 0; for (int i = 0; i < n; i++){ double t = (double)i / SR, e = sm(0, 0.05, t) * (1 - sm(0.20, 0.32, t)); if (i % 32 == 0){ rs(&a, 1300 + 1500 * t / 0.3, 700); rs(&b, 3900, 1500); } fl += (nz() - fl) * 0.01; ph += (95 + 260 * fl) / SR; double st = 0.45 + 0.55 * pow(1 - fmod(ph + 9, 1), 2); double x = nz() * st * e; v[i] = rt(&a, x) + 0.5 * rt(&b, x); } ring(v, n, 0.02, 1420 + 90 * q, 0.10, 0.03); { Res w = {0}; int s = (int)(0.36 * SR); rs(&w, 260, 180); for (int i = s; i < n; i++){ double t = (double)(i - s) / SR; v[i] += rt(&w, nz()) * exp(-t * 34) * 2.2; } } room(v, n, 0.10, 0.3, 3000); char nm[20]; snprintf(nm, 20, "scoop%d", q); out(nm, v, n, 0.40, 0); }
	v = mk(3.4, &n); { double ph = 0; Res b[6] = {{0}}, c = {0}; double F[6] = {72, 104, 158, 247, 430, 760}, G[6] = {0.6, 0.9, 1, 0.9, 0.6, 0.4}; for (int k = 0; k < 6; k++) rs(&b[k], F[k], 30 + F[k] * 0.22); rs(&c, 1900, 1500); double k1 = 1, cl2 = 0; for (int i = 0; i < n; i++){ double t = (double)i / SR, rpm = 31 - 9 * sm(0.4, 1.7, t), e = sm(0, 0.5, t) * (1 - sm(2.3, 2.8, t)); ph += rpm * (1 + 0.02 * nz()) / SR; double x = 0; if (ph >= 1){ ph -= 1; x = 60 * k1; k1 = rr(0.75, 1.1); cl2 = 1; } cl2 *= 0.9986; double y = 0; for (int k = 0; k < 6; k++) y += rt(&b[k], x + nz() * 0.25) * G[k]; y += rt(&c, nz()) * cl2 * 0.16; v[i] = y * e; } Res h = {0}; rs(&h, 5200, 4200); for (int i = 0; i < n; i++){ double t = (double)i / SR; if (t > 2.45) v[i] += rt(&h, nz()) * 0.5 * sm(2.45, 2.48, t) * exp(-(t - 2.48) * 6.0); } } room(v, n, 0.16, 0.6, 1800); out("lorry", v, n, 0.55, 0);
	v = mk(0.75, &n); for (int k = 0; k < 3; k++){ double t0 = 0.01 + k * 0.21; for (int j = 0; j < 16; j++) tick(v, n, t0 + pow(u01(), 1.6) * 0.11, rr(0.0012, 0.004), rr(1100, 4800), 1500, rr(0.4, 1.3)); knock(v, n, t0, 190, 0.18); } room(v, n, 0.08, 0.3, 3500); out("crunch", v, n, 0.42, 0);
	for (int q = 0; q < 3; q++){ v = mk(1.4, &n); double E[5] = {0.004, 0.06 + 0.02 * q, 0.13, 0.24, 0.39}, A[5] = {1, 0.35, 0.22, 0.12, 0.07}; for (int k = 0; k < 5; k++){ int s = (int)(E[k] * SR); LP l = {0}, l2 = {0}; double cut = k ? 2600 - 420 * k : 9000; for (int i = s; i < n; i++){ double t = (double)(i - s) / SR; if (t > 0.5) break; double x = (t < 0.0006 ? 6 : t < 0.0014 ? -4 : 0) + nz() * (exp(-t * 170) + 0.10 * exp(-t * 22)); v[i] += lp(&l2, lp(&l, x, cut), cut) * A[k]; } } room(v, n, 0.20, 0.9, 2200); char nm[20]; snprintf(nm, 20, "bang%d", q); out(nm, v, n, 0.55, 0); }
	v = mk(6.0, &n); { LP a = {0}, b = {0}, c = {0}, d = {0}; double e = 0, g = 0, cr = 0; for (int i = 0; i < n; i++){ double t = (double)i / SR; if (i % 1500 == 0) g = pow(u01(), 1.5) * 1.6; e += (g - e) * 0.0003; if (t < 0.7 && u01() < 0.0009) cr = rr(0.5, 1.4) * (1 - t); cr *= 0.9990; double x = nz(); double low = hp(&d, lp(&b, lp(&a, x, 230), 320), 48) * 9 * (0.35 + e) * sm(0, 0.12, t) * exp(-t * 0.62); v[i] = low + lp(&c, x, 1700) * cr * 0.9; } } room(v, n, 0.35, 2.4, 900); out("thunder", v, n, 0.80, 0);
	/* loops: made longer, then the end is blended into the start */
	for (int q = 0; q < 4; q++){
		double L = q == 0 ? 7 : q == 1 ? 9 : q == 2 ? 5 : 3, X = 1.0; int m; v = mk(L + X, &m); LP a = {0}, b = {0}, c = {0}, d = {0}, h = {0}; Res r1 = {0}, r2 = {0}; double g = 0, gt = 0;
		if (q == 0){ for (int i = 0; i < m; i++) v[i] = hp(&a, lp(&b, nz(), 7000), 1400) * 0.16; int drops = (int)((L + X) * 420); for (int k = 0; k < drops; k++){ double t = rr(0, L + X - 0.03); ring(v, m, t, exp(rr(log(1300), log(6500))), rr(0.0008, 0.0035), 0.05 + 0.55 * pow(u01(), 5)); } }
		if (q == 1){ rs(&r1, 340, 260); for (int i = 0; i < m; i++){ if (i % 9000 == 0) gt = pow(u01(), 1.3); g += (gt - g) * 0.00004; double x = nz(); v[i] = hp(&h, lp(&b, lp(&a, x, 420), 700), 110) * (0.35 + 0.9 * g) + rt(&r1, x) * 0.16 * g * g + hp(&c, lp(&d, x, 5200), 2300) * 0.035 * (0.3 + g); } }
		if (q == 2){ rs(&r1, 96, 7); rs(&r2, 192, 9); double ph = 0; for (int i = 0; i < m; i++){ double x = nz(); ph += 24.0 / SR; v[i] = lp(&b, lp(&a, x, 520), 900) * (0.92 + 0.08 * sin(TAU * ph)) + (rt(&r1, x) * 0.9 + rt(&r2, x) * 0.35) * 0.8 + hp(&c, lp(&d, x, 4200), 1500) * 0.05; } }
		if (q == 3){ rs(&r1, 2900, 3600); rs(&r2, 6100, 4200); for (int i = 0; i < m; i++){ if (i % 2500 == 0) gt = u01(); g += (gt - g) * 0.0006; double x = nz(); v[i] = (rt(&r1, x) + 0.6 * rt(&r2, x)) * (0.75 + 0.35 * g); } }
		int nl = (int)(L * SR), nx = (int)(X * SR); for (int i = 0; i < nx; i++){ double k = (double)i / nx; v[i] = v[i] * sqrt(k) + v[nl + i] * sqrt(1 - k); }
		static const char *N[4] = {"rain", "wind", "fans", "spray"}; out(N[q], v, nl, q == 3 ? 0.35 : 0.5, 1);
	}
}
/* ---------------------------------------------------------------- the meat factory: quiet, everyday work */
static void plant(void){
	int n; float *v; char nm[40];
	for (int q = 0; q < 3; q++){       /* a roller on the overhead rail: a low rumble that ends against the next hook */
		v = mk(1.5, &n); Res a = {0}, b = {0}; rs(&a, rr(210, 260), 90); rs(&b, rr(820, 980), 260); LP l = {0}; double T = rr(0.62, 0.80);
		for (int i = 0; i < n; i++){ double t = (double)i / SR, e = sm(0, 0.10, t) * (1 - sm(T - 0.06, T + 0.02, t)), x = lp(&l, nz(), 2600) * (0.72 + 0.28 * sin(TAU * 13 * t)); v[i] = (rt(&a, x) * 1.3 + rt(&b, x) * 0.45) * e; }
		clank(v, n, T, rr(610, 700), 0.13); knock(v, n, T, rr(240, 280), 0.22); clank(v, n, T + rr(0.09, 0.13), rr(610, 700), 0.05); room(v, n, 0.22, 0.6, 2600); snprintf(nm, 40, "rail%d", q); out(nm, v, n, 0.34, 0);
	}
	for (int q = 0; q < 3; q++){       /* a knife on a thick board, three or four strokes */
		v = mk(1.3, &n); double t = 0.01; for (int k = 0; k < 3 + q % 2; k++){ double am = rr(0.55, 0.95); knock(v, n, t, rr(265, 320), am * 0.8); tick(v, n, t, 0.006, rr(1500, 2100), 1600, am * 0.7); tick(v, n, t - 0.004 > 0 ? t - 0.004 : 0, 0.010, 3400, 2600, am * 0.18); t += rr(0.19, 0.27); } room(v, n, 0.14, 0.4, 2800); snprintf(nm, 40, "chop%d", q); out(nm, v, n, 0.36, 0);
	}
	{ v = mk(2.2, &n); Res a = {0}, b = {0}; rs(&a, 2300, 2200); rs(&b, 5200, 3600); LP l = {0}; for (int i = 0; i < n; i++){ double t = (double)i / SR, e = sm(0, 0.12, t) * (1 - sm(0.7, 2.1, t)), x = nz(); v[i] = (rt(&a, x) * 0.7 + rt(&b, x) * 0.4 + lp(&l, x, 700) * 0.3) * e; } room(v, n, 0.16, 0.5, 3600); out("steam", v, n, 0.26, 0); }
}
/* ---------------------------------------------------------------- the company's sites */
static void sites(void){
	int n; float *v;
	/* a goods lift: a relay, a motor that gets up to speed, a cage that rattles a little on its rails, and a soft stop */
	{ v = mk(3.3, &n); Res a = {0}, b = {0}, r = {0}; rs(&a, 430, 160); rs(&b, 1150, 420); rs(&r, 2600, 900); LP l = {0}, m = {0}; double p1 = 0, p2 = 0; tick(v, n, 0.02, 0.004, 1900, 1400, 0.55); knock(v, n, 0.03, 210, 0.35);
		for (int i = 0; i < n; i++){ double t = (double)i / SR, up = sm(0.08, 0.75, t), down = 1 - sm(2.45, 2.85, t), sp = up * (0.35 + 0.65 * down), e = up * down; p1 += 47.0 * (0.55 + 0.45 * sp) / SR; p2 += 296.0 * (0.45 + 0.55 * sp) / SR; double x = nz(), hum = 0;
			for (int k = 1; k <= 7; k++) hum += sin(TAU * p1 * k * 2) / (k * k * 0.55 + 0.7); double whine = sin(TAU * p2) * 0.10 + sin(TAU * p2 * 2.01) * 0.04, rat = (u01() < 0.0011 ? rr(0.5, 1.6) : 0);
			v[i] += (hum * 0.20 + whine + lp(&l, x, 900) * 0.42 + rt(&a, x) * 0.20 + (rt(&b, rat * 26) * 0.30 + rt(&r, rat * 20) * 0.10) * sp) * e; (void)m; }
		knock(v, n, 2.80, 150, 0.75); clank(v, n, 2.83, 520, 0.16); room(v, n, 0.20, 0.6, 2400); out("hoist", v, n, 0.36, 0); }
	/* builders: planks put down, then a few unhurried hammer blows on steel, some way off */
	for (int q = 0; q < 2; q++){ char nm[40]; v = mk(2.4, &n); double t = 0.02; knock(v, n, t, rr(170, 200), 0.8); knock(v, n, t + 0.07, rr(230, 270), 0.5); tick(v, n, t, 0.010, 900, 900, 0.4); t = rr(0.62, 0.75);
		for (int k = 0; k < 3 + q; k++){ double am = rr(0.5, 0.9); clank(v, n, t, rr(660, 700), 0.30 * am); knock(v, n, t, rr(300, 330), 0.55 * am); t += rr(0.34, 0.46); } room(v, n, 0.30, 0.8, 2100); snprintf(nm, 40, "build_site%d", q); out(nm, v, n, 0.34, 0); }
}
int main(int c, char **a){ dir = c > 1 ? a[1] : "."; animals(); birds(); things(); plant(); sites(); return 0; }
