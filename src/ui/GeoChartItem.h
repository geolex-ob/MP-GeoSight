#pragma once

#include <QQuickPaintedItem>
#include <QVariantList>
#include <QColor>
#include <QVector>
#include <QRectF>
#include <QPointF>
#include <QSizeF>
#include <QtGlobal>

#include "core/DataStore.h"

struct Marker {
    int id = -1;
    double t = 0;
    int sensor = 0;
    double value = 0;
    QColor color;
    bool ruler = false;
};

class GeoChartItem : public QQuickPaintedItem
{
    Q_OBJECT
    Q_PROPERTY(DataStore* store READ store WRITE setStore NOTIFY storeChanged)
    Q_PROPERTY(QVariantList traces READ traces WRITE setTraces NOTIFY paramsChanged)
    Q_PROPERTY(int windowSeconds READ windowSeconds WRITE setWindowSeconds NOTIFY paramsChanged)
    Q_PROPERTY(int offsetSeconds READ offsetSeconds WRITE setOffsetSeconds NOTIFY paramsChanged)
    Q_PROPERTY(double staleSeconds READ staleSeconds WRITE setStaleSeconds NOTIFY paramsChanged)
    double staleSeconds() const { return m_staleSec; }
    void setStaleSeconds(double v) { if (qFuzzyCompare(m_staleSec, v)) return; m_staleSec = v; update(); }
    double m_staleSec = 120.0;
    Q_PROPERTY(bool logScale READ logScale WRITE setLogScale NOTIFY paramsChanged)
    Q_PROPERTY(double sharedMin READ sharedMin WRITE setSharedMin NOTIFY paramsChanged)
    Q_PROPERTY(double sharedMax READ sharedMax WRITE setSharedMax NOTIFY paramsChanged)
    Q_PROPERTY(int highlightComment READ highlightComment WRITE setHighlightComment NOTIFY paramsChanged)
    Q_PROPERTY(QVariantList comments READ comments WRITE setComments NOTIFY paramsChanged)
    Q_PROPERTY(int fontPx READ fontPx WRITE setFontPx NOTIFY paramsChanged)
    // ЛИНЕЙКИ: список моментов времени, без ограничения количества
    Q_PROPERTY(QVariantList rulerTimes READ rulerTimes WRITE setRulerTimes NOTIFY paramsChanged)

public:
    explicit GeoChartItem(QQuickItem *parent = nullptr);
    void paint(QPainter *p) override;

    DataStore *store() const { return m_store; }
    Q_PROPERTY(int columnIndex READ columnIndex WRITE setColumnIndex)
    Q_PROPERTY(int selectionRevision READ selectionRevision NOTIFY selectionChanged)
    Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
    int selectionRevision() const { return s_selRev; }
    bool hasSelection() const { return s_selT1 >= 0 && s_selT2 >= 0; }
    Q_INVOKABLE void beginSelection(double y);
    Q_INVOKABLE void updateSelection(double y);
    Q_INVOKABLE void endSelection();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE QVariantList selectionAverages() const;
    Q_INVOKABLE QString selectionLabel() const;
    int m_selRev = 0;
    double m_selT1 = -1, m_selT2 = -1;
    bool m_selecting = false;
    int m_columnIndex = 0;
    bool m_hasColIndex = false;
    int columnIndex() const { return m_columnIndex; }
    void setColumnIndex(int v);
    ~GeoChartItem() override;
    static double s_selT1, s_selT2;
    static int s_selRev, s_selSrc;
    static QVector<GeoChartItem *> s_all;
    static int selColCount();
    static void selRefresh();
    static int selTargetCol();
    QRectF m_okRect;
    int m_dragComment = -1;
protected:
    void componentComplete() override;
    bool eventFilter(QObject *obj, QEvent *ev) override;
public:
    void setStore(DataStore *s);

    QVariantList traces() const { return m_traces; }
    void setTraces(const QVariantList &v);

    int windowSeconds() const { return m_window; }
    void setWindowSeconds(int v);

    int offsetSeconds() const { return m_offset; }
    void setOffsetSeconds(int v);

    bool logScale() const { return m_log; }
    void setLogScale(bool v);

    double sharedMin() const { return m_sharedMin; }
    void setSharedMin(double v);

    double sharedMax() const { return m_sharedMax; }
    void setSharedMax(double v);

    int highlightComment() const { return m_hlComment; }
    void setHighlightComment(int id);

    QVariantList comments() const { return m_comments; }
    void setComments(const QVariantList &v);

    int fontPx() const { return m_fontPx; }
    void setFontPx(int px);

    QVariantList rulerTimes() const;
    void setRulerTimes(const QVariantList &v);

    // индекс линейки под курсором или -1
    Q_INVOKABLE int rulerIndexAt(double y) const;
    Q_INVOKABLE void clearRulers();

    Q_INVOKABLE int  markerAt(double x, double y) const;
    Q_INVOKABLE void moveMarker(int id, double t);
    Q_INVOKABLE void addMarkerAt(double x, double y, int preferredSensor);
    Q_INVOKABLE bool removeMarkerAt(double x, double y);

    Q_INVOKABLE int commentAt(double x, double y) const;
    Q_INVOKABLE QVariantList commentCoords(double x, double y) const;

signals:
    void selectionChanged();
    void requestMoveComment(int id, double t, double yFrac);
    void storeChanged();
    void paramsChanged();

protected:
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

private:
    void syncTextureSize();
    void rebuildRuler();
    double xOf(double v, double lo, double hi, double padL, double pw) const;
    void traceRange(int sensor, double &lo, double &hi) const;
    double sampleAt(int sensor, double t) const;
    QRectF commentBox(const QVariantMap &cm, double padL, double padT,
                      double pw, double ph, double tStart, double &cx, double &cy) const;

                      DataStore *m_store = nullptr;
                      QVariantList m_traces;
                      QVariantList m_comments;
                      QVector<Marker> m_markers;
                      QVector<double> m_rulerTimes;
                      int m_window = 900;
                      int m_offset = 0;
                      bool m_log = false;
                      double m_sharedMin = 0;
                      double m_sharedMax = 100;
                      int m_hlComment = -1;
                      int m_fontPx = 9;
                      int m_nextMarkerId = 1;
};
