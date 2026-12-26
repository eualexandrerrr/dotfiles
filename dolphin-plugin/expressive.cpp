#include <KOverlayIconPlugin>

#include <QApplication>
#include <QDockWidget>
#include <QEvent>
#include <QPointer>

class Padding : public QObject
{
public:
    explicit Padding(QObject *parent)
        : QObject(parent)
    {
        qApp->installEventFilter(this);
        const auto widgets = QApplication::allWidgets();
        for (QWidget *widget : widgets) {
            apply(widget);
        }
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        if (event->type() == QEvent::Polish || event->type() == QEvent::Show) {
            if (auto widget = qobject_cast<QWidget *>(object)) {
                apply(widget);
            }
        }
        return false;
    }

private:
    void apply(QWidget *widget)
    {
        if (auto dock = qobject_cast<QDockWidget *>(widget)) {
            const QMargins margins(10, 8, 6, 8);
            if (dock->contentsMargins() != margins) {
                dock->setContentsMargins(margins);
            }
        }
    }
};

class ExpressivePadding : public KOverlayIconPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.kde.overlayicon.expressive" FILE "expressive.json")

public:
    ExpressivePadding()
    {
        static QPointer<Padding> padding;
        if (!padding && qobject_cast<QApplication *>(qApp) && QCoreApplication::applicationName() == QLatin1String("dolphin")) {
            padding = new Padding(qApp);
        }
    }

    QStringList getOverlays(const QUrl &) override
    {
        return {};
    }
};

#include "expressive.moc"
