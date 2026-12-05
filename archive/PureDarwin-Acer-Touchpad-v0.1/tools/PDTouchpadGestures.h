// SPDX-License-Identifier: APSL-2.0
// Experimental PureDarwin digitizer-to-pointer translation. No heap allocations.
#ifndef PD_TOUCHPAD_GESTURES_H
#define PD_TOUCHPAD_GESTURES_H
struct PDTPContact { unsigned id; int x, y; }; // normalized 16.16 coordinates
struct PDTPFrame { unsigned count; bool invalid; unsigned long long timeNS; PDTPContact contacts[2]; };
struct PDTPState {
    unsigned count, id0, id1;
    int x, y, remX, remY;
    unsigned long long timeNS;
};
struct PDTPOutput { int dx, dy, scrollV, scrollH; }; // pixels; scroll in 16.16 lines
static inline PDTPOutput pdTouchpadStep(PDTPState *s, const PDTPFrame *f)
{
    PDTPOutput o = {};
    if (f->invalid || f->count == 0 || f->count > 2) { *s = PDTPState(); return o; }
    PDTPContact a = f->contacts[0], b = f->contacts[f->count - 1];
    if (a.x < 0 || a.x > 65536 || a.y < 0 || a.y > 65536 ||
        b.x < 0 || b.x > 65536 || b.y < 0 || b.y > 65536 ||
        (f->count == 2 && a.id == b.id)) { *s = PDTPState(); return o; }
    if (a.id > b.id) { PDTPContact t = a; a = b; b = t; }
    const int x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
    const int dx = x - s->x, dy = y - s->y;
    const bool reanchor = s->count != f->count || s->id0 != a.id || s->id1 != b.id ||
        f->timeNS <= s->timeNS || f->timeNS - s->timeNS > 150000000ULL ||
        dx < -13107 || dx > 13107 || dy < -13107 || dy > 13107;
    s->count = f->count; s->id0 = a.id; s->id1 = b.id;
    s->x = x; s->y = y; s->timeNS = f->timeNS;
    if (reanchor) { s->remX = s->remY = 0; return o; }
    if (f->count == 1) {
        // Keep subpixel residuals; bounds above make these 32-bit operations safe.
        const int px = dx * 1400 + s->remX, py = dy * 900 + s->remY;
        o.dx = px / 65536; o.dy = py / 65536;
        s->remX = px % 65536; s->remY = py % 65536;
    } else {
        // Positive vertical wheel means up. Two-finger movement never moves cursor.
        o.scrollV = -dy * 24; o.scrollH = -dx * 24;
    }
    return o;
}
#endif
