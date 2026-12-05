/* The formatting is rough and I'm not going to bother. Pull requests that fix it are welcome; complaints without one help neither me nor the end user. */
/* A foldable iPhone (the iPhone Duo, iOS 27.1): what the pages need to know about the fold, from UIKit.
   - the fold as UIKit reserves it in the app's window (a "division" reserved region): where it runs, active while the
     device is partly open (a book held open, or stood like a laptop: two halves at an angle), inactive and 0 wide while
     it lies flat. A fold taller than wide is a book's, wider than tall a laptop's (never told from the hinge's angle).
   - the cameras ("occlusion" regions): the outer screen's always, the inner one's while it is in use.
   - the hinge (UIHingeInteraction): only a sign that the regions may have changed, and the posture for the log.
   - the window's width class: the inner screen is regular both ways (an iPad's room), the outer one compact.
   The names are the iOS 27.1 SDK's own headers' (checked by the compiler: never a selector by name). Folding or unfolding
   moves the app's window between the screens and resizes it (SDL's size change: the pages follow by their size, as in
   Split View); the posture changes nothing in the window's size, so the regions are read again here (each frame for
   1.5 s after any change, they can lag the hinge; else 4 times a second) and the pages laid out again when they change
   (pplat_fold_gen). SB_POSTURE=folded|flat|book|laptop (development, the simulator's screenshots) puts a fold of that
   kind where the real one would be, through the same path. */
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "phone/ios/ios.h"

/* ---- UIKit's own (iOS 27.1: UIHinge.h, UIHingeInteraction.h, UIViewReservedRegion.h, UIView.h's ReservedRegion) ---- */
static id hingeIx; static int hStatus = -1; static float hDeg = 180; static void (*hChanged)(void);
static int sb_duo_api(void) { if (@available(iOS 27.1, *)) return 1; return 0; }
static int sb_duo_hinge_start(void *view, void (*changed)(void)) { UIView *v = (__bridge UIView *)view; hChanged = changed;
  if (@available(iOS 27.1, *)) {
    UIHingeInteraction *ix = [[UIHingeInteraction alloc] initWithUpdateHandler:^(UIHingeInteraction *i, UIHingeInteractionUpdate *u) { (void)i; UIHinge *h = u.hinge; int st = -1; float deg = 180;
      if (h) { switch (h.status) { case UIHingeStatusClosed: st = 0; break; case UIHingeStatusPartiallyOpen: st = 1; break; case UIHingeStatusFullyOpen: st = 2; break; default: st = -1; break; } deg = (float)(h.angle * 180.0 / M_PI); }
      int was = hStatus; hStatus = st; hDeg = deg; if (st != was && hChanged) hChanged(); }]; /* (the angle streams in while the hinge moves, many a second: only a new status asks for the regions again (they say the layout); every update had the pages laid out again, the phone working hard and warm) */
    [v addInteraction:ix]; hingeIx = ix; return 1; }
  return 0; }
static int sb_duo_hinge(float *deg) { if (deg) *deg = hDeg; return hStatus; }
/* the regions across the view, in its points, inactive ones too: kind (1 division, 2 occlusion), active, x, y, w, h */
static int sb_duo_regions(void *view, float *out, int max) { UIView *v = (__bridge UIView *)view; int n = 0;
  if (@available(iOS 27.1, *)) { UIViewReservedRegionKind *K[2] = { [UIViewReservedRegionKind divisionRegionKind], [UIViewReservedRegionKind occlusionRegionKind] };
    for (int k = 0; k < 2; k++) for (UIViewReservedRegion *r in [v reservedRegionsOfKind:K[k] options:UIViewReservedRegionQueryOptionsIncludeInactive]) { if (n >= max) break; CGRect f = r.frame; float *o = out + n * 6;
      o[0] = (float)(k + 1); o[1] = r.isActive ? 1 : 0; o[2] = (float)f.origin.x; o[3] = (float)f.origin.y; o[4] = (float)f.size.width; o[5] = (float)f.size.height; n++; } }
  return n; }
float ios_draw_scale(void);
#define MAXR 8
static float R[MAXR * 6]; static int nR; /* the regions as last read: kind, active, x, y, w, h (points of the window) */
static int hasHinge; static unsigned gen = 1; static double changedAt, polledAt; static __weak UIView *hView;
static char posture[16]; /* SB_POSTURE */
static double now_s(void) { return CFAbsoluteTimeGetCurrent(); }

static const char *post_name(void) { if (posture[0]) return posture; float a; int st = sb_duo_hinge(&a), any = 0, act = 0, vert = 0;
  for (int i = 0; i < nR; i++) if (R[i * 6] == 1) { any = 1; if (R[i * 6 + 1] > 0) { act = 1; vert = R[i * 6 + 5] >= R[i * 6 + 4]; } }
  if (act) return vert ? "book" : "laptop"; if (any) return "flat"; return st == 0 || hasHinge ? "folded" : "none"; }
static void rect_s(char *o, size_t cap, int kind) { o[0] = 0; size_t n = 0; for (int i = 0; i < nR && n + 48 < cap; i++) if (R[i * 6] == kind) n += (size_t)snprintf(o + n, cap - n, "%s{%.0f,%.0f,%.0f,%.0f} active=%d", n ? " " : "", R[i * 6 + 2], R[i * 6 + 3], R[i * 6 + 4], R[i * 6 + 5], (int)R[i * 6 + 1]); if (!n) snprintf(o, cap, "none"); }

static void fold_read(void) {
  UIView *v = hView; if (!v) return; float T[MAXR * 6]; int n = 0; CGSize b = v.bounds.size;
  if (posture[0]) { /* development: a fold of the asked kind across the middle of the window, as the real one would be (40 points while partly open, 0 and inactive while flat) */
    int book = !strcmp(posture, "book"), lap = !strcmp(posture, "laptop"), flat = !strcmp(posture, "flat");
    if (book || lap || flat) { int vert = book ? 1 : lap ? 0 : b.width > b.height; float w = flat ? 0 : 40; T[0] = 1; T[1] = flat ? 0 : 1;
      if (vert) { T[2] = (float)(b.width / 2 - w / 2); T[3] = 0; T[4] = w; T[5] = (float)b.height; } else { T[2] = 0; T[3] = (float)(b.height / 2 - w / 2); T[4] = (float)b.width; T[5] = w; } n = 1; } }
  else n = sb_duo_regions((__bridge void *)v, T, MAXR);
  if (n == nR && !memcmp(T, R, sizeof(float) * 6 * (size_t)n)) return;
  memcpy(R, T, sizeof(float) * 6 * (size_t)n); nR = n; gen++; changedAt = now_s();
  char dv[200], oc[200]; rect_s(dv, sizeof dv, 1); rect_s(oc, sizeof oc, 2); UIEdgeInsets s = v.safeAreaInsets; float deg; int st = sb_duo_hinge(&deg);
  fprintf(stderr, "[duo] window %.0fx%.0f pt, division %s, occlusion %s, insets l %.0f r %.0f t %.0f b %.0f, hinge %s %.0f deg, layout=%s\n", b.width, b.height, dv, oc, s.left, s.right, s.top, s.bottom,
          st < 0 ? "none" : st == 0 ? "closed" : st == 1 ? "partly-open" : "fully-open", deg, post_name());
}
static void hinge_changed(void) { changedAt = now_s(); gen++; fold_read(); }

void ios_fold_start(UIView *v) {
  hView = v; const char *p = getenv("SB_POSTURE"); if (p && *p) { snprintf(posture, sizeof posture, "%s", p); fprintf(stderr, "[duo] posture forced: %s\n", posture); }
  hasHinge = sb_duo_hinge_start((__bridge void *)v, hinge_changed);
  fprintf(stderr, "[duo] %s\n", !sb_duo_api() ? "no iPhone Duo API on this system (before iOS 27.1)" : hasHinge ? "watching the hinge and the reserved regions" : "the reserved regions only");
  changedAt = now_s(); fold_read();
}

/* once a frame (the main thread): the regions again, every frame for 1.5 s after a change (they lag the hinge), else
   four times a second; at once after a resize */
void ios_fold_tick(void) { static CGSize last; UIView *v = hView; if (!v) return; CGSize s = v.bounds.size; double t = now_s();
  if (!CGSizeEqualToSize(s, last)) { last = s; changedAt = t; }
  if (t - changedAt < 1.5 || t - polledAt > 0.25) { polledAt = t; fold_read(); } }

/* ---- the phone layer's questions (phone.h) ---- */
int pplat_hinge(float *deg) { if (posture[0]) { if (deg) *deg = 120; return !strcmp(posture, "book") || !strcmp(posture, "laptop") ? 1 : !strcmp(posture, "flat") ? 2 : 0; } return sb_duo_hinge(deg); }
int pplat_foldable(void) { if (posture[0]) return 1; float d; return hasHinge && sb_duo_hinge(&d) >= 0; } /* a device with a hinge (the iPhone Duo) */
unsigned pplat_fold_gen(void) { return gen; } /* changes with the posture or the regions: the pages lay out again */
/* the fold across the app's window, in the drawing's pixels (as the size phone_layout gets): 0 none, 1 active (the two
   halves at an angle), 2 there but flat. r: x, y, w, h (a book's fold is taller than wide) */
int pplat_fold(float r[4]) { float k = ios_draw_scale(); int best = -1; for (int i = 0; i < nR; i++) if (R[i * 6] == 1 && (best < 0 || (R[i * 6 + 1] > 0 && R[best * 6 + 1] <= 0))) best = i;
  if (best < 0) return 0; const float *q = R + best * 6; r[0] = q[2] * k; r[1] = q[3] * k; r[2] = q[4] * k; r[3] = q[5] * k; return q[1] > 0 ? 1 : 2; }
/* the active cameras' regions (occlusions), in the drawing's pixels: x, y, w, h each; how many */
int pplat_occlusions(float *r, int max) { float k = ios_draw_scale(); int n = 0; for (int i = 0; i < nR && n < max; i++) if (R[i * 6] == 2 && R[i * 6 + 1] > 0) { const float *q = R + i * 6; r[n * 4] = q[2] * k; r[n * 4 + 1] = q[3] * k; r[n * 4 + 2] = q[4] * k; r[n * 4 + 3] = q[5] * k; n++; } return n; }
/* the window's width class: 1 regular (an iPad's room: the inner screen of an iPhone Duo), 0 compact, -1 not known */
int pplat_regular_width(void) { UIWindow *w = ios_window(); if (!w) return -1; UIUserInterfaceSizeClass c = w.traitCollection.horizontalSizeClass; return c == UIUserInterfaceSizeClassRegular ? 1 : c == UIUserInterfaceSizeClassCompact ? 0 : -1; }
const char *pplat_posture(void) { return post_name(); }
/* the island from the system's own occlusion regions (iOS 27.1, a foldable): one near the top, in the middle, is the
   camera's pill. 1 found (points of the window), 0 the regions read and none there, -1 nothing to go by (another phone,
   an older iOS: the model table in plat_phone_ios.m) */
int ios_occlusion_island(float *top, float *w, float *h) { if (!pplat_foldable() || posture[0]) return -1; UIWindow *win = ios_window(); if (!win) return -1; CGFloat W = win.bounds.size.width; int any = 0;
  for (int i = 0; i < nR; i++) { const float *q = R + i * 6; if (q[0] != 2) continue; any = 1; float cx = q[2] + q[4] / 2;
    if (q[3] < 80 && fabsf(cx - (float)W / 2) < W * 0.2f && q[4] < W * 0.6f) { *top = q[3]; *w = q[4]; *h = q[5]; return 1; } }
  return any || nR > 0 ? 0 : -1; }
