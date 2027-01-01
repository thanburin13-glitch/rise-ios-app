#pragma once
#include <functional>
#include <string>
enum class Result { Pass, Fail, Info };
// report() is called after every step, so a crash still leaves the earlier results in the log.
using Report = std::function<void(const std::string &name, Result result, const std::string &detail)>;
void run_tests(const std::string &module_path, const Report &report);
