# Phase 0 Test Infrastructure Documentation

This document describes the test infrastructure created for Phase 0 prototype evaluation, including test HTML files, baseline generation, test execution, and benchmarking.

## Overview

The test infrastructure provides:

1. **Test HTML Corpus**: 8 carefully designed HTML files covering all critical use cases
2. **Baseline Generation**: Scripts to generate ground truth PDFs and coordinates
3. **Test Execution**: Automated test runner to validate prototypes
4. **Benchmarking**: Performance measurement and comparison tools
5. **Results Analysis**: JSON-based results for analysis and comparison

## Directory Structure

```
/Users/cspenn/Documents/github/wkhtmltopdf/
├── tests/
│   ├── html/                    # Test HTML files (INPUT)
│   ├── baseline/
│   │   ├── qt48/                # Baseline PDFs from Qt 4.8 (GROUND TRUTH)
│   │   └── coordinates/         # Ground truth coordinate data (JSON)
│   ├── output/                  # Test run outputs (GENERATED)
│   └── benchmark_results.json   # Benchmark results (GENERATED)
└── scripts/
    ├── generate_baseline.sh     # Generate baseline data
    ├── run_tests.sh            # Run test suite
    └── benchmark.sh            # Performance benchmarks
```

---

## Test HTML Corpus

### 1. simple.html

**Purpose**: Baseline single-page functionality test

**Key Elements**:
- `#main-heading` - H1 heading
- `#intro-paragraph` - Paragraph with text
- `#content-paragraph` - Second paragraph
- `#test-link` - External link
- `#footer-paragraph` - Final paragraph

**What It Tests**:
- Basic element positioning on single page
- Simple linear layout
- Minimal CSS complexity

**Expected Behavior**:
- All 5 elements should be trackable
- Coordinates should be accurate within 1-2 pixels
- Single page output

**Failure Modes**:
- If this fails, fundamental element tracking is broken
- Should be simplest test to pass

---

### 2. links.html

**Purpose**: Test link mapping and positioning

**Key Elements**:
- `#link-external-1`, `#link-external-2`, `#link-external-3` - External links
- `#link-anchor-1`, `#link-anchor-2`, `#link-anchor-3` - Internal anchor links
- `#link-mailto-1`, `#link-mailto-2` - Mailto links
- `#link-inline-1`, `#link-inline-2`, `#link-inline-3` - Inline links in paragraphs
- `#section-1`, `#section-2`, `#section-3` - Anchor targets

**What It Tests**:
- External link coordinates
- Internal anchor link coordinates
- Link target coordinates
- Inline link positioning within flowing text
- Multiple link types

**Expected Behavior**:
- All 12+ links should have accurate coordinates
- Internal links should correctly identify target positions
- Inline links should reflect position within text flow

**Failure Modes**:
- Inline links may be harder to track accurately (text flow complexity)
- Internal link targets may be off if scroll position affects calculation

---

### 3. forms.html

**Purpose**: Test form field coordinate accuracy

**Key Elements**:
- `#input-name`, `#input-email` - Text inputs
- `#textarea-comments` - Textarea
- `#checkbox-option1`, `#checkbox-option2`, `#checkbox-option3` - Checkboxes
- `#radio-choice1`, `#radio-choice2`, `#radio-choice3` - Radio buttons
- `#select-country` - Select dropdown
- `#submit-button` - Submit button

**What It Tests**:
- Text input field positioning
- Textarea positioning
- Checkbox positioning
- Radio button positioning
- Select dropdown positioning
- Button positioning

**Expected Behavior**:
- All 11+ form elements should have accurate coordinates
- Form fields in boxed containers should account for borders/padding
- Small elements (checkboxes, radio buttons) should be precisely tracked

**Failure Modes**:
- Small form controls (5-20px) may be harder to track accurately
- Browser form styling may affect coordinate calculation

---

### 4. multipage.html

**Purpose**: Test page breaking and page number determination

**Key Elements**:
- `#page1-heading`, `#page2-heading`, `#page3-heading`, `#page4-heading` - Headings on different pages
- `#page1-link1`, `#page2-link1`, `#page3-link1`, `#page4-link1` - Links on different pages
- `#page1-spacer`, `#page2-spacer`, `#page3-spacer` - Large content blocks forcing page breaks

**What It Tests**:
- Page number determination for elements
- Coordinates relative to page vs absolute document
- Natural page breaks (content overflow)
- CSS-forced page breaks (`page-break-before`)
- Elements spanning page boundaries

**Expected Behavior**:
- Elements correctly assigned to pages (page 1, 2, 3, 4)
- Coordinates relative to page origin (not document origin)
- Large elements spanning pages report position of top/start

**Failure Modes**:
- Page number determination may be inaccurate
- Coordinates may be relative to document instead of page
- Page break handling may vary between browsers and PDF renderers

---

### 5. headers-footers.html

**Purpose**: Test header and footer height calculations

**Key Elements**:
- `#page1-content-heading`, `#page2-content-heading` - Content headings on pages with headers
- `#page1-measurement-point`, `#page2-measurement-point` - Paragraphs for Y-coordinate validation

**What It Tests**:
- Header height measurement
- Footer height measurement
- Content coordinate adjustment for headers
- Multi-page consistency of header/footer heights

**Expected Behavior**:
- Content coordinates should account for header height
- Y coordinates should start after header (not at page top)
- Header/footer heights consistent across all pages

**Failure Modes**:
- Coordinates may not account for headers, causing offset errors
- Header height may be measured incorrectly
- Different pages may have inconsistent measurements

**Note**: This test requires running with `--header-html` and `--footer-html` options. Test script should handle this.

---

### 6. toc.html

**Purpose**: Test heading position tracking for Table of Contents generation

**Key Elements**:
- `#chapter-1`, `#chapter-2`, `#chapter-3`, `#chapter-4` - H1 chapter headings
- `#section-1-1`, `#section-1-2`, `#section-2-1`, `#section-2-2`, `#section-3-1`, `#section-3-2`, `#section-4-1`, `#section-4-2` - H2 section headings
- `#subsection-1-1-1`, `#subsection-1-1-2`, `#subsection-2-1-1`, `#subsection-2-1-2`, `#subsection-3-1-1`, `#subsection-3-1-2` - H3 subsection headings

**What It Tests**:
- Heading element position tracking
- Hierarchical heading structure (h1/h2/h3)
- Multiple headings at same level
- Heading positions across pages

**Expected Behavior**:
- All 18 headings tracked with accurate coordinates
- Hierarchy preserved (parent-child relationships)
- Page numbers correct for each heading
- Coordinates suitable for TOC generation

**Failure Modes**:
- Heading positions may be approximate if complex styling applied
- Nested heading hierarchy may not be captured
- TOC-specific formatting may affect coordinate accuracy

---

### 7. complex-layout.html

**Purpose**: Test coordinate accuracy in complex CSS layouts

**Key Elements**:
- `#test-table`, `#table-cell-1-1`, etc. - Table with borders
- `#float-left-box`, `#float-right-box` - Floated elements
- `#absolute-top-left`, `#absolute-center`, `#absolute-bottom-right` - Absolutely positioned elements
- `#multi-column-content` - Multi-column layout (if supported)
- `#nested-level-2` - Deeply nested elements

**What It Tests**:
- Table cell positioning
- Floated element positioning
- Absolute positioning
- CSS transforms (rotation, scaling)
- Multi-column layouts
- Nested elements with borders/padding

**Expected Behavior**:
- Table cells tracked accurately relative to table structure
- Floated elements report rendered position (not flow position)
- Absolutely positioned elements report final rendered position
- Nested elements account for all ancestor padding/borders

**Failure Modes**:
- Floats may be tracked at flow position instead of rendered position
- Absolute positioning may not account for transforms
- Multi-column layout may be unsupported or inaccurate
- Nested elements may not account for all ancestor offsets

---

### 8. edge-cases.html

**Purpose**: Test edge cases and unusual scenarios

**Key Elements**:
- `#empty-div` - Empty element with dimensions
- `#tiny-element` - Very small (5x5px) element
- `#huge-element` - Very large (1000x2000px) element spanning pages
- `#overlap-1`, `#overlap-2` - Overlapping elements
- `#zero-width`, `#zero-height` - Zero-dimension elements
- `#display-none`, `#visibility-hidden` - Hidden elements
- `#negative-margin` - Element with negative margins
- `#rotated-element`, `#scaled-element` - CSS transformed elements
- `#overflow-container` - Element with clipped overflow

**What It Tests**:
- Empty element handling
- Very small element precision
- Very large element page spanning
- Overlapping element coordination
- Zero-dimension element handling
- Hidden element handling
- Negative margin positioning
- CSS transform support
- Overflow clipping behavior

**Expected Behavior**:
- Empty elements return valid coordinates (even if no content)
- Small elements tracked with sub-pixel precision
- Large elements report top position (start of element)
- Overlapping elements both tracked correctly
- Zero-dimension elements handled gracefully (or documented as unsupported)
- Hidden elements return null/empty (not tracked)
- Negative margins reflected in coordinates
- Transforms documented as supported or unsupported

**Failure Modes**:
- Empty elements may return null/invalid coordinates
- Small elements may be imprecise
- Large elements may cause errors
- Hidden elements may be incorrectly tracked
- Transforms may not be supported

---

## Baseline Generation

### Purpose

Generate ground truth PDFs and coordinate data using the current Qt 4.8 implementation. This establishes the baseline that prototypes must match or exceed.

### Script: generate_baseline.sh

**Location**: `/Users/cspenn/Documents/github/wkhtmltopdf/scripts/generate_baseline.sh`

**Usage**:
```bash
./scripts/generate_baseline.sh [options]

Options:
  --qt-path PATH    Path to patched Qt 4.8 installation
  --force           Regenerate even if baseline already exists
  --verbose         Show detailed output
  -h, --help        Show help message
```

**What It Does**:
1. Verifies patched Qt 4.8 is available
2. Builds wkhtmltopdf from current source
3. Generates PDF for each HTML test file
4. Saves PDFs to `tests/baseline/qt48/`
5. Extracts element coordinates (if instrumentation available)
6. Saves coordinates to `tests/baseline/coordinates/*.json`

**Output Files**:
- `tests/baseline/qt48/simple.pdf`
- `tests/baseline/qt48/links.pdf`
- ... (one PDF per test file)
- `tests/baseline/coordinates/simple.json`
- `tests/baseline/coordinates/links.json`
- ... (one JSON per test file)

**Coordinate JSON Format**:
```json
{
  "source": "/path/to/tests/html/simple.html",
  "pdf": "/path/to/tests/baseline/qt48/simple.pdf",
  "generated_at": "2025-11-05T12:00:00Z",
  "qt_version": "4.8.7",
  "elements": {
    "main-heading": {
      "x": 40.0,
      "y": 60.0,
      "page": 1
    },
    "intro-paragraph": {
      "x": 40.0,
      "y": 95.0,
      "page": 1
    },
    ...
  }
}
```

**Prerequisites**:
- Patched Qt 4.8 installation
- wkhtmltopdf source code
- Build tools (qmake, make, compiler)

**First-Time Setup**:
```bash
# Install patched Qt 4.8 (platform-specific)
# See: https://github.com/wkhtmltopdf/packaging

# Generate baseline
./scripts/generate_baseline.sh --qt-path /path/to/qt48
```

**Notes**:
- Baseline generation may take 5-10 minutes
- Requires ~100MB disk space for baseline PDFs
- Should be run only once (baseline is stable)
- Re-run if test HTML files are modified

---

## Test Execution

### Purpose

Run the test suite on a wkhtmltopdf build and compare results to baseline.

### Script: run_tests.sh

**Location**: `/Users/cspenn/Documents/github/wkhtmltopdf/scripts/run_tests.sh`

**Usage**:
```bash
./scripts/run_tests.sh [options]

Options:
  --qt-path PATH       Path to Qt installation
  --build-dir PATH     Build directory (default: build_test)
  --baseline-dir PATH  Baseline directory (default: tests/baseline)
  --output-dir PATH    Test output directory (default: tests/output)
  --visual-diff        Perform visual PDF comparison
  --coord-check        Check coordinate accuracy
  --verbose            Show detailed output
  -h, --help           Show help message
```

**What It Does**:
1. Builds wkhtmltopdf with specified Qt version
2. Generates PDF for each test HTML file
3. Extracts element coordinates from generated PDFs
4. Compares to baseline (visual and/or coordinate accuracy)
5. Reports PASS/FAIL for each test
6. Saves output to `tests/output/`

**Output Files**:
- `tests/output/simple.pdf` - Test-generated PDFs
- `tests/output/simple.json` - Extracted coordinates
- Test summary (stdout)

**Test Results Format**:
```
[PASS] PDF generation: simple
[PASS] Visual comparison: simple
[FAIL] Coordinate comparison: simple (75% accuracy)
[PASS] PDF generation: links
...

===============================================
Test Summary
===============================================
Total tests:   16
Passed:        14
Failed:        2
Skipped:       0
===============================================
Result: TESTS FAILED
```

**Prerequisites**:
- Qt installation (any version for testing)
- Baseline data generated (run generate_baseline.sh first)
- Optional: ImageMagick for visual diff

**Usage Example**:
```bash
# Basic test (PDF generation only)
./scripts/run_tests.sh

# Full test with visual diff and coordinate checking
./scripts/run_tests.sh --visual-diff --coord-check

# Test with specific Qt version
./scripts/run_tests.sh --qt-path /path/to/qt5
```

**Exit Codes**:
- 0: All tests passed
- 1: Build failed
- 2: Tests failed

---

## Benchmarking

### Purpose

Measure conversion performance (time, memory) for comparison between prototypes and baseline.

### Script: benchmark.sh

**Location**: `/Users/cspenn/Documents/github/wkhtmltopdf/scripts/benchmark.sh`

**Usage**:
```bash
./scripts/benchmark.sh [options]

Options:
  --qt-path PATH       Path to Qt installation
  --build-dir PATH     Build directory (default: build_benchmark)
  --output-file PATH   Output JSON file (default: tests/benchmark_results.json)
  --iterations N       Number of iterations per test (default: 5)
  --warmup N           Number of warmup runs (default: 2)
  --verbose            Show detailed output
  -h, --help           Show help message
```

**What It Does**:
1. Builds wkhtmltopdf (measures build time)
2. Runs conversion for each test HTML file
3. Measures conversion time (multiple iterations)
4. Measures memory usage (peak RSS)
5. Saves results to JSON file

**Output File Format**:
```json
{
  "timestamp": "2025-11-05T12:00:00Z",
  "qt_version": "4.8.7",
  "build_time_ms": 45000,
  "iterations": 5,
  "warmup_runs": 2,
  "tests": {
    "simple": {
      "times_ms": [123, 124, 122, 125, 123],
      "pdf_size_bytes": 12345
    },
    "links": {
      "times_ms": [156, 158, 155, 157, 156],
      "pdf_size_bytes": 23456
    },
    ...
  }
}
```

**Prerequisites**:
- Qt installation
- Build tools
- `jq` for JSON processing (install: `brew install jq` or `apt-get install jq`)

**Usage Example**:
```bash
# Basic benchmark
./scripts/benchmark.sh

# High-precision benchmark (more iterations)
./scripts/benchmark.sh --iterations 10 --warmup 5

# Benchmark specific build
./scripts/benchmark.sh --qt-path /path/to/qt5 --output-file results_qt5.json
```

**Benchmark Summary**:
The script prints a summary after completion:
```
===============================================
Benchmark Summary
===============================================
Qt Version:    4.8.7
Build Time:    45000ms
Iterations:    5 (+ 2 warmup)
Results File:  tests/benchmark_results.json
===============================================

Test Results:
  simple: avg 123ms, pdf 12345 bytes
  links: avg 156ms, pdf 23456 bytes
  forms: avg 178ms, pdf 34567 bytes
  ...
```

---

## Ground Truth Data Format

### Coordinate JSON Schema

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "properties": {
    "source": {
      "type": "string",
      "description": "Path to source HTML file"
    },
    "pdf": {
      "type": "string",
      "description": "Path to generated PDF file"
    },
    "generated_at": {
      "type": "string",
      "format": "date-time",
      "description": "ISO 8601 timestamp"
    },
    "qt_version": {
      "type": "string",
      "description": "Qt version used to generate"
    },
    "elements": {
      "type": "object",
      "patternProperties": {
        "^[a-zA-Z0-9_-]+$": {
          "type": "object",
          "properties": {
            "x": {
              "type": "number",
              "description": "X coordinate in PDF points"
            },
            "y": {
              "type": "number",
              "description": "Y coordinate in PDF points"
            },
            "page": {
              "type": "integer",
              "description": "Page number (1-indexed)"
            },
            "width": {
              "type": "number",
              "description": "Element width (optional)"
            },
            "height": {
              "type": "number",
              "description": "Element height (optional)"
            }
          },
          "required": ["x", "y", "page"]
        }
      }
    }
  },
  "required": ["source", "pdf", "generated_at", "qt_version", "elements"]
}
```

### Coordinate System

- **Origin**: Top-left corner of page (not document)
- **Units**: PDF points (1/72 inch)
- **X-axis**: Increases left to right
- **Y-axis**: Increases top to bottom
- **Page**: 1-indexed (first page is page 1, not 0)

### Accuracy Tolerance

- **High Precision Elements**: ±2 points (headings, large text)
- **Standard Elements**: ±5 points (paragraphs, links)
- **Small Elements**: ±10 points (form controls, icons)

---

## How to Use the Test Infrastructure

### Initial Setup (One-Time)

```bash
# 1. Generate baseline with Qt 4.8
./scripts/generate_baseline.sh --qt-path /path/to/qt48

# 2. Verify baseline was created
ls tests/baseline/qt48/*.pdf
ls tests/baseline/coordinates/*.json
```

### Testing a Prototype

```bash
# 1. Build prototype
cd src/lib/prototypes/prototype_a
qmake && make

# 2. Run tests
./scripts/run_tests.sh --coord-check

# 3. Review results
cat tests/output/*.json
```

### Benchmarking a Prototype

```bash
# 1. Run benchmark
./scripts/benchmark.sh --output-file tests/benchmark_prototype_a.json

# 2. Compare to baseline
jq '.tests.simple.times_ms | add / length' tests/benchmark_results.json
jq '.tests.simple.times_ms | add / length' tests/benchmark_prototype_a.json
```

### Comparing Multiple Prototypes

```bash
# Run benchmark for each prototype
./scripts/benchmark.sh --build-dir build_prototype_a --output-file benchmark_a.json
./scripts/benchmark.sh --build-dir build_prototype_b --output-file benchmark_b.json
./scripts/benchmark.sh --build-dir build_prototype_c --output-file benchmark_c.json

# Compare results
jq -s '{ "A": .[0].tests.simple.times_ms | add/length,
         "B": .[1].tests.simple.times_ms | add/length,
         "C": .[2].tests.simple.times_ms | add/length }' \
   benchmark_a.json benchmark_b.json benchmark_c.json
```

---

## Troubleshooting

### Issue: Baseline generation fails

**Symptoms**: `generate_baseline.sh` exits with error

**Solutions**:
- Verify Qt 4.8 is installed: `qmake --version`
- Check build dependencies: `make` should work
- Run with `--verbose` to see detailed error
- Try building manually: `cd build_baseline && qmake ../wkhtmltopdf.pro && make`

### Issue: Visual diff reports false positives

**Symptoms**: `run_tests.sh --visual-diff` shows differences for identical PDFs

**Solutions**:
- PDF rendering may vary slightly between systems
- Increase fuzz tolerance in `compare` command
- Use coordinate checking instead of visual diff
- Verify ImageMagick version: `compare --version`

### Issue: Coordinate extraction returns empty

**Symptoms**: `*.json` files have no `elements` data

**Solutions**:
- Coordinate extraction requires instrumentation (not yet implemented)
- Current version creates placeholder JSON files
- Implement coordinate extraction in prototype before running tests
- Manually verify coordinates using PDF inspection tools

### Issue: Benchmark results inconsistent

**Symptoms**: Times vary >20% between runs

**Solutions**:
- Increase warmup runs: `--warmup 5`
- Increase iterations: `--iterations 10`
- Close other applications (reduce CPU load)
- Disable CPU frequency scaling (Linux: `cpupower frequency-set --governor performance`)
- Run on dedicated test machine

---

## Next Steps

1. **Generate Baseline**: Run `generate_baseline.sh` (requires Qt 4.8)
2. **Implement Prototype**: Choose a prototype approach and implement
3. **Test Prototype**: Run `run_tests.sh` to validate
4. **Benchmark Prototype**: Run `benchmark.sh` to measure performance
5. **Compare Results**: Analyze accuracy and performance against success criteria
6. **Iterate**: Refine prototype based on test results

---

**Last Updated:** 2025-11-05
**Status:** Test Infrastructure Complete
**Next Milestone:** Generate Baseline (requires Qt 4.8 installation)
