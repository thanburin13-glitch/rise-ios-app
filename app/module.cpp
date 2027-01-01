// Stands in for a game module that was translated ahead of time: a separate signed library in the app.
#include <cstdint>
extern "C" __attribute__((visibility("default"))) uint32_t vt_sum(const uint8_t *base, uint32_t addr, uint32_t count) {
    uint32_t total = 0;
    for (uint32_t i = 0; i < count; i++) total += *reinterpret_cast<const volatile uint32_t *>(base + addr + i * 4);
    return total;
}
// The callback throws: the exception has to pass through this library's frame.
extern "C" __attribute__((visibility("default"))) int vt_call(void (*callback)(int), int value) {
    callback(value);
    return value + 1;
}
