#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>
#include <KDecoration3/DecorationButtonGroup>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>
#include <KPluginFactory>
#include <QIcon>
#include <QPainter>
#include <QPainterPath>
#include <QSettings>
#include <QStandardPaths>
#include <QVariantAnimation>
#include <cmath>

using namespace KDecoration3;

namespace
{
constexpr qreal TitleHeight = 42;
constexpr qreal DefaultRadius = 12;
constexpr qreal ButtonSize = 32;
constexpr int ShadowSize = 40;
constexpr int ShadowOffset = 10;
const QColor Outline(255, 255, 255, 26);

qreal frameRadius()
{
    const QSettings config(QStandardPaths::locate(QStandardPaths::ConfigLocation, QStringLiteral("kwinrc")), QSettings::IniFormat);
    return qBound(0.0, config.value(QStringLiteral("org.kde.expressive/Radius"), DefaultRadius).toReal(), 32.0);
}

std::shared_ptr<DecorationShadow> windowShadow(qreal radius)
{
    static std::weak_ptr<DecorationShadow> cache;
    static qreal cached = -1;
    if (auto ready = cache.lock(); ready && cached == radius) {
        return ready;
    }
    const int side = 2 * (ShadowSize + int(radius)) + 1;
    QImage image(side, side, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    const qreal half = side / 2.0;
    const qreal box = half - ShadowSize;
    for (int y = 0; y < side; ++y) {
        auto line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < side; ++x) {
            const qreal dx = std::max(std::abs(x + 0.5 - half) - (box - radius), 0.0);
            const qreal dy = std::max(std::abs(y + 0.5 - half) - (box - radius), 0.0);
            const qreal distance = std::max(std::hypot(dx, dy) - radius, 0.0) / ShadowSize;
            const qreal fall = std::max(1.0 - distance, 0.0);
            line[x] = qRgba(0, 0, 0, int(150 * fall * fall * fall));
        }
    }
    auto shadow = std::make_shared<DecorationShadow>();
    shadow->setPadding(QMarginsF(ShadowSize, ShadowSize - ShadowOffset, ShadowSize, ShadowSize + ShadowOffset));
    shadow->setInnerShadowRect(QRectF(half - 0.5, half - 0.5, 1, 1));
    shadow->setShadow(image);
    cache = shadow;
    cached = radius;
    return shadow;
}
}

class ExpressiveDecoration : public Decoration
{
    Q_OBJECT
public:
    explicit ExpressiveDecoration(QObject *parent, const QVariantList &args)
        : Decoration(parent, args)
    {
    }

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    QColor text() const
    {
        return window()->color(window()->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::Foreground);
    }

private:
    void relayout();

    const qreal m_radius = frameRadius();
    DecorationButtonGroup *m_left = nullptr;
    DecorationButtonGroup *m_right = nullptr;
};

class ExpressiveButton : public DecorationButton
{
    Q_OBJECT
public:
    ExpressiveButton(DecorationButtonType type, Decoration *decoration, QObject *parent)
        : DecorationButton(type, decoration, parent)
    {
        setGeometry(QRectF(0, 0, ButtonSize, ButtonSize));
        m_fade.setDuration(120);
        connect(&m_fade, &QVariantAnimation::valueChanged, this, [this] {
            update();
        });
        connect(this, &DecorationButton::hoveredChanged, this, [this](bool hovered) {
            m_fade.stop();
            m_fade.setStartValue(m_level);
            m_fade.setEndValue(hovered ? 1.0 : 0.0);
            m_fade.start();
        });
        auto window = decoration->window();
        switch (type) {
        case DecorationButtonType::Minimize:
            setVisible(window->isMinimizeable());
            connect(window, &DecoratedWindow::minimizeableChanged, this, &DecorationButton::setVisible);
            break;
        case DecorationButtonType::Maximize:
            setVisible(window->isMaximizeable());
            connect(window, &DecoratedWindow::maximizeableChanged, this, &DecorationButton::setVisible);
            break;
        case DecorationButtonType::Close:
            setVisible(window->isCloseable());
            connect(window, &DecoratedWindow::closeableChanged, this, &DecorationButton::setVisible);
            break;
        case DecorationButtonType::ContextHelp:
            setVisible(window->providesContextHelp());
            connect(window, &DecoratedWindow::providesContextHelpChanged, this, &DecorationButton::setVisible);
            break;
        case DecorationButtonType::Menu:
            connect(window, &DecoratedWindow::iconChanged, this, [this] {
                update();
            });
            break;
        default:
            break;
        }
    }

    static DecorationButton *create(DecorationButtonType type, Decoration *decoration, QObject *parent)
    {
        return new ExpressiveButton(type, decoration, parent);
    }

    void paint(QPainter *painter, const QRectF &) override
    {
        m_level = m_fade.state() == QVariantAnimation::Running ? m_fade.currentValue().toReal() : (isHovered() ? 1.0 : 0.0);
        const QRectF area = geometry();
        const bool close = type() == DecorationButtonType::Close;
        QColor ink = static_cast<ExpressiveDecoration *>(decoration())->text();
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing);
        if (type() == DecorationButtonType::Menu) {
            decoration()->window()->icon().paint(painter, QRectF(area.center() - QPointF(9, 9), QSizeF(18, 18)).toRect());
            painter->restore();
            return;
        }
        QColor fill = close ? QColor(0xff, 0x6d, 0x6d) : QColor(255, 255, 255, isPressed() ? 52 : 30);
        if (isChecked() && !close && type() != DecorationButtonType::Maximize) {
            painter->setBrush(QColor(0x34, 0x32, 0x4f));
            painter->setPen(Qt::NoPen);
            painter->drawEllipse(area.adjusted(1, 1, -1, -1));
        }
        if (m_level > 0.0) {
            fill.setAlphaF(fill.alphaF() * m_level);
            painter->setPen(Qt::NoPen);
            painter->setBrush(fill);
            painter->drawEllipse(area.adjusted(1, 1, -1, -1));
        }
        if (close && m_level > 0.5) {
            ink = QColor(0x2a, 0x08, 0x08);
        }
        const QPointF c(std::floor(area.center().x()) + 0.5, std::floor(area.center().y()) + 0.5);
        painter->setPen(QPen(ink, 1.4, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        painter->setBrush(Qt::NoBrush);
        switch (type()) {
        case DecorationButtonType::Close:
            painter->drawLine(c + QPointF(-4.5, -4.5), c + QPointF(4.5, 4.5));
            painter->drawLine(c + QPointF(4.5, -4.5), c + QPointF(-4.5, 4.5));
            break;
        case DecorationButtonType::Maximize:
            if (isChecked()) {
                painter->drawRoundedRect(QRectF(c + QPointF(-5, -2.5), QSizeF(7.5, 7.5)), 1.6, 1.6);
                painter->drawPolyline(QPolygonF({c + QPointF(-2.5, -5), c + QPointF(5, -5), c + QPointF(5, 2.5)}));
            } else {
                painter->drawRoundedRect(QRectF(c + QPointF(-4.5, -4.5), QSizeF(9, 9)), 1.6, 1.6);
            }
            break;
        case DecorationButtonType::Minimize:
            painter->drawLine(c + QPointF(-4.5, 0), c + QPointF(4.5, 0));
            break;
        case DecorationButtonType::KeepAbove:
            painter->drawPolyline(QPolygonF({c + QPointF(-4.5, 2), c + QPointF(0, -2.5), c + QPointF(4.5, 2)}));
            break;
        case DecorationButtonType::KeepBelow:
        case DecorationButtonType::ApplicationMenu:
            painter->drawPolyline(QPolygonF({c + QPointF(-4.5, -2), c + QPointF(0, 2.5), c + QPointF(4.5, -2)}));
            break;
        case DecorationButtonType::OnAllDesktops:
            painter->drawEllipse(c, 3.5, 3.5);
            break;
        case DecorationButtonType::Shade:
            painter->drawLine(c + QPointF(-4.5, -3), c + QPointF(4.5, -3));
            painter->drawPolyline(QPolygonF({c + QPointF(-3, 3.5), c + QPointF(0, 0.5), c + QPointF(3, 3.5)}));
            break;
        case DecorationButtonType::ContextHelp:
            painter->drawText(area, Qt::AlignCenter, QStringLiteral("?"));
            break;
        default:
            break;
        }
        painter->restore();
    }

private:
    QVariantAnimation m_fade;
    qreal m_level = 0.0;
};

bool ExpressiveDecoration::init()
{
    m_left = new DecorationButtonGroup(DecorationButtonGroup::Position::Left, this, &ExpressiveButton::create);
    m_right = new DecorationButtonGroup(DecorationButtonGroup::Position::Right, this, &ExpressiveButton::create);
    m_left->setSpacing(4);
    m_right->setSpacing(4);

    auto win = window();
    const auto repaint = [this] {
        update();
    };
    const auto layout = [this] {
        relayout();
    };
    connect(win, &DecoratedWindow::widthChanged, this, layout);
    connect(win, &DecoratedWindow::heightChanged, this, layout);
    connect(win, &DecoratedWindow::maximizedChanged, this, layout);
    connect(win, &DecoratedWindow::adjacentScreenEdgesChanged, this, layout);
    connect(win, &DecoratedWindow::shadedChanged, this, layout);
    connect(win, &DecoratedWindow::captionChanged, this, repaint);
    connect(win, &DecoratedWindow::activeChanged, this, repaint);
    connect(win, &DecoratedWindow::iconChanged, this, repaint);
    connect(win, &DecoratedWindow::paletteChanged, this, repaint);
    connect(settings().get(), &DecorationSettings::fontChanged, this, repaint);
    connect(settings().get(), &DecorationSettings::decorationButtonsLeftChanged, this, layout);
    connect(settings().get(), &DecorationSettings::decorationButtonsRightChanged, this, layout);

    setShadow(windowShadow(m_radius));
    relayout();
    return true;
}

void ExpressiveDecoration::relayout()
{
    const bool flat = window()->isMaximized();
    const qreal radius = flat ? 0 : m_radius;
    setBorders(QMarginsF(0, TitleHeight, 0, 0));
    setResizeOnlyBorders(flat ? QMarginsF() : QMarginsF(8, 4, 8, 8));
    setTitleBar(QRectF(0, 0, size().width(), TitleHeight));
    setBorderRadius(BorderRadius(radius));
    setBorderOutline(flat ? BorderOutline() : BorderOutline(1, Outline, BorderRadius(radius)));
    setOpaque(false);

    const qreal top = (TitleHeight - ButtonSize) / 2;
    m_left->setPos(QPointF(12, top));
    m_right->setPos(QPointF(size().width() - m_right->geometry().width() - (flat ? 8 : 12), top));
    update();
}

void ExpressiveDecoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    auto win = window();
    const QRectF bar(0, 0, size().width(), TitleHeight);
    const QColor back = win->color(win->isActive() ? ColorGroup::Active : ColorGroup::Inactive, ColorRole::TitleBar);
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(back);
    if (win->isMaximized()) {
        painter->drawRect(bar);
    } else if (win->isShaded()) {
        painter->drawRoundedRect(bar, TitleHeight / 2, TitleHeight / 2);
    } else {
        QPainterPath path;
        path.moveTo(0, TitleHeight);
        path.lineTo(0, m_radius);
        path.arcTo(QRectF(0, 0, 2 * m_radius, 2 * m_radius), 180, -90);
        path.lineTo(bar.width() - m_radius, 0);
        path.arcTo(QRectF(bar.width() - 2 * m_radius, 0, 2 * m_radius, 2 * m_radius), 90, -90);
        path.lineTo(bar.width(), TitleHeight);
        path.closeSubpath();
        painter->drawPath(path);
    }

    qreal x = m_left->buttons().isEmpty() ? 18 : m_left->geometry().right() + 10;
    if (m_left->buttons().isEmpty() && !win->icon().isNull()) {
        win->icon().paint(painter, QRect(int(x), int((TitleHeight - 18) / 2), 18, 18));
        x += 28;
    }
    QFont font = settings()->font();
    font.setWeight(QFont::Medium);
    painter->setFont(font);
    painter->setPen(text());
    const QRectF space(x, 0, m_right->geometry().left() - x - 12, TitleHeight);
    painter->drawText(space, Qt::AlignLeft | Qt::AlignVCenter | Qt::TextSingleLine,
                      QFontMetricsF(font).elidedText(win->caption(), Qt::ElideMiddle, space.width()));
    painter->restore();

    m_left->paint(painter, repaintArea);
    m_right->paint(painter, repaintArea);
}

K_PLUGIN_FACTORY_WITH_JSON(ExpressiveDecorationFactory, "expressive.json", registerPlugin<ExpressiveDecoration>();)

#include "expressive.moc"
