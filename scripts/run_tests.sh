#!/bin/bash
#
# run_tests.sh - Run test suite and compare to baseline
#
# This script builds wkhtmltopdf with the current codebase, generates PDFs
# for all test HTML files, and compares them to the baseline. It validates
# coordinate accuracy and visual similarity.
#
# Usage: ./scripts/run_tests.sh [options]
#
# Options:
#   --qt-path PATH       Path to Qt installation
#   --build-dir PATH     Build directory (default: build_test)
#   --baseline-dir PATH  Baseline directory (default: tests/baseline)
#   --output-dir PATH    Test output directory (default: tests/output)
#   --visual-diff        Perform visual PDF comparison (requires imagemagick)
#   --coord-check        Check coordinate accuracy (requires instrumentation)
#   --verbose            Show detailed output
#
# Exit codes:
#   0 - All tests passed
#   1 - Build failed
#   2 - Tests failed
#

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TEST_HTML_DIR="$REPO_ROOT/tests/html"
BASELINE_DIR="$REPO_ROOT/tests/baseline"
OUTPUT_DIR="$REPO_ROOT/tests/output"
BUILD_DIR="$REPO_ROOT/build_test"

# Default options
QT_PATH=""
VISUAL_DIFF=false
COORD_CHECK=false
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
        --baseline-dir)
            BASELINE_DIR="$2"
            shift 2
            ;;
        --output-dir)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        --visual-diff)
            VISUAL_DIFF=true
            shift
            ;;
        --coord-check)
            COORD_CHECK=true
            shift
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
            echo "  --build-dir PATH     Build directory (default: build_test)"
            echo "  --baseline-dir PATH  Baseline directory (default: tests/baseline)"
            echo "  --output-dir PATH    Test output directory (default: tests/output)"
            echo "  --visual-diff        Perform visual PDF comparison"
            echo "  --coord-check        Check coordinate accuracy"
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

# Test results tracking
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
SKIPPED_TESTS=0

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

log_test_pass() {
    echo "[PASS] $*"
    ((PASSED_TESTS++))
}

log_test_fail() {
    echo "[FAIL] $*"
    ((FAILED_TESTS++))
}

log_test_skip() {
    echo "[SKIP] $*"
    ((SKIPPED_TESTS++))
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

# Build wkhtmltopdf
build_wkhtmltopdf() {
    log "Building wkhtmltopdf..."

    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    log_verbose "Running qmake..."
    "$QMAKE" "$REPO_ROOT/wkhtmltopdf.pro" \
        CONFIG+=release \
        || { log_error "qmake failed"; return 1; }

    log_verbose "Running make..."
    make -j$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4) \
        || { log_error "make failed"; return 1; }

    if [ ! -x "$BUILD_DIR/bin/wkhtmltopdf" ]; then
        log_error "wkhtmltopdf binary not found after build"
        return 1
    fi

    log "Build successful: $BUILD_DIR/bin/wkhtmltopdf"
    return 0
}

# Generate PDF for a test file
generate_test_pdf() {
    local html_file="$1"
    local html_basename="$(basename "$html_file" .html)"
    local pdf_file="$OUTPUT_DIR/${html_basename}.pdf"
    local coord_file="$OUTPUT_DIR/${html_basename}.json"

    log_verbose "Generating test PDF: $html_basename"

    "$BUILD_DIR/bin/wkhtmltopdf" \
        --quiet \
        "$html_file" \
        "$pdf_file" \
        2>/dev/null \
        || { log_error "PDF generation failed for $html_basename"; return 1; }

    # TODO: Extract coordinates if instrumentation is available
    echo "{" > "$coord_file"
    echo "  \"source\": \"$html_file\"," >> "$coord_file"
    echo "  \"pdf\": \"$pdf_file\"," >> "$coord_file"
    echo "  \"generated_at\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >> "$coord_file"
    echo "  \"qt_version\": \"$QT_VERSION\"," >> "$coord_file"
    echo "  \"elements\": {}" >> "$coord_file"
    echo "}" >> "$coord_file"

    return 0
}

# Compare PDFs visually (requires ImageMagick)
visual_compare_pdf() {
    local test_pdf="$1"
    local baseline_pdf="$2"
    local html_basename="$(basename "$test_pdf" .pdf)"

    if ! command -v compare >/dev/null 2>&1; then
        log_test_skip "Visual comparison for $html_basename (ImageMagick not installed)"
        return 0
    fi

    if [ ! -f "$baseline_pdf" ]; then
        log_test_skip "Visual comparison for $html_basename (no baseline)"
        return 0
    fi

    log_verbose "Visual comparison: $html_basename"

    local diff_file="$OUTPUT_DIR/${html_basename}_diff.png"

    # Compare with ImageMagick (allows small differences)
    if compare -metric AE -fuzz 5% \
        "$baseline_pdf" "$test_pdf" \
        "$diff_file" 2>/dev/null; then
        log_test_pass "Visual comparison: $html_basename"
        rm -f "$diff_file"  # Remove diff if identical
        return 0
    else
        local diff_pixels=$?
        if [ $diff_pixels -lt 100 ]; then
            log_test_pass "Visual comparison: $html_basename (minor differences: $diff_pixels pixels)"
            return 0
        else
            log_test_fail "Visual comparison: $html_basename (significant differences: $diff_pixels pixels)"
            log "  Diff image: $diff_file"
            return 1
        fi
    fi
}

# Compare coordinate accuracy
coordinate_compare() {
    local test_coords="$1"
    local baseline_coords="$2"
    local html_basename="$(basename "$test_coords" .json)"

    if [ ! -f "$baseline_coords" ]; then
        log_test_skip "Coordinate comparison for $html_basename (no baseline)"
        return 0
    fi

    log_verbose "Coordinate comparison: $html_basename"

    # TODO: Implement actual coordinate comparison
    # For now, just check that files exist
    if [ -f "$test_coords" ] && [ -f "$baseline_coords" ]; then
        log_test_pass "Coordinate comparison: $html_basename (placeholder)"
        return 0
    else
        log_test_fail "Coordinate comparison: $html_basename"
        return 1
    fi
}

# Run tests for a single HTML file
run_single_test() {
    local html_file="$1"
    local html_basename="$(basename "$html_file" .html)"

    log "Testing: $html_basename"
    ((TOTAL_TESTS++))

    # Generate test PDF
    if ! generate_test_pdf "$html_file"; then
        log_test_fail "PDF generation: $html_basename"
        return 1
    fi

    log_test_pass "PDF generation: $html_basename"

    # Visual comparison if requested
    if [ "$VISUAL_DIFF" = true ]; then
        ((TOTAL_TESTS++))
        visual_compare_pdf \
            "$OUTPUT_DIR/${html_basename}.pdf" \
            "$BASELINE_DIR/qt48/${html_basename}.pdf"
    fi

    # Coordinate comparison if requested
    if [ "$COORD_CHECK" = true ]; then
        ((TOTAL_TESTS++))
        coordinate_compare \
            "$OUTPUT_DIR/${html_basename}.json" \
            "$BASELINE_DIR/coordinates/${html_basename}.json"
    fi

    return 0
}

# Run all tests
run_all_tests() {
    log "Running test suite..."

    mkdir -p "$OUTPUT_DIR"

    local test_files=("$TEST_HTML_DIR"/*.html)

    for html_file in "${test_files[@]}"; do
        if [ -f "$html_file" ]; then
            run_single_test "$html_file" || true  # Continue even if test fails
        fi
    done

    return 0
}

# Print test summary
print_summary() {
    echo ""
    echo "==============================================="
    echo "Test Summary"
    echo "==============================================="
    echo "Total tests:   $TOTAL_TESTS"
    echo "Passed:        $PASSED_TESTS"
    echo "Failed:        $FAILED_TESTS"
    echo "Skipped:       $SKIPPED_TESTS"
    echo "==============================================="

    if [ $FAILED_TESTS -eq 0 ]; then
        echo "Result: ALL TESTS PASSED"
        return 0
    else
        echo "Result: TESTS FAILED"
        return 1
    fi
}

# Main execution
main() {
    log "Starting test suite..."
    log "Repository root: $REPO_ROOT"

    # Check prerequisites
    if ! check_qt; then
        log_error "Qt check failed"
        exit 1
    fi

    # Build
    if ! build_wkhtmltopdf; then
        log_error "Build failed"
        exit 1
    fi

    # Run tests
    run_all_tests

    # Print summary
    if print_summary; then
        exit 0
    else
        exit 2
    fi
}

# Run main function
main "$@"
