# Phase 0 Prototype Implementation Plans

This document provides detailed architecture and implementation guidance for the three QWebPrinter prototype approaches being evaluated in Phase 0.

## Overview

Three distinct prototypes will be developed and evaluated:

- **Prototype A: Direct QWebPrinter Integration** - Full replacement of QPrinter with QWebPrinter
- **Prototype B: Hybrid QPrinter/QWebPrinter** - Use QWebPrinter for coordinates, QPrinter for final rendering
- **Prototype C: Minimal Instrumentation** - Add coordinate tracking to existing QPrinter implementation

Each prototype targets the same goal: achieving 90%+ element position accuracy with <50% performance overhead.

---

## Prototype A: Direct QWebPrinter Integration

### Concept

Completely replace QPrinter with QWebPrinter throughout the conversion pipeline. QWebPrinter provides native `elementLocation()` API for element position tracking.

### Architecture

```
HTML Input
    ↓
QWebEngine (load & render)
    ↓
QWebPrinter (render to PDF)
    ├─ elementLocation() API → Element coordinates
    └─ PDF output
```

### Implementation Location

`src/lib/prototypes/prototype_a/`

### Key Components

#### 1. QWebPrinter Wrapper Class

```cpp
// File: src/lib/prototypes/prototype_a/qwebprinter_wrapper.hh
#ifndef QWEBPRINTER_WRAPPER_HH
#define QWEBPRINTER_WRAPPER_HH

#include <QWebEnginePage>
#include <QWebPrinter>  // Hypothetical Qt API
#include <QString>
#include <QPointF>
#include <QMap>

class QWebPrinterWrapper : public QObject {
    Q_OBJECT

public:
    QWebPrinterWrapper();
    ~QWebPrinterWrapper();

    // Load HTML content
    bool loadHtml(const QString& html, const QUrl& baseUrl = QUrl());

    // Generate PDF with element tracking
    bool generatePdf(const QString& outputPath);

    // Get element coordinates by ID
    QPointF getElementPosition(const QString& elementId);

    // Get all tracked elements
    QMap<QString, QPointF> getAllElementPositions();

private slots:
    void onLoadFinished(bool success);
    void onPrintingFinished(bool success);

private:
    QWebEnginePage* page;
    QWebPrinter* printer;  // Hypothetical
    QMap<QString, QPointF> elementPositions;

    void extractElementPositions();
};

#endif // QWEBPRINTER_WRAPPER_HH
```

#### 2. Element Position Extraction

```cpp
// File: src/lib/prototypes/prototype_a/qwebprinter_wrapper.cc
void QWebPrinterWrapper::extractElementPositions() {
    // This is the critical function that uses QWebPrinter::elementLocation()
    // NOTE: Actual API depends on Qt version and availability

    // Hypothetical implementation:
    QStringList elementIds = getTrackedElementIds();

    for (const QString& id : elementIds) {
        // QWebPrinter should provide this API
        QPointF pos = printer->elementLocation(id);
        elementPositions[id] = pos;
    }
}

QStringList QWebPrinterWrapper::getTrackedElementIds() {
    // Query the page for elements with IDs
    // Use runJavaScript to find all elements with id attributes
    QStringList ids;

    // JavaScript to extract element IDs
    QString js = R"(
        (function() {
            var elements = document.querySelectorAll('[id]');
            var ids = [];
            for (var i = 0; i < elements.length; i++) {
                ids.push(elements[i].id);
            }
            return ids;
        })();
    )";

    // Execute synchronously (or async with callback)
    page->runJavaScript(js, [&ids](const QVariant& result) {
        ids = result.toStringList();
    });

    return ids;
}
```

#### 3. Integration with Existing Converter

```cpp
// File: src/lib/prototypes/prototype_a/pdf_converter_qwebprinter.cc
// Adapted from existing PdfConverter class

bool PdfConverterQWebPrinter::convert() {
    QWebPrinterWrapper printer;

    // Load HTML
    if (!printer.loadHtml(htmlContent, baseUrl)) {
        emit error("Failed to load HTML");
        return false;
    }

    // Generate PDF
    if (!printer.generatePdf(outputPath)) {
        emit error("Failed to generate PDF");
        return false;
    }

    // Extract element positions
    elementPositions = printer.getAllElementPositions();

    // Post-process PDF with element positions
    if (!embedElementData()) {
        emit warning("Failed to embed element data");
    }

    emit finished(true);
    return true;
}
```

### Advantages

1. **Clean Architecture**: Uses Qt's native APIs as intended
2. **Simplicity**: Single rendering pass
3. **Maintainability**: Follows Qt patterns
4. **Performance**: Single pass should be fast

### Disadvantages

1. **API Availability**: QWebPrinter may not exist or have elementLocation()
2. **Qt Version Dependency**: May require Qt 5.x (not available in Qt 4.8)
3. **Documentation**: Limited examples and documentation

### Testing Strategy

1. Verify QWebPrinter availability in target Qt version
2. Test elementLocation() API with simple HTML
3. Validate coordinate accuracy against ground truth
4. Measure performance overhead vs baseline
5. Test on all 8 HTML test files

### Expected Accuracy

- **Target**: 90%+ elements within 5 pixels
- **Reality**: Depends entirely on QWebPrinter implementation quality
- **Risk**: API may not exist or may be inaccurate

### Expected Performance

- **Target**: <50% overhead
- **Reality**: Single-pass should be fast (~10-20% overhead expected)
- **Risk**: First-time PDF rendering may have overhead

---

## Prototype B: Hybrid QPrinter/QWebPrinter

### Concept

Use QWebPrinter ONLY for element position extraction, then use proven QPrinter for actual PDF rendering. Best of both worlds approach.

### Architecture

```
HTML Input
    ↓
QWebEngine (load once)
    ├─ Branch 1: QWebPrinter → Extract element coordinates
    └─ Branch 2: QPrinter → Generate actual PDF
    ↓
Merge: Inject coordinates into PDF
```

### Implementation Location

`src/lib/prototypes/prototype_b/`

### Key Components

#### 1. Dual-Path Renderer

```cpp
// File: src/lib/prototypes/prototype_b/hybrid_renderer.hh
#ifndef HYBRID_RENDERER_HH
#define HYBRID_RENDERER_HH

#include <QWebEnginePage>
#include <QWebPrinter>
#include <QPrinter>
#include <QString>
#include <QMap>

class HybridRenderer : public QObject {
    Q_OBJECT

public:
    HybridRenderer();
    ~HybridRenderer();

    bool loadHtml(const QString& html, const QUrl& baseUrl = QUrl());
    bool render(const QString& outputPath);

    QMap<QString, QPointF> getElementPositions() const;

private:
    QWebEnginePage* page;

    // Path 1: Extract coordinates
    QWebPrinter* coordinateExtractor;
    QMap<QString, QPointF> elementPositions;

    // Path 2: Generate PDF
    QPrinter* pdfGenerator;

    bool extractCoordinates();
    bool generatePdf(const QString& outputPath);
    bool injectCoordinates(const QString& pdfPath);
};

#endif // HYBRID_RENDERER_HH
```

#### 2. Coordinate Extraction (QWebPrinter Path)

```cpp
// File: src/lib/prototypes/prototype_b/hybrid_renderer.cc
bool HybridRenderer::extractCoordinates() {
    // Use QWebPrinter to extract coordinates without generating final PDF
    coordinateExtractor = new QWebPrinter();

    // Configure for coordinate extraction only (if API supports it)
    coordinateExtractor->setOutputFormat(QWebPrinter::MemoryBuffer);

    // Print to memory buffer (don't save file)
    page->print(coordinateExtractor, [this](bool success) {
        if (success) {
            // Extract element positions using elementLocation()
            QStringList ids = getElementIds();
            for (const QString& id : ids) {
                QPointF pos = coordinateExtractor->elementLocation(id);
                elementPositions[id] = pos;
            }
        }
    });

    return !elementPositions.isEmpty();
}
```

#### 3. PDF Generation (QPrinter Path)

```cpp
bool HybridRenderer::generatePdf(const QString& outputPath) {
    // Use proven QPrinter for actual PDF generation
    pdfGenerator = new QPrinter(QPrinter::HighResolution);
    pdfGenerator->setOutputFormat(QPrinter::PdfFormat);
    pdfGenerator->setOutputFileName(outputPath);

    // Render page using existing proven code
    QPainter painter(pdfGenerator);
    page->render(&painter);
    painter.end();

    return QFile::exists(outputPath);
}
```

#### 4. Coordinate Injection

```cpp
bool HybridRenderer::injectCoordinates(const QString& pdfPath) {
    // Post-process PDF to inject element position data
    // This may use PDF libraries like PoDoFo or QPdf

    // For links: add PDF link annotations
    // For forms: add PDF form field annotations
    // For TOC: add PDF outline entries

    // Example (pseudocode):
    PdfDocument pdf(pdfPath);
    for (auto it = elementPositions.begin(); it != elementPositions.end(); ++it) {
        QString id = it.key();
        QPointF pos = it.value();

        if (isLink(id)) {
            pdf.addLinkAnnotation(id, pos);
        } else if (isFormField(id)) {
            pdf.addFormField(id, pos);
        }
    }
    pdf.save();

    return true;
}
```

### Advantages

1. **Fallback Safety**: Uses proven QPrinter for actual PDF generation
2. **Accuracy**: QWebPrinter coordinates + QPrinter quality
3. **Risk Mitigation**: If QWebPrinter fails, QPrinter still works
4. **Incremental Migration**: Can phase in QWebPrinter gradually

### Disadvantages

1. **Complexity**: Two rendering paths to maintain
2. **Performance**: Two passes may have overhead
3. **Coordination**: Must ensure coordinate systems match
4. **Memory**: May require loading page twice

### Testing Strategy

1. Verify both QPrinter and QWebPrinter work independently
2. Test coordinate extraction accuracy
3. Test PDF generation quality
4. Validate coordinate injection correctness
5. Measure two-pass performance overhead

### Expected Accuracy

- **Target**: 95%+ (best of both worlds)
- **Reality**: Depends on coordinate system alignment
- **Risk**: Coordinate mismatch between QPrinter and QWebPrinter

### Expected Performance

- **Target**: <50% overhead (optimistic)
- **Reality**: ~40-60% overhead (two passes, but lighter second pass)
- **Risk**: Memory usage may double

---

## Prototype C: Minimal Instrumentation

### Concept

Keep existing QPrinter-based implementation, but add minimal coordinate tracking hooks using JavaScript injection and heuristics.

### Architecture

```
HTML Input
    ↓
Inject JavaScript tracker code
    ↓
QWebEngine (load & render)
    ↓
QPrinter (render to PDF)
    ├─ JavaScript callback → Element coordinates
    └─ Heuristic mapping → PDF coordinates
```

### Implementation Location

`src/lib/prototypes/prototype_c/`

### Key Components

#### 1. JavaScript Coordinate Tracker

```javascript
// File: src/lib/prototypes/prototype_c/element_tracker.js
(function() {
    window.__elementTracker = {
        positions: {},

        trackElement: function(element) {
            if (!element.id) return;

            var rect = element.getBoundingClientRect();
            var scrollTop = window.pageYOffset || document.documentElement.scrollTop;
            var scrollLeft = window.pageXOffset || document.documentElement.scrollLeft;

            this.positions[element.id] = {
                x: rect.left + scrollLeft,
                y: rect.top + scrollTop,
                width: rect.width,
                height: rect.height,
                page: Math.floor((rect.top + scrollTop) / 1056)  // Assume A4: 842pt height + margins
            };
        },

        trackAll: function() {
            var elements = document.querySelectorAll('[id]');
            for (var i = 0; i < elements.length; i++) {
                this.trackElement(elements[i]);
            }
        },

        getPositions: function() {
            return JSON.stringify(this.positions);
        }
    };

    // Track all elements after page load
    window.addEventListener('load', function() {
        window.__elementTracker.trackAll();
    });
})();
```

#### 2. JavaScript Injection Wrapper

```cpp
// File: src/lib/prototypes/prototype_c/js_instrumented_converter.hh
#ifndef JS_INSTRUMENTED_CONVERTER_HH
#define JS_INSTRUMENTED_CONVERTER_HH

#include <QWebEnginePage>
#include <QPrinter>
#include <QString>
#include <QMap>

class JSInstrumentedConverter : public QObject {
    Q_OBJECT

public:
    JSInstrumentedConverter();
    ~JSInstrumentedConverter();

    bool loadHtml(const QString& html, const QUrl& baseUrl = QUrl());
    bool convert(const QString& outputPath);

    QMap<QString, QPointF> getElementPositions() const;

private:
    QWebEnginePage* page;
    QPrinter* printer;
    QMap<QString, QPointF> elementPositions;

    void injectTrackingScript();
    void extractPositionsFromJS();
    QPointF browserToPdfCoordinates(const QPointF& browserPos);
};

#endif // JS_INSTRUMENTED_CONVERTER_HH
```

#### 3. Coordinate Extraction

```cpp
// File: src/lib/prototypes/prototype_c/js_instrumented_converter.cc
void JSInstrumentedConverter::injectTrackingScript() {
    // Load tracking JavaScript
    QFile jsFile(":/prototypes/prototype_c/element_tracker.js");
    if (!jsFile.open(QIODevice::ReadOnly)) {
        qWarning() << "Failed to load tracking script";
        return;
    }
    QString jsCode = QString::fromUtf8(jsFile.readAll());

    // Inject into page
    page->runJavaScript(jsCode);
}

void JSInstrumentedConverter::extractPositionsFromJS() {
    // Extract positions after page load
    page->runJavaScript("window.__elementTracker.getPositions()",
        [this](const QVariant& result) {
            QString json = result.toString();
            QJsonDocument doc = QJsonDocument::fromJson(json.toUtf8());
            QJsonObject positions = doc.object();

            for (auto it = positions.begin(); it != positions.end(); ++it) {
                QString id = it.key();
                QJsonObject pos = it.value().toObject();

                qreal browserX = pos["x"].toDouble();
                qreal browserY = pos["y"].toDouble();

                // Convert browser coordinates to PDF coordinates
                QPointF pdfPos = browserToPdfCoordinates(QPointF(browserX, browserY));
                elementPositions[id] = pdfPos;
            }
        });
}
```

#### 4. Coordinate Mapping

```cpp
QPointF JSInstrumentedConverter::browserToPdfCoordinates(const QPointF& browserPos) {
    // This is the critical mapping function
    // Must account for:
    // - Browser DPI vs PDF DPI (typically 96 vs 72)
    // - Page margins
    // - Header/footer heights
    // - Zoom levels

    qreal dpiRatio = 72.0 / 96.0;  // PDF points per browser pixel
    qreal marginLeft = printer->pageLayout().margins(QPageLayout::Point).left();
    qreal marginTop = printer->pageLayout().margins(QPageLayout::Point).top();

    qreal pdfX = (browserPos.x() * dpiRatio) + marginLeft;
    qreal pdfY = (browserPos.y() * dpiRatio) + marginTop;

    return QPointF(pdfX, pdfY);
}
```

### Advantages

1. **Minimal Changes**: Builds on existing QPrinter code
2. **No API Dependencies**: Uses standard JavaScript APIs
3. **Control**: Full control over tracking logic
4. **Flexibility**: Easy to adjust mapping heuristics

### Disadvantages

1. **Mapping Complexity**: Browser-to-PDF coordinate conversion is error-prone
2. **Accuracy Risk**: Heuristics may not work for all layouts
3. **Maintenance**: Custom tracking code to maintain
4. **Edge Cases**: Complex CSS may break assumptions

### Testing Strategy

1. Validate JavaScript extraction on all test files
2. Calibrate browser-to-PDF coordinate mapping
3. Test on complex layouts (floats, absolute positioning, etc.)
4. Measure accuracy against ground truth
5. Identify and document edge cases

### Expected Accuracy

- **Target**: 85%+ (lower than other approaches)
- **Reality**: Highly dependent on mapping calibration
- **Risk**: Complex layouts may reduce accuracy to 70-80%

### Expected Performance

- **Target**: <20% overhead (single pass + lightweight JS)
- **Reality**: ~15-25% overhead (JavaScript execution is fast)
- **Risk**: Large DOMs may slow JavaScript extraction

---

## Comparison Matrix

| Aspect | Prototype A | Prototype B | Prototype C |
|--------|-------------|-------------|-------------|
| **Accuracy Target** | 90%+ | 95%+ | 85%+ |
| **Performance Target** | <20% overhead | <50% overhead | <20% overhead |
| **Implementation Complexity** | Medium | High | Low-Medium |
| **API Dependencies** | QWebPrinter API | QWebPrinter + PDF lib | None (JavaScript only) |
| **Risk Level** | High (API may not exist) | Medium (coordination complexity) | Medium (mapping accuracy) |
| **Maintenance Burden** | Low (uses Qt APIs) | Medium (two paths) | Medium (custom logic) |
| **Qt 4 Backport** | Hard (no QWebPrinter) | Hard | Easy (JS works everywhere) |

---

## Testing Approach for All Prototypes

### Test HTML Corpus

All prototypes will be tested on the same 8 HTML files:

1. **simple.html** - Baseline functionality
2. **links.html** - Link position accuracy
3. **forms.html** - Form field positioning
4. **multipage.html** - Page number determination
5. **headers-footers.html** - Header/footer height handling
6. **toc.html** - Heading position tracking
7. **complex-layout.html** - Complex CSS layouts
8. **edge-cases.html** - Edge case handling

### Accuracy Measurement

For each test file and prototype:

1. Extract element positions for all elements with IDs
2. Compare to ground truth baseline (Qt 4.8 + manual verification)
3. Calculate accuracy as `% of elements within 5 pixels of expected`
4. Identify specific failure cases

### Performance Measurement

For each test file and prototype:

1. Measure conversion time (average of 5 runs after 2 warmup runs)
2. Measure memory usage (peak RSS)
3. Compare to QPrinter baseline
4. Calculate overhead percentage

### Success Criteria (Per Prototype)

- **PASS**: Accuracy ≥90%, Performance overhead ≤50%
- **CONDITIONAL**: Accuracy 80-90% OR Performance overhead 50-100%
- **FAIL**: Accuracy <80% OR Performance overhead >100%

At least ONE prototype must achieve PASS for Phase 0 to succeed.

---

## Implementation Timeline

### Week 2: Prototype A (Direct QWebPrinter)
- Day 1-2: Verify QWebPrinter API availability
- Day 3-4: Implement wrapper class
- Day 5: Test on simple.html and links.html

### Week 3: Prototype B (Hybrid)
- Day 1-2: Implement dual-path architecture
- Day 3-4: Coordinate extraction and PDF generation
- Day 5: Test on simple.html and multipage.html

### Week 4: Prototype C (JavaScript Instrumentation)
- Day 1-2: Implement JavaScript tracker
- Day 3-4: Calibrate coordinate mapping
- Day 5: Test on simple.html and complex-layout.html

### Week 5: Full Testing
- All prototypes tested on all 8 HTML files
- Results documented

### Week 6: Analysis & Decision
- Compare results
- Make GO/NO-GO decision
- Document selected approach

---

## Next Steps

1. **Choose starting prototype**: Recommend Prototype C (lowest risk, no API dependencies)
2. **Set up development environment**: Ensure Qt and build tools ready
3. **Create prototype directory structure**: `src/lib/prototypes/prototype_[a|b|c]/`
4. **Begin implementation**: Start with simplest test case (simple.html)
5. **Iterate rapidly**: Aim for working prototype within 1 week

---

**Last Updated:** 2025-11-05
**Status:** Ready for Week 2 Implementation
**Next Milestone:** Prototype A completion by end of Week 2
