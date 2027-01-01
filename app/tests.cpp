// Checks what an ahead-of-time recompiled PS Vita game needs from the system. No game code or data.
#include "tests.h"
#include <atomic>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <dlfcn.h>
#include <sys/mman.h>
#include <unistd.h>
#ifdef __APPLE__
#include <TargetConditionals.h>
#if TARGET_OS_IPHONE
#include <os/proc.h>
#endif
#endif

namespace {
constexpr size_t kMiB = size_t(1) << 20, kGuest = size_t(4) << 30;
uint8_t *guest = nullptr;
size_t page = 0;
std::atomic<int> faults{0};
struct sigaction old_segv, old_bus;

std::string text(const char *format, auto... args) {
    char buffer[256];
    snprintf(buffer, sizeof buffer, format, args...);
    return buffer;
}

void on_fault(int sig, siginfo_t *info, void *) {
    const auto at = reinterpret_cast<uintptr_t>(info->si_addr), base = reinterpret_cast<uintptr_t>(guest);
    if (guest && at >= base && at < base + kGuest) {
        faults++;
        if (mprotect(reinterpret_cast<void *>(at & ~(uintptr_t(page) - 1)), page, PROT_READ | PROT_WRITE) == 0) return;
    }
    sigaction(sig, sig == SIGSEGV ? &old_segv : &old_bus, nullptr); // not ours: crash as usual
}

struct Escape { int value; };
void thrower(int value) { throw Escape{value}; }

double available_mb() {
#if defined(__APPLE__) && TARGET_OS_IPHONE
    return double(os_proc_available_memory()) / double(kMiB);
#else
    return 0;
#endif
}
} // namespace

void run_tests(const std::string &module_path, const Report &report) {
    page = size_t(sysconf(_SC_PAGESIZE));
    report("Page size", Result::Info, text("%zu KB", page / 1024));
    report("RAM iOS allows now", Result::Info, text("%.0f MB", available_mb()));

    void *p = mmap(reinterpret_cast<void *>(1ULL << 34), kGuest, PROT_NONE, MAP_PRIVATE | MAP_ANON, -1, 0);
    if (p == MAP_FAILED) {
        report("Reserve 4 GB", Result::Fail, strerror(errno));
        for (size_t mb = 3584; mb >= 512; mb -= 512) {
            void *q = mmap(nullptr, mb * kMiB, PROT_NONE, MAP_PRIVATE | MAP_ANON, -1, 0);
            if (q == MAP_FAILED) continue;
            munmap(q, mb * kMiB);
            report("Largest block", Result::Info, text("%zu MB", mb));
            break;
        }
        return;
    }
    guest = static_cast<uint8_t *>(p);
    report("Reserve 4 GB", Result::Pass, text("at 0x%llx", static_cast<unsigned long long>(reinterpret_cast<uintptr_t>(p))));

    // A Vita has 512 MB of RAM and 128 MB of video memory.
    const size_t used = 640 * kMiB;
    uint8_t *const ram = guest + (size_t(2) << 30);
    if (mprotect(ram, used, PROT_READ | PROT_WRITE) != 0) {
        report("Use 640 MB of it", Result::Fail, strerror(errno));
        munmap(p, kGuest);
        guest = nullptr;
        return;
    }
    for (size_t i = 0; i < used; i += page) *reinterpret_cast<volatile uint64_t *>(ram + i) = i * 0x9E3779B97F4A7C15ull + 1;
    bool same = true;
    for (size_t i = 0; i < used; i += page) same &= *reinterpret_cast<volatile uint64_t *>(ram + i) == i * 0x9E3779B97F4A7C15ull + 1;
    report("Use 640 MB of it", same ? Result::Pass : Result::Fail, same ? "written and read back" : "wrong data");

    struct sigaction action {};
    action.sa_sigaction = on_fault;
    action.sa_flags = SA_SIGINFO;
    sigemptyset(&action.sa_mask);
    sigaction(SIGSEGV, &action, &old_segv);
    sigaction(SIGBUS, &action, &old_bus);
    constexpr int kPages = 2000;
    const bool set = mprotect(ram, kPages * page, PROT_READ) == 0;
    const auto start = std::chrono::steady_clock::now();
    if (set) for (int i = 0; i < kPages; i++) *reinterpret_cast<volatile uint32_t *>(ram + size_t(i) * page) = uint32_t(i);
    const double us = std::chrono::duration<double, std::micro>(std::chrono::steady_clock::now() - start).count() / kPages;
    sigaction(SIGSEGV, &old_segv, nullptr);
    sigaction(SIGBUS, &old_bus, nullptr);
    report("Write tracking", set && faults == kPages ? Result::Pass : Result::Fail, text("%d of %d caught, %.1f us each", faults.load(), kPages, us));

    void *lib = dlopen(module_path.c_str(), RTLD_NOW | RTLD_LOCAL);
    if (!lib) {
        const char *why = dlerror();
        report("Load game module", Result::Fail, why ? why : "dlopen failed");
    } else {
        const auto sum = reinterpret_cast<uint32_t (*)(const uint8_t *, uint32_t, uint32_t)>(dlsym(lib, "vt_sum"));
        const auto call = reinterpret_cast<int (*)(void (*)(int), int)>(dlsym(lib, "vt_call"));
        uint32_t want = 0;
        for (uint32_t i = 0; i < 1000; i++) want += reinterpret_cast<uint32_t *>(ram)[i] = i * 7;
        const bool ok = sum && call && sum(guest, 0x80000000u, 1000) == want;
        report("Load game module", ok ? Result::Pass : Result::Fail, ok ? "runs without JIT" : "wrong result");
        if (ok) {
            int caught = 0;
            try { call(thrower, 41); } catch (const Escape &e) { caught = e.value; }
            report("Exception through module", caught == 41 ? Result::Pass : Result::Fail, caught == 41 ? "caught" : "lost");
        }
    }
    report("RAM left with 640 MB used", Result::Info, text("%.0f MB", available_mb()));
    munmap(p, kGuest);
    guest = nullptr;
}
