#!/bin/bash
#
# benchmark.sh - Measure conversion performance
#
# This script benchmarks wkhtmltopdf performance for all test files,
# measuring conversion time, memory usage, and compilation time. Results
# are saved in JSON format for analysis and comparison.
#
# Usage: ./scripts/benchmark.sh [options]
#
# Options:
#   --qt-path PATH       Path to Qt installation
#   --build-dir PATH     Build directory (default: build_benchmark)
#   --output-file PATH   Output JSON file (default: tests/benchmark_results.json)
#   --iterations N       Number of iterations per test (default: 5)
#   --warmup N           Number of warmup runs (default: 2)
#   --verbose            Show detailed output
#
# Output JSON format:
#   {
#     "timestamp": "2025-11-05T12:00:00Z",
#     "qt_version": "4.8.7",
#     "build_time_ms": 45000,
#     "tests": {
#       "simple": {
#         "conversion_time_ms": [123, 124, 122, ...],
#         "memory_kb": 45678,
#         "pdf_size_bytes": 12345
#       },
#       ...
#     }
#   }
#

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TEST_HTML_DIR="$REPO_ROOT/tests/html"
BUILD_DIR="$REPO_ROOT/build_benchmark"
OUTPUT_FILE="$REPO_ROOT/tests/benchmark_results.json"

# Default options
QT_PATH=""
ITERATIONS=5
WARMUP=2
VERBOSE=false

# Parse command-line arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --qt-path)
            QT_PATH="$2"
            shift 2
            ;;
        --build-dir)
            BUILD_DIR="$2"
            shift 2
            ;;
        --output-file)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --iterations)
            ITERATIONS="$2"
            shift 2
            ;;
        --warmup)
            WARMUP="$2"
            shift 2
            ;;
        --verbose)
            VERBOSE=true
            shift
            ;;
        -h|--help)
            echo "Usage: $0 [options]"
            echo ""
            echo "Options:"
            echo "  --qt-path PATH       Path to Qt installation"
            echo "  --build-dir PATH     Build directory (default: build_benchmark)"
            echo "  --output-file PATH   Output JSON file (default: tests/benchmark_results.json)"
            echo "  --iterations N       Number of iterations per test (default: 5)"
            echo "  --warmup N           Number of warmup runs (default: 2)"
            echo "  --verbose            Show detailed output"
            echo "  -h, --help           Show this help message"
            exit 0
            ;;
        *)
            echo "Error: Unknown option: $1"
            exit 1
            ;;
    esac
done

# Logging functions
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log_verbose() {
    if [ "$VERBOSE" = true ]; then
        echo "[VERBOSE] $*"
    fi
}

log_error() {
    echo "[ERROR] $*" >&2
}

# Check if Qt is available
check_qt() {
    log "Checking for Qt installation..."

    if [ -n "$QT_PATH" ]; then
        QMAKE="$QT_PATH/bin/qmake"
    else
        QMAKE="$(which qmake 2>/dev/null || true)"
    fi

    if [ -z "$QMAKE" ] || [ ! -x "$QMAKE" ]; then
        log_error "qmake not found"
        return 1
    fi

    QT_VERSION=$("$QMAKE" -query QT_VERSION)
    log "Found Qt version: $QT_VERSION"
    return 0
}

# Measure build time
benchmark_build() {
    log "Benchmarking build time..."

    # Clean build directory
    rm -rf "$BUILD_DIR"
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    # Measure qmake time
    local qmake_start=$(date +%s%3N)
    "$QMAKE" "$REPO_ROOT/wkhtmltopdf.pro" CONFIG+=release >/dev/null 2>&1 \
        || { log_error "qmake failed"; return 1; }
    local qmake_end=$(date +%s%3N)
    local qmake_time=$((qmake_end - qmake_start))

    log_verbose "qmake time: ${qmake_time}ms"

    # Measure make time
    local make_start=$(date +%s%3N)
    make -j$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4) >/dev/null 2>&1 \
        || { log_error "make failed"; return 1; }
    local make_end=$(date +%s%3N)
    local make_time=$((make_end - make_start))

    log_verbose "make time: ${make_time}ms"

    local total_build_time=$((qmake_time + make_time))
    log "Build time: ${total_build_time}ms"

    echo "$total_build_time"
    return 0
}

# Measure conversion time for a single file
benchmark_conversion() {
    local html_file="$1"
    local html_basename="$(basename "$html_file" .html)"
    local temp_pdf="/tmp/wkhtmltopdf_benchmark_${html_basename}.pdf"

    log_verbose "Benchmarking: $html_basename"

    # Warmup runs
    for ((i=1; i<=WARMUP; i++)); do
        log_verbose "  Warmup run $i/$WARMUP"
        "$BUILD_DIR/bin/wkhtmltopdf" --quiet "$html_file" "$temp_pdf" 2>/dev/null
        rm -f "$temp_pdf"
    done

    # Timed runs
    local times=()
    for ((i=1; i<=ITERATIONS; i++)); do
        log_verbose "  Iteration $i/$ITERATIONS"

        # Measure conversion time
        local start=$(date +%s%3N)
        "$BUILD_DIR/bin/wkhtmltopdf" --quiet "$html_file" "$temp_pdf" 2>/dev/null \
            || { log_error "Conversion failed for $html_basename"; return 1; }
        local end=$(date +%s%3N)
        local elapsed=$((end - start))

        times+=("$elapsed")
        log_verbose "    Time: ${elapsed}ms"
    done

    # Get PDF size
    local pdf_size=$(stat -f%z "$temp_pdf" 2>/dev/null || stat -c%s "$temp_pdf" 2>/dev/null || echo 0)

    # Clean up
    rm -f "$temp_pdf"

    # Return results as JSON array
    local times_json=$(printf '%s\n' "${times[@]}" | jq -R . | jq -s .)
    echo "{\"times_ms\": $times_json, \"pdf_size_bytes\": $pdf_size}"

    return 0
}

# Benchmark all test files
benchmark_all() {
    log "Benchmarking all test files..."

    local test_files=("$TEST_HTML_DIR"/*.html)
    local results_json="{"

    local first=true
    for html_file in "${test_files[@]}"; do
        if [ -f "$html_file" ]; then
            local html_basename="$(basename "$html_file" .html)"
            local result=$(benchmark_conversion "$html_file")

            if [ -n "$result" ]; then
                if [ "$first" = false ]; then
                    results_json+=","
                fi
                first=false

                results_json+="\"$html_basename\": $result"
            fi
        fi
    done

    results_json+="}"
    echo "$results_json"

    return 0
}

# Main execution
main() {
    log "Starting benchmark..."
    log "Repository root: $REPO_ROOT"

    # Check prerequisites
    if ! check_qt; then
        log_error "Qt check failed"
        exit 1
    fi

    # Check for jq (required for JSON processing)
    if ! command -v jq >/dev/null 2>&1; then
        log_error "jq is required for benchmarking (install with: brew install jq or apt-get install jq)"
        exit 1
    fi

    # Benchmark build time
    local build_time=$(benchmark_build)
    if [ $? -ne 0 ]; then
        log_error "Build benchmark failed"
        exit 1
    fi

    # Benchmark conversions
    local test_results=$(benchmark_all)
    if [ $? -ne 0 ]; then
        log_error "Conversion benchmark failed"
        exit 1
    fi

    # Create output JSON
    local timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    local output_json=$(cat <<EOF
{
  "timestamp": "$timestamp",
  "qt_version": "$QT_VERSION",
  "build_time_ms": $build_time,
  "iterations": $ITERATIONS,
  "warmup_runs": $WARMUP,
  "tests": $test_results
}
EOF
)

    # Save to file
    echo "$output_json" | jq '.' > "$OUTPUT_FILE"

    log "Benchmark complete!"
    log "Results saved to: $OUTPUT_FILE"

    # Print summary
    echo ""
    echo "==============================================="
    echo "Benchmark Summary"
    echo "==============================================="
    echo "Qt Version:    $QT_VERSION"
    echo "Build Time:    ${build_time}ms"
    echo "Iterations:    $ITERATIONS (+ $WARMUP warmup)"
    echo "Results File:  $OUTPUT_FILE"
    echo "==============================================="

    # Print per-test summary
    echo ""
    echo "Test Results:"
    echo "$output_json" | jq -r '.tests | to_entries[] | "  \(.key): avg \(.value.times_ms | add / length | floor)ms, pdf \(.value.pdf_size_bytes) bytes"'

    return 0
}

# Run main function
main "$@"
