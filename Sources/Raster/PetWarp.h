#include <stdint.h>

void drawPetWarp(const uint32_t *source, uint32_t *output, int width, int height,
                 const float *pixelOffsets, int columns, int rows);

// The isolated layer is transparent above top and to the left of left, in source pixels.
void drawIsolatedPetWarp(const uint32_t *source, uint32_t *output, int width, int height,
                         const float *pixelOffsets, int columns, int rows, float left, float top);

// The second surface starts as a copy of the original and retains the untouched face.
void drawPetEyeDirected(const uint32_t *source, uint32_t *face, int width, int height,
                float left, float top, float eyeWidth, float eyeHeight, float tilt,
                float closure, float glance, int smiling, float down);

void drawPetEye(const uint32_t *source, uint32_t *face, int width, int height,
                float left, float top, float eyeWidth, float eyeHeight, float tilt,
                float closure, float glance, int smiling);

#include "SpringMotion.h"

// Motion-compensated samples on the 450 x 580 stroll canvas.
void drawStrollFrame(const uint32_t *first, const uint32_t *second, uint32_t *out,
                     const void *field, float phase, int turn);

void plantStrollFoot(uint32_t *out,float centre,float weight);
void followStrollGaze(uint32_t *out, const uint32_t *glance, float lift);

void mixStrollPoses(uint32_t *film, const uint32_t *walk, float fraction);
