#include <stdint.h>
// A track is a regular lattice of midpoint displacements in 1/64 source pixels.
void springInbetween(const uint32_t *a, const uint32_t *b, uint32_t *dst,
                      int w, int h, const int16_t *track, float position, float ink);
