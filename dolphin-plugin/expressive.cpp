#include <KOverlayIconPlugin>

#include <QAbstractItemDelegate>
#include <QAbstractItemView>
#include <QApplication>
#include <QCursor>
#include <QDockWidget>
#include <QEvent>
#include <QPainter>
#include <QPointer>
#include <QStyle>
#include <QStyleOption>

class PlacesDelegate : public QAbstractItemDelegate
{
public:
    PlacesDelegate(QAbstractItemView *view, QAbstractItemDelegate *inner)
        : QAbstractItemDelegate(view)
        , m_view(view)
        , m_inner(inner)
    {
        connect(inner, &QAbstractItemDelegate::sizeHintChanged, this, &QAbstractItemDelegate::sizeHintChanged);
    }

    void paint(QPainter *painter, const QStyleOptionViewItem &option, const QModelIndex &index) const override
    {
        if (!m_inner) {
            return;
        }
        QStyleOptionViewItem panel = option;
        panel.rect.setTop(panel.rect.bottom() + 1 - rowHeight(option, index));
        if (panel.state & QStyle::State_MouseOver) {
            const QPoint cursor = m_view->viewport()->mapFromGlobal(QCursor::pos());
            if (cursor.y() < panel.rect.top()) {
                panel.state &= ~QStyle::State_MouseOver;
            }
        }
        QApplication::style()->drawPrimitive(QStyle::PE_PanelItemViewItem, &panel, painter);

        QStyleOptionViewItem content = option;
        content.state &= ~QStyle::State_MouseOver;
        content.rect.setWidth(content.rect.width() - Shift);
        painter->save();
        painter->translate(Shift, 0);
        m_inner->paint(painter, content, index);
        painter->restore();
    }

    QSize sizeHint(const QStyleOptionViewItem &option, const QModelIndex &index) const override
    {
        return m_inner ? m_inner->sizeHint(option, index) : QSize();
    }

    bool helpEvent(QHelpEvent *event, QAbstractItemView *view, const QStyleOptionViewItem &option, const QModelIndex &index) override
    {
        return m_inner && m_inner->helpEvent(event, view, option, index);
    }

    bool editorEvent(QEvent *event, QAbstractItemModel *model, const QStyleOptionViewItem &option, const QModelIndex &index) override
    {
        return m_inner && m_inner->editorEvent(event, model, option, index);
    }

private:
    static constexpr int Shift = 6;

    int rowHeight(const QStyleOptionViewItem &option, const QModelIndex &index) const
    {
        int height = option.rect.height();
        for (int row = 0; row < index.model()->rowCount(); ++row) {
            const int hint = m_inner->sizeHint(option, index.model()->index(row, 0)).height();
            if (hint > 0) {
                height = qMin(height, hint);
            }
        }
        return height;
    }

    QAbstractItemView *m_view;
    QPointer<QAbstractItemDelegate> m_inner;
};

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
        } else if (widget->inherits("KFilePlacesView") && !widget->property("expressivePadding").toBool()) {
            auto view = static_cast<QAbstractItemView *>(widget);
            if (view->itemDelegate()) {
                view->setProperty("expressivePadding", true);
                view->setItemDelegate(new PlacesDelegate(view, view->itemDelegate()));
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
