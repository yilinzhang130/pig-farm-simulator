/* Cleans a real recording for the game. Input and output are mono 32-bit float WAV files at 48 kHz.
   clean stat in.wav                                    length, loudness, noise floor, and how loud it is over time
   clean cut  in.wav out.wav start secs hp lp rms peak [in out]  one sound: trimmed, with a soft start and end
   clean loop in.wav out.wav start secs hp lp rms peak  a background that repeats without a seam (start -1 finds the steadiest part)
   clean parts in.wav db gap                            where the separate sounds start and how long they last
   clean spec in.wav out.ppm                            a picture of the sound: time across, pitch up to 12 kHz */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define SR 48000
static float *load(const char *p, long *n) {
	FILE *f = fopen(p, "rb"); if (!f) { perror(p); exit(1); } fseek(f, 0, SEEK_END); long s = ftell(f); rewind(f); uint8_t *b = malloc(s); if (fread(b, 1, s, f) != (size_t)s) exit(1); fclose(f);
	for (long i = 12; i + 8 <= s;) { uint32_t c; memcpy(&c, b + i + 4, 4); if (!memcmp(b + i, "data", 4)) { if (c > s - i - 8) c = s - i - 8; *n = c / 4; float *x = malloc(c + 4); memcpy(x, b + i + 8, c); free(b); return x; } i += 8 + c + (c & 1); } fprintf(stderr, "%s: no sound\n", p); exit(1); }
static void save(const char *p, float *x, long n) { FILE *f = fopen(p, "wb"); uint32_t d = n * 4, r = d + 36, k = 16, sr = SR, br = SR * 4; uint16_t t = 3, c = 1, a = 4, bits = 32; fwrite("RIFF", 1, 4, f); fwrite(&r, 4, 1, f); fwrite("WAVEfmt ", 1, 8, f); fwrite(&k, 4, 1, f); fwrite(&t, 2, 1, f); fwrite(&c, 2, 1, f); fwrite(&sr, 4, 1, f); fwrite(&br, 4, 1, f); fwrite(&a, 2, 1, f); fwrite(&bits, 2, 1, f); fwrite("data", 1, 4, f); fwrite(&d, 4, 1, f); fwrite(x, 4, n, f); fclose(f); }
static void biquad(float *x, long n, double fc, int high) { if (fc <= 0 || fc > SR * 0.45) return; double w = 2 * M_PI * fc / SR, c = cos(w), al = sin(w) / 1.41421356, a0 = 1 + al, b1 = high ? -(1 + c) : 1 - c, b0 = high ? (1 + c) / 2 : (1 - c) / 2, a1 = -2 * c, a2 = 1 - al, x1 = 0, x2 = 0, y1 = 0, y2 = 0; for (long i = 0; i < n; i++) { double v = x[i], y = (b0 * v + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2) / a0; x2 = x1; x1 = v; y2 = y1; y1 = y; x[i] = y; } }
static double db(double v) { return 20 * log10(v + 1e-9); }
static double rms(float *x, long n) { double s = 0; for (long i = 0; i < n; i++) s += x[i] * x[i]; return sqrt(s / (n > 0 ? n : 1)); }
static double peak(float *x, long n) { double p = 0; for (long i = 0; i < n; i++) if (fabs(x[i]) > p) p = fabs(x[i]); return p; }
static int cmp(const void *a, const void *b) { double d = *(double *)a - *(double *)b; return d < 0 ? -1 : d > 0; }
/* loudness of the parts you hear: the mean of the 50 ms pieces above -40 dB from the loudest one */
static double active(float *x, long n) { long h = SR / 20, m = n / h; if (m < 2) return rms(x, n); double top = 0, s = 0; long k = 0; for (long i = 0; i < m; i++) { double r = rms(x + i * h, h); if (r > top) top = r; } for (long i = 0; i < m; i++) { double r = rms(x + i * h, h); if (r > top * 0.1) { s += r * r; k++; } } return sqrt(s / (k ? k : 1)); }
static void level(float *x, long n, double want, double top) {
	double g = pow(10, want / 20) / (active(x, n) + 1e-9), lim = pow(10, top / 20), env = 1; for (long i = 0; i < n; i++) x[i] *= g;
	long look = SR / 200; for (long i = 0; i < n; i++) { double p = 0; for (long j = i; j < i + look && j < n; j += 4) if (fabs(x[j]) > p) p = fabs(x[j]); double t = p > lim ? lim / p : 1; env += (t - env) * (t < env ? 0.05 : 0.0004); x[i] *= env; if (x[i] > lim) x[i] = lim; if (x[i] < -lim) x[i] = -lim; } }
int main(int c, char **a) {
	if (c < 3) return 1; long n; float *x = load(a[2], &n);
	if (!strcmp(a[1], "stat")) {
		long h = SR / 20, m = n / h; double *r = malloc(sizeof(double) * (m + 1)); for (long i = 0; i < m; i++) r[i] = rms(x + i * h, h); long clip = 0; for (long i = 1; i < n; i++) if (fabs(x[i]) > 0.985 && fabs(x[i - 1]) > 0.985) clip++;
		printf("%6.1fs peak %5.1f rms %5.1f ", (double)n / SR, db(peak(x, n)), db(rms(x, n))); char out[61]; const char *g = " .:-=+*#%@"; for (int k = 0; k < 60; k++) { double t = 0; for (long i = m * k / 60; i < m * (k + 1) / 60 || i == m * k / 60; i++) if (i < m && r[i] > t) t = r[i]; int v = (db(t) + 60) / 6; out[k] = g[v < 0 ? 0 : v > 9 ? 9 : v]; } out[60] = 0;
		qsort(r, m, sizeof(double), cmp); printf("floor %5.1f clip %ld |%s|\n", db(m ? r[m / 10] : 0), clip, out); return 0; }
	if (!strcmp(a[1], "parts")) { double th = atof(a[3]), gap = atof(a[4]); long h = SR / 100, m = n / h, from = -1, last = -1; for (long i = 0; i <= m; i++) { int loud = i < m && db(rms(x + i * h, h)) > th; if (loud) { if (from < 0) from = i; last = i; } if (from >= 0 && (i == m || (i - last) * 0.01 > gap)) { printf("%.2f+%.2f(%.0f) ", from * 0.01, (last - from + 1) * 0.01, db(peak(x + from * h, (last - from + 1) * h))); from = -1; } } printf("\n"); return 0; }
	if (!strcmp(a[1], "spec")) {
		enum { W = 900, H = 240, N = 2048 }; static double re[N], im[N]; uint8_t *px = calloc(W * H, 3);
		for (int u = 0; u < W; u++) { long at = (long)((double)(n > N ? n - N : 0) * u / W); for (int i = 0; i < N; i++) { re[i] = (at + i < n ? x[at + i] : 0) * (0.5 - 0.5 * cos(2 * M_PI * i / N)); im[i] = 0; }
			for (int i = 1, j = 0; i < N; i++) { int b = N >> 1; for (; j & b; b >>= 1) j ^= b; j ^= b; if (i < j) { double t = re[i]; re[i] = re[j]; re[j] = t; } }
			for (int l = 2; l <= N; l <<= 1) for (int i = 0; i < N; i += l) for (int k = 0; k < l / 2; k++) { double an = -2 * M_PI * k / l, cr = cos(an), ci = sin(an); int p = i + k, q = p + l / 2; double tr = re[q] * cr - im[q] * ci, ti = re[q] * ci + im[q] * cr; re[q] = re[p] - tr; im[q] = im[p] - ti; re[p] += tr; im[p] += ti; }
			for (int v = 0; v < H; v++) { int k = (int)(pow((H - 1 - v) / (double)H, 1.6) * 12000.0 / SR * N) + 1; double d = (db(hypot(re[k], im[k]) / N * 4) + 95) / 75; if (d < 0) d = 0; if (d > 1) d = 1; uint8_t *o = px + (v * W + u) * 3; o[0] = 255 * fmin(1, d * 1.8); o[1] = 255 * fmax(0, fmin(1, d * 1.8 - 0.6)); o[2] = 255 * (d < 0.4 ? d * 1.2 : fmax(0, d * 2 - 1)); } }
		FILE *f = fopen(a[3], "wb"); fprintf(f, "P6 %d %d 255\n", W, H); fwrite(px, 3, W * H, f); fclose(f); return 0; }
	if (c < 10) return 1; double start = atof(a[4]), secs = atof(a[5]), hp = atof(a[6]), lp = atof(a[7]), want = atof(a[8]), top = atof(a[9]);
	biquad(x, n, hp, 1); biquad(x, n, hp, 1); biquad(x, n, lp, 0); biquad(x, n, lp, 0); int loop = !strcmp(a[1], "loop"); long xf = loop ? (long)(SR * fmin(2.0, secs / 4)) : 0, len = secs * SR, need = len + xf; if (need > n) { need = n; len = n - xf; }
	long s = start * SR; if (start < 0) { double best = 1e9; s = 0; for (long t = 0; t + need <= n; t += SR / 2) { long h = SR / 4, m = need / h; double lo = 0, hi = 0; for (long i = 0; i < m; i++) { double r = db(rms(x + t + i * h, h)); lo += r; hi += r * r; } double sd = sqrt(fmax(0, hi / m - lo / m * lo / m)) + 0.25 * (db(peak(x + t, need)) - lo / m); if (sd < best) { best = sd; s = t; } } } if (s + need > n) s = n - need; if (s < 0) s = 0;
	float *y = malloc(sizeof(float) * (need + 1)); memcpy(y, x + s, sizeof(float) * need); level(y, need, want, top);
	if (loop) for (long i = 0; i < xf; i++) { double k = (double)i / xf; y[i] = y[i] * sin(k * M_PI / 2) + y[len + i] * cos(k * M_PI / 2); }
	else { long in = SR * (c > 10 ? atof(a[10]) : 0.006), out = SR * (c > 11 ? atof(a[11]) : fmin(0.15, secs * 0.25)); for (long i = 0; i < in && i < len; i++) y[i] *= (double)i / in; for (long i = 0; i < out && i < len; i++) y[len - 1 - i] *= sin((double)i / out * M_PI / 2); }
	save(a[3], y, len); printf("from %.1fs, %.1fs long, peak %.1f, heard at %.1f\n", (double)s / SR, (double)len / SR, db(peak(y, len)), db(active(y, len))); return 0; }
