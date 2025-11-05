#!/bin/bash
#
# generate_baseline.sh - Generate baseline PDFs and coordinate data
#
# This script builds wkhtmltopdf with the patched Qt 4.8 and generates
# baseline PDFs for all test HTML files. It also extracts element coordinates
# (if instrumentation is available) to create ground truth data.
#
# Usage: ./scripts/generate_baseline.sh [options]
#
# Options:
#   --qt-path PATH    Path to patched Qt 4.8 installation
#   --force           Regenerate even if baseline already exists
#   --verbose         Show detailed output
#
# Output:
#   - tests/baseline/qt48/*.pdf - Baseline PDF files
#   - tests/baseline/coordinates/*.json - Ground truth coordinate data
#

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TEST_HTML_DIR="$REPO_ROOT/tests/html"
BASELINE_PDF_DIR="$REPO_ROOT/tests/baseline/qt48"
BASELINE_COORD_DIR="$REPO_ROOT/tests/baseline/coordinates"
BUILD_DIR="$REPO_ROOT/build_baseline"

# Default options
QT_PATH=""
FORCE=false
VERBOSE=false

# Parse command-line arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --qt-path)
            QT_PATH="$2"
            shift 2
            ;;
        --force)
            FORCE=true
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
            echo "  --qt-path PATH    Path to patched Qt 4.8 installation"
            echo "  --force           Regenerate even if baseline already exists"
            echo "  --verbose         Show detailed output"
            echo "  -h, --help        Show this help message"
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
        if [ ! -x "$QMAKE" ]; then
            log_error "qmake not found at $QMAKE"
            return 1
        fi
        log_verbose "Using qmake at: $QMAKE"
    else
        QMAKE="$(which qmake 2>/dev/null || true)"
        if [ -z "$QMAKE" ]; then
            log_error "qmake not found in PATH"
            log_error "Please specify Qt path with --qt-path or ensure qmake is in PATH"
            return 1
        fi
        log_verbose "Using qmake from PATH: $QMAKE"
    fi

    # Check Qt version
    QT_VERSION=$("$QMAKE" -query QT_VERSION)
    log "Found Qt version: $QT_VERSION"

    # Warn if not Qt 4.8.x
    if [[ ! "$QT_VERSION" =~ ^4\.8\. ]]; then
        log "WARNING: Qt version is not 4.8.x. Baseline may not be accurate."
        log "WARNING: Patched Qt 4.8 is required for accurate baseline generation."
    fi

    return 0
}

# Build wkhtmltopdf
build_wkhtmltopdf() {
    log "Building wkhtmltopdf..."

    # Create build directory
    mkdir -p "$BUILD_DIR"
    cd "$BUILD_DIR"

    # Run qmake
    log_verbose "Running qmake..."
    "$QMAKE" "$REPO_ROOT/wkhtmltopdf.pro" \
        CONFIG+=release \
        || { log_error "qmake failed"; return 1; }

    # Build
    log_verbose "Running make..."
    make -j$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4) \
        || { log_error "make failed"; return 1; }

    # Check if binary was created
    if [ ! -x "$BUILD_DIR/bin/wkhtmltopdf" ]; then
        log_error "wkhtmltopdf binary not found after build"
        return 1
    fi

    log "Build successful: $BUILD_DIR/bin/wkhtmltopdf"
    return 0
}

# Generate PDF for a single HTML file
generate_pdf() {
    local html_file="$1"
    local html_basename="$(basename "$html_file" .html)"
    local pdf_file="$BASELINE_PDF_DIR/${html_basename}.pdf"
    local coord_file="$BASELINE_COORD_DIR/${html_basename}.json"

    log "Generating PDF for: $html_basename"

    # Skip if already exists and not forcing
    if [ -f "$pdf_file" ] && [ "$FORCE" != true ]; then
        log_verbose "Baseline already exists for $html_basename (use --force to regenerate)"
        return 0
    fi

    # Generate PDF
    log_verbose "Running: wkhtmltopdf $html_file $pdf_file"
    "$BUILD_DIR/bin/wkhtmltopdf" \
        --quiet \
        "$html_file" \
        "$pdf_file" \
        || { log_error "PDF generation failed for $html_basename"; return 1; }

    log "Generated: $pdf_file"

    # TODO: Extract element coordinates
    # This requires instrumentation in wkhtmltopdf to output coordinate data
    # For now, create a placeholder JSON file
    echo "{" > "$coord_file"
    echo "  \"source\": \"$html_file\"," >> "$coord_file"
    echo "  \"pdf\": \"$pdf_file\"," >> "$coord_file"
    echo "  \"generated_at\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"," >> "$coord_file"
    echo "  \"qt_version\": \"$QT_VERSION\"," >> "$coord_file"
    echo "  \"elements\": {" >> "$coord_file"
    echo "    \"_note\": \"Coordinate extraction not yet implemented\"" >> "$coord_file"
    echo "  }" >> "$coord_file"
    echo "}" >> "$coord_file"

    log_verbose "Created placeholder coordinate file: $coord_file"

    return 0
}

# Generate all baseline PDFs
generate_all_baselines() {
    log "Generating baseline PDFs for all test files..."

    # Create output directories
    mkdir -p "$BASELINE_PDF_DIR"
    mkdir -p "$BASELINE_COORD_DIR"

    # Find all HTML test files
    local test_files=("$TEST_HTML_DIR"/*.html)
    local count=0
    local failed=0

    for html_file in "${test_files[@]}"; do
        if [ -f "$html_file" ]; then
            if generate_pdf "$html_file"; then
                ((count++))
            else
                ((failed++))
            fi
        fi
    done

    log "Baseline generation complete: $count successful, $failed failed"

    if [ $failed -gt 0 ]; then
        return 1
    fi
    return 0
}

# Main execution
main() {
    log "Starting baseline generation..."
    log "Repository root: $REPO_ROOT"

    # Check prerequisites
    if ! check_qt; then
        log_error "Qt check failed. Cannot proceed."
        exit 1
    fi

    # Build wkhtmltopdf
    if ! build_wkhtmltopdf; then
        log_error "Build failed. Cannot proceed."
        exit 1
    fi

    # Generate baselines
    if ! generate_all_baselines; then
        log_error "Baseline generation failed."
        exit 1
    fi

    log "Baseline generation completed successfully!"
    log "Baseline PDFs: $BASELINE_PDF_DIR"
    log "Coordinate data: $BASELINE_COORD_DIR"

    return 0
}

# Run main function
main "$@"
