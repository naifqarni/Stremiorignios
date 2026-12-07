#include "core/hit.h"
#include "ui/gfx.h"
#include <string.h>
#define MAXHIT 512
static Hit hits[MAXHIT]; static int n;
/* rects are stored in screen space: the current offset/scale/clip apply as for drawing */
void gfx_xform_point(float *x, float *y);
void hit_begin(void) { n = 0; }
int hit_count(void) { return n; }
void hit_trim(int to) { if (to >= 0 && to < n) n = to; }
static void add(float x, float y, float w, float h, HitFn focus, HitFn act, int a, int b, int shield, int nav) {
  if (n >= MAXHIT) return;
#ifdef SB_PHONE
  { extern float gfx_bleed_l, gfx_bleed_r; if ((gfx_bleed_l > 0 || gfx_bleed_r > 0) && x <= 0.5f && x + w >= SB_W - 0.5f) { x -= gfx_bleed_l; w += gfx_bleed_l + gfx_bleed_r; } } /* (the iPhone Duo's outer screen: what covers the page's whole width covers the strip beside it too, a sheet's shield and its tap to close) */
#endif
  float x0 = x, y0 = y, x1 = x + w, y1 = y + h; gfx_xform_point(&x0, &y0); gfx_xform_point(&x1, &y1);
  Hit *t = &hits[n++]; t->x = x0; t->y = y0; t->w = x1 - x0; t->h = y1 - y0; t->focus = focus; t->act = act; t->a = a; t->b = b; t->shield = shield; t->nav = nav;
}
void hit_add(float x, float y, float w, float h, HitFn focus, HitFn act, int a, int b) { add(x, y, w, h, focus, act, a, b, 0, 0); }
void hit_add_nav(float x, float y, float w, float h, HitFn focus, HitFn act, int a, int b) { add(x, y, w, h, focus, act, a, b, 0, 1); }
void hit_shield(float x, float y, float w, float h) { add(x, y, w, h, NULL, NULL, 0, 0, 1, 0); }
void hit_act(float x, float y, float w, float h, HitFn act, int a, int b) { add(x, y, w, h, NULL, act, a, b, 0, 0); }
const Hit *hit_at(float x, float y) { for (int i = n - 1; i >= 0; i--) { const Hit *t = &hits[i]; if (x >= t->x && x < t->x + t->w && y >= t->y && y < t->y + t->h) return t; } return NULL; }
int hit_same(const Hit *a, const Hit *b) { return a && b && a->focus == b->focus && a->act == b->act && a->a == b->a && a->b == b->b && a->shield == b->shield; }
const Hit *hit_find(const Hit *like) { for (int i = n - 1; i >= 0; i--) if (hit_same(&hits[i], like)) return &hits[i]; return NULL; }
#ifdef SB_PHONE
void hit_clip_x(int from, float x0, float x1) { for (int i = from < 0 ? 0 : from; i < n; i++) { Hit *t = &hits[i]; float a = t->x > x0 ? t->x : x0, b = t->x + t->w < x1 ? t->x + t->w : x1; if (b <= a) { t->w = 0; t->h = 0; } else { t->x = a; t->w = b - a; } } } /* (what lies past the screen's usable sides: not pressed) */
void hit_cut_x(int from, float x0, float x1) { for (int i = from < 0 ? 0 : from; i < n; i++) { Hit *t = &hits[i]; float l = t->x, r = t->x + t->w; if (r <= x0 + 4 || l >= x1 - 4 || t->shield) continue; if (x0 - l >= r - x1) { t->w = x0 - l; } else { t->x = x1; t->w = r - x1; } if (t->w <= 0) { t->w = 0; t->h = 0; } } } /* (a fold across a place to press: its bigger side kept, the crease never pressed) */
void hit_clip_y(int from, float y0, float y1) { for (int i = from < 0 ? 0 : from; i < n; i++) { Hit *t = &hits[i]; float a = t->y > y0 ? t->y : y0, b = t->y + t->h < y1 ? t->y + t->h : y1; if (b <= a) { t->w = 0; t->h = 0; } else { t->y = a; t->h = b - a; } } } /* (a page drawn cut at a line (a foldable stood like a laptop): what is past it is not pressed) */
const Hit *hit_get(int i) { return i >= 0 && i < n ? &hits[i] : NULL; }
#endif
