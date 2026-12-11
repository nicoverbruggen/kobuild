#!/bin/bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
cat > main.cpp <<'CPP'
#include <QApplication>
#include <inkview.h>
int main(int argc, char **argv) {
    QApplication app(argc, argv);
    return GetTaskFramebuffer(GetCurrentTask()) == nullptr;
}
CPP
cat > CMakeLists.txt <<'CMAKE'
cmake_minimum_required(VERSION 3.22)
project(probe LANGUAGES CXX)
find_package(Qt6 REQUIRED COMPONENTS Widgets)
find_path(inkview_headers inkview.h REQUIRED)
find_library(inkview_library inkview REQUIRED)
add_executable(probe main.cpp)
target_include_directories(probe PRIVATE "${inkview_headers}")
target_link_libraries(probe PRIVATE Qt6::Widgets "${inkview_library}")
target_link_options(probe PRIVATE LINKER:--allow-shlib-undefined)
CMAKE
cmake -S . -B build -G Ninja -DCMAKE_SKIP_RPATH=ON
cmake --build build
readelf -lW build/probe | grep -F '/lib/ld-linux-armhf.so.3'
readelf -h build/probe | grep -F 'hard-float ABI'
readelf -d build/probe | grep -F '[libinkview.so]'
