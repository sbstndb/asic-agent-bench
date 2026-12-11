#include "timing.hpp"
#include <iostream>
int main() {
    Timing model;
    bool fp8;
    while (std::cin >> fp8)
        std::cout << model.predict(fp8) << '\n';
}
