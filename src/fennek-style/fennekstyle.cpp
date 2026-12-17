// Fennek OS widget style ("Fennek"): Breeze, with Fennek's own buttons, drop-downs, text boxes, tick boxes, sliders, progress bars and menus (button() and below; Qt Quick windows
// paint theirs through this style too, so every window matches), plus classic-desktop habits. The mouse wheel over a
// drop-down, number box or slider scrolls the page around it, unless you clicked into that control first.
// (Breeze's own behaviour changes the value of whatever happens to be under the pointer while scrolling.)
// And: an Apply button with changes waiting is filled with the accent colour and pulses twice when it becomes
// available, so nobody misses that a setting still has to be applied.
// Files: no focus box on the first item when a folder opens (only once you move with the keyboard), and the back /
// forward / up buttons without the tiny history arrow under them (hold or right-click still shows the history).
#include <QAbstractSlider>
#include <QDialogButtonBox>
#include <QPushButton>
#include <QVariantAnimation>
#include <QAbstractSpinBox>
#include <QApplication>
#include <QComboBox>
#include <QEvent>
#include <QProxyStyle>
#include <QStyleFactory>
#include <QStylePlugin>
#include <QAbstractItemView>
#include <QKeyEvent>
#include <QPointer>
#include <QStyledItemDelegate>
#include <QPainter>
#include <QPainterPath>
#include <cmath>
#include <QStyleOption>

// Whether the last thing you did was moving with the keyboard (arrows, Tab...) or a click.
class KeyNavWatcher : public QObject
{
public:
    static bool keyboard;
    // Button labels a little heavier than the text around them. Again whenever the desktop's font changes.
    static void buttonFont()
    {
        QFont f = QApplication::font();
        f.setWeight(QFont::Medium);
        if (QApplication::font("QPushButton") != f)
            QApplication::setFont(f, "QPushButton");
    }
    bool eventFilter(QObject *o, QEvent *e) override
    {
        if (e->type() == QEvent::ApplicationFontChange && o == qApp)
            buttonFont();
        if (e->type() == QEvent::KeyPress) {
            switch (static_cast<QKeyEvent *>(e)->key()) {
            case Qt::Key_Left: case Qt::Key_Right: case Qt::Key_Up: case Qt::Key_Down: case Qt::Key_Tab: case Qt::Key_Backtab:
            case Qt::Key_Home: case Qt::Key_End: case Qt::Key_PageUp: case Qt::Key_PageDown:
                keyboard = true;
                break;
            default:
                break;
            }
        } else if (e->type() == QEvent::MouseButtonPress) {
            keyboard = false;
        }
        return false;
    }
};
bool KeyNavWatcher::keyboard = false;

// The open list of a drop-down: rows with room, a soft patch under the pointer, a tick at the current choice.
class ChoiceDelegate : public QStyledItemDelegate
{
public:
    ChoiceDelegate(QComboBox *box, QAbstractItemDelegate *lines) : QStyledItemDelegate(box->view()), box(box), lines(lines) { }
    QSize sizeHint(const QStyleOptionViewItem &opt, const QModelIndex &i) const override
    {
        if (isLine(i))
            return lines ? lines->sizeHint(opt, i) : QSize(1, 5);
        const QSize s = QStyledItemDelegate::sizeHint(opt, i);
        return QSize(s.width() + 12, qMax(s.height(), opt.fontMetrics.height() + 14));
    }
    void paint(QPainter *p, const QStyleOptionViewItem &opt, const QModelIndex &i) const override
    {
        if (isLine(i)) {
            if (lines)
                lines->paint(p, opt, i);
            return;
        }
        QStyleOptionViewItem o(opt);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        const QColor accent = opt.palette.color(QPalette::Active, QPalette::Highlight);
        if ((opt.state & QStyle::State_Enabled) && (opt.state & (QStyle::State_Selected | QStyle::State_MouseOver))) {
            QColor patch = accent;
            patch.setAlphaF(opt.palette.color(QPalette::Base).lightnessF() < 0.5 ? 0.32 : 0.18);
            p->setPen(Qt::NoPen);
            p->setBrush(patch);
            p->drawRoundedRect(QRectF(opt.rect).adjusted(2, 1, -2, -1), 6, 6);
        }
        const bool rtl = opt.direction == Qt::RightToLeft;
        o.rect.adjust(6, 0, -6, 0);
        if (box && i.row() == box->currentIndex() && i.parent() == box->rootModelIndex()) {
            const QPointF c(rtl ? opt.rect.left() + 16 : opt.rect.right() - 15, opt.rect.center().y() + 0.5);
            p->setPen(QPen(accent.lightnessF() < 0.62 && opt.palette.color(QPalette::Base).lightnessF() < 0.5 ? accent.lighter(135) : accent,
                           1.8, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            p->setBrush(Qt::NoBrush);
            p->drawPolyline(QPolygonF{c + QPointF(-4.5, 0.3), c + QPointF(-1.4, 3.4), c + QPointF(4.5, -3.2)});
            o.rect.adjust(rtl ? 18 : 0, 0, rtl ? 0 : -18, 0);
        }
        p->restore();
        o.state &= ~(QStyle::State_Selected | QStyle::State_MouseOver | QStyle::State_HasFocus);
        QStyledItemDelegate::paint(p, o, i);
    }

private:
    static bool isLine(const QModelIndex &i) { return i.data(Qt::AccessibleDescriptionRole).toString() == QLatin1String("separator"); }
    QPointer<QComboBox> box;
    QPointer<QAbstractItemDelegate> lines;   // Breeze's, for the dividing lines
};

class FennekStyle : public QProxyStyle
{
public:
    FennekStyle() : QProxyStyle(QStyleFactory::create(QStringLiteral("Breeze"))) { }

    void polish(QWidget *w) override
    {
        // Programs' own lists (fonts, colours) stay theirs. Asked first: Breeze swaps the standard one for its own.
        auto *box = qobject_cast<QComboBox *>(w);
        const bool plainList = box && box->view() && box->view()->itemDelegate() && box->view()->itemDelegate()->inherits("QComboBoxDelegate");
        QProxyStyle::polish(w);
        if (plainList)
            box->view()->setItemDelegate(new ChoiceDelegate(box, box->view()->itemDelegate()));
        if (isApplyButton(w)) {
            w->installEventFilter(this);
            showApply(static_cast<QPushButton *>(w), false);
        }
        if (qobject_cast<QComboBox *>(w) || qobject_cast<QAbstractSpinBox *>(w) || isValueSlider(w)) {
            if (w->focusPolicy() == Qt::WheelFocus)
                w->setFocusPolicy(Qt::StrongFocus);   // the wheel no longer gives them focus
            w->installEventFilter(this);
        }
    }
    void polish(QApplication *app) override
    {
        QProxyStyle::polish(app);
        static KeyNavWatcher *watcher = nullptr;
        if (!watcher) {
            watcher = new KeyNavWatcher;
            app->installEventFilter(watcher);
            KeyNavWatcher::buttonFont();
        }
    }
    void drawControl(ControlElement ce, const QStyleOption *opt, QPainter *p, const QWidget *w) const override
    {
        const auto *b = qstyleoption_cast<const QStyleOptionButton *>(opt);
        if (b && ce == CE_PushButton && ownButton(b, w)) {   // without Breeze's focus line: button() draws the ring
            drawControl(CE_PushButtonBevel, b, p, w);
            QStyleOptionButton o(*b);
            o.rect = subElementRect(SE_PushButtonContents, b, w);
            drawControl(CE_PushButtonLabel, &o, p, w);
            return;
        }
        if (const auto *c = ce == CE_ComboBoxLabel ? qstyleoption_cast<const QStyleOptionComboBox *>(opt) : nullptr) {
            QStyleOptionComboBox o(*c);
            if (!c->editable)
                o.rect.adjust(c->direction == Qt::RightToLeft ? 0 : 6, 0, c->direction == Qt::RightToLeft ? -6 : 0, 0);
            QProxyStyle::drawControl(ce, &o, p, w);
            return;
        }
        if (b && ce == CE_PushButtonBevel && ownButton(b, w)) {
            button(p, b->rect, b->palette, b->state, isPrimary(b, w), b->features & QStyleOptionButton::Flat, b->styleObject);
            return;
        }
        if (b && ce == CE_PushButtonLabel) {
            QStyleOptionButton o(*b);
            const bool quiet = quietIcon(w, &o) && (o.state & State_Enabled);
            if ((isPrimary(b, w) || o.palette.color(QPalette::Button) == o.palette.color(QPalette::Highlight))
                && (o.state & State_Enabled) && ownButton(b, w)) {
                const QColor on = onAccent(o.palette);
                for (auto role : {QPalette::ButtonText, QPalette::WindowText, QPalette::Text})
                    o.palette.setColor(role, on);
                tint(o, p, on);   // its line icon in the label's colour
            } else if (quiet) {
                QColor soft = o.palette.color(QPalette::ButtonText);
                soft.setAlphaF(0.72);
                tint(o, p, soft);
            }
            QProxyStyle::drawControl(ce, &o, p, w);
            return;
        }
        // Menus: a soft patch under the pointer, the words keep their colour; tick boxes like everywhere else.
        if (const auto *m = ce == CE_MenuItem || ce == CE_MenuBarItem ? qstyleoption_cast<const QStyleOptionMenuItem *>(opt) : nullptr;
            m && m->menuItemType != QStyleOptionMenuItem::Separator) {
            QStyleOptionMenuItem o(*m);
            if ((m->state & State_Enabled) && (m->state & (State_Selected | State_Sunken))) {
                QColor patch = m->palette.color(QPalette::Active, QPalette::Highlight);
                patch.setAlphaF(m->state & State_Sunken ? 0.42 : isDark(m->palette) ? 0.32 : 0.20);
                p->save();
                p->setRenderHint(QPainter::Antialiasing);
                p->setPen(Qt::NoPen);
                p->setBrush(patch);
                p->drawRoundedRect(m->rect, 6, 6);
                p->restore();
                o.state &= ~(State_Selected | State_Sunken);
            }
            if (ce == CE_MenuItem && m->checkType != QStyleOptionMenuItem::NotCheckable) {
                QStyleOption box(*m);   // where Breeze puts it
                box.rect = visualRect(m->direction, m->rect, QRect(m->rect.left() + 4, m->rect.center().y() - 9, 20, 20));
                box.state = (m->state & State_Enabled) | (m->checked ? State_On : State_Off);
                mark(p, &box, m->checkType == QStyleOptionMenuItem::Exclusive);
                o.checkType = QStyleOptionMenuItem::NotCheckable;
            }
            QProxyStyle::drawControl(ce, &o, p, w);
            return;
        }
        if (const auto *b = ce == CE_ProgressBar ? qstyleoption_cast<const QStyleOptionProgressBar *>(opt) : nullptr;
            b && !(b->minimum == 0 && b->maximum == 0)) {   // "busy" stays Breeze's: it moves
            p->save();
            p->setClipRect(QRect());   // nothing to see, but Breeze stops the movement of a bar that was busy before
            QProxyStyle::drawControl(ce, opt, p, w);
            p->restore();
            progress(p, b, subElementRect(SE_ProgressBarGroove, b, w), subElementRect(SE_ProgressBarContents, b, w));
            if (b->textVisible) {
                QStyleOptionProgressBar o(*b);
                o.rect = subElementRect(SE_ProgressBarLabel, b, w);
                QProxyStyle::drawControl(CE_ProgressBarLabel, &o, p, w);
            }
            return;
        }
        if (const auto *s = ce == CE_ScrollBarSlider ? qstyleoption_cast<const QStyleOptionSlider *>(opt) : nullptr) {
            scrollHandle(p, s);
            return;
        }
        if (const auto *t = ce == CE_TabBarTabShape ? qstyleoption_cast<const QStyleOptionTab *>(opt) : nullptr; t && level(t)) {
            tab(p, t, w && p->device() != w);
            return;
        }
        QProxyStyle::drawControl(ce, opt, p, w);
    }
    void drawPrimitive(PrimitiveElement pe, const QStyleOption *opt, QPainter *p, const QWidget *w) const override
    {
        if (inFileView(w) && !KeyNavWatcher::keyboard && opt && !(opt->state & State_Selected)) {
            if (pe == PE_FrameFocusRect)
                return;   // the "current" item: no box until you use the keyboard
            if (pe == PE_PanelItemViewItem && (opt->state & State_HasFocus) && !(opt->state & State_MouseOver)) {
                if (const auto *v = qstyleoption_cast<const QStyleOptionViewItem *>(opt)) {
                    QStyleOptionViewItem o(*v);
                    o.state &= ~State_HasFocus;
                    QProxyStyle::drawPrimitive(pe, &o, p, w);
                    return;
                }
            }
        }
        const bool ownEdges = w && w->property("_breeze_borders_sides").isValid();   // joined to its neighbours: Breeze's
        switch (pe) {
        case PE_PanelMenu:   // right-click and drop-down menus: a softer card. Joined to a toolbar or see-through: Breeze's.
            if (w && w->testAttribute(Qt::WA_TranslucentBackground) && !w->property("_breeze_menu_seamless_edges").toInt()
                && opt->palette.color(QPalette::Window).alpha() == 255) {
                QColor edge = opt->palette.color(QPalette::WindowText);
                edge.setAlphaF(0.16);
                p->save();
                p->setRenderHint(QPainter::Antialiasing);
                p->setPen(Qt::NoPen);
                const QColor c1 = opt->palette.color(QPalette::Window), c2 = opt->palette.color(QPalette::Base);
                p->setBrush(QColor((c1.red() + c2.red()) / 2, (c1.green() + c2.green()) / 2, (c1.blue() + c2.blue()) / 2));
                p->drawRoundedRect(opt->rect, 10, 10);
                p->setPen(edge);
                p->setBrush(Qt::NoBrush);
                p->drawRoundedRect(QRectF(opt->rect).adjusted(0.5, 0.5, -0.5, -0.5), 9.5, 9.5);
                p->restore();
                return;
            }
            break;
        case PE_PanelLineEdit:   // without the square fill behind the rounded box
            if (const auto *f = qstyleoption_cast<const QStyleOptionFrame *>(opt); f && f->lineWidth > 0 && !ownEdges) {
                drawPrimitive(PE_FrameLineEdit, opt, p, w);
                return;
            }
            break;
        case PE_FrameLineEdit:
            if (!ownEdges && field(p, opt))
                return;
            break;
        case PE_IndicatorCheckBox:
            mark(p, opt, false);
            return;
        case PE_IndicatorRadioButton:
            mark(p, opt, true);
            return;
        case PE_PanelItemViewItem:
            if (const auto *v = qstyleoption_cast<const QStyleOptionViewItem *>(opt); v && wholeRow(v, w)) {
                row(p, v);
                return;
            }
            break;
        case PE_PanelButtonTool:
            if (!(w && qobject_cast<const QTabBar *>(w->parentWidget()))) {
                button(p, opt->rect, opt->palette, opt->state, false, opt->state & State_AutoRaise, opt->styleObject);
                return;
            }
            break;
        default:
            break;
        }
        QProxyStyle::drawPrimitive(pe, opt, p, w);
    }
    void drawComplexControl(ComplexControl cc, const QStyleOptionComplex *opt, QPainter *p, const QWidget *w) const override
    {
        if (cc == CC_ToolButton) {
            if (const auto *t = qstyleoption_cast<const QStyleOptionToolButton *>(opt)) {
                QStyleOptionToolButton o(*t);
                o.features &= ~QStyleOptionToolButton::PopupDelay;   // back / forward: no tiny arrow
                if ((o.subControls & SC_ToolButton) && !(w && qobject_cast<const QTabBar *>(w->parentWidget()))) {
                    QStyleOption panel(o);
                    if (!(o.state & State_AutoRaise))
                        panel.rect = subControlRect(cc, &o, SC_ToolButton, w);
                    drawPrimitive(PE_PanelButtonTool, &panel, p, w);
                    o.subControls &= ~SC_ToolButton;
                }
                QProxyStyle::drawComplexControl(cc, &o, p, w);
                return;
            }
        }
        if (const auto *s = cc == CC_SpinBox ? qstyleoption_cast<const QStyleOptionSpinBox *>(opt) : nullptr) {
            QStyleOptionSpinBox o(*s);
            if (s->frame && (s->subControls & SC_SpinBoxFrame) && field(p, s))
                o.subControls &= ~SC_SpinBoxFrame;
            QProxyStyle::drawComplexControl(cc, &o, p, w);
            return;
        }
        if (cc == CC_ScrollBar) {   // without Breeze's line between the list and its scroll bar
            p->save();
            p->setClipRect(opt->state & State_Horizontal ? opt->rect.adjusted(0, 1, 0, 0) : opt->rect.adjusted(1, 0, -1, 0), Qt::IntersectClip);
            QProxyStyle::drawComplexControl(cc, opt, p, w);
            p->restore();
            return;
        }
        if (const auto *s = cc == CC_Slider ? qstyleoption_cast<const QStyleOptionSlider *>(opt) : nullptr) {
            if (s->subControls & SC_SliderTickmarks) {
                QStyleOptionSlider o(*s);
                o.subControls = SC_SliderTickmarks;
                QProxyStyle::drawComplexControl(cc, &o, p, w);
            }
            slider(p, s, subControlRect(cc, s, SC_SliderGroove, w), subControlRect(cc, s, SC_SliderHandle, w));
            return;
        }
        if (const auto *c = cc == CC_ComboBox ? qstyleoption_cast<const QStyleOptionComboBox *>(opt) : nullptr) {
            QStyleOptionComboBox o(*c);
            if (c->frame && (c->subControls & SC_ComboBoxFrame)) {
                if (!c->editable) {
                    button(p, c->rect, c->palette, c->state & ~State_On, false, false, c->styleObject, c->state & State_On);
                    o.subControls &= ~SC_ComboBoxFrame;
                } else if (field(p, c)) {
                    o.subControls &= ~SC_ComboBoxFrame;
                }
            }
            if (c->frame && (c->subControls & SC_ComboBoxArrow)) {
                o.subControls &= ~SC_ComboBoxArrow;
                chevron(p, c, subControlRect(cc, c, SC_ComboBoxArrow, w));
            }
            QProxyStyle::drawComplexControl(cc, &o, p, w);
            return;
        }
        QProxyStyle::drawComplexControl(cc, opt, p, w);
    }
    QSize sizeFromContents(ContentsType ct, const QStyleOption *opt, const QSize &size, const QWidget *w) const override
    {
        if (ct == CT_ToolButton) {
            if (const auto *t = qstyleoption_cast<const QStyleOptionToolButton *>(opt)) {
                QStyleOptionToolButton o(*t);
                o.features &= ~QStyleOptionToolButton::PopupDelay;
                return QProxyStyle::sizeFromContents(ct, &o, size, w);
            }
        }
        if (const auto *b = ct == CT_PushButton ? qstyleoption_cast<const QStyleOptionButton *>(opt) : nullptr) {
            const QSize s = QProxyStyle::sizeFromContents(ct, opt, size, w);
            return b->text.isEmpty() || (b->features & QStyleOptionButton::Flat) ? s : s + QSize(12, 0);   // room around the label
        }
        if (const auto *c = ct == CT_ComboBox ? qstyleoption_cast<const QStyleOptionComboBox *>(opt) : nullptr; c && !c->editable)
            return QProxyStyle::sizeFromContents(ct, opt, size, w) + QSize(14, 0);
        if (const auto *m = ct == CT_MenuItem ? qstyleoption_cast<const QStyleOptionMenuItem *>(opt) : nullptr;
            m && m->menuItemType != QStyleOptionMenuItem::Separator)
            return QProxyStyle::sizeFromContents(ct, opt, size, w) + QSize(8, 3);   // a little air between the rows
        return QProxyStyle::sizeFromContents(ct, opt, size, w);
    }
    void unpolish(QWidget *w) override
    {
        w->removeEventFilter(this);
        QProxyStyle::unpolish(w);
    }
    bool eventFilter(QObject *o, QEvent *e) override
    {
        if (e->type() == QEvent::EnabledChange && isApplyButton(static_cast<QWidget *>(o))) {
            auto *b = static_cast<QPushButton *>(o);
            showApply(b, b->isEnabled());
            return false;
        }
        // Not focused: hand the wheel to the parent (the page scrolls). Focused: the control changes as usual.
        if (e->type() == QEvent::Wheel && !static_cast<QWidget *>(o)->hasFocus()) {
            e->ignore();
            return true;
        }
        return QProxyStyle::eventFilter(o, e);
    }

private:
    static QColor mix(const QColor &a, const QColor &b, qreal t)
    {
        return QColor::fromRgbF(a.redF() + (b.redF() - a.redF()) * t, a.greenF() + (b.greenF() - a.greenF()) * t,
                                a.blueF() + (b.blueF() - a.blueF()) * t);
    }
    // Text on the accent colour: the theme's own, or near-black where that would be hard to read (amber, pink).
    static QColor onAccent(const QPalette &pal)
    {
        const auto lum = [](const QColor &c) {
            const auto f = [](qreal v) { return v <= 0.04045 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4); };
            return 0.2126 * f(c.redF()) + 0.7152 * f(c.greenF()) + 0.0722 * f(c.blueF()) + 0.05;
        };
        const QColor text = pal.color(QPalette::HighlightedText);
        const qreal a = lum(pal.color(QPalette::Highlight)), t = lum(text);
        return qMax(a, t) / qMin(a, t) < 3.0 ? QColor(28, 22, 12) : text;
    }
    static void tint(QStyleOptionButton &o, QPainter *p, const QColor &c)
    {
        if (o.icon.isNull())
            return;
        QPixmap pm = o.icon.pixmap(o.iconSize, p->device()->devicePixelRatioF());
        QPainter t(&pm);
        t.setCompositionMode(QPainter::CompositionMode_SourceIn);
        t.fillRect(QRect(QPoint(), o.iconSize), c);
        t.end();
        o.icon = QIcon(pm);
    }
    // No, Cancel and Close in a dialog: a fine cross (No) or a ringed one (Cancel), a little quieter than the word.
    static bool quietIcon(const QWidget *w, QStyleOptionButton *o)
    {
        const auto *box = w ? qobject_cast<const QDialogButtonBox *>(w->parentWidget()) : nullptr;
        const auto *b = box ? qobject_cast<const QAbstractButton *>(w) : nullptr;
        const auto role = b ? box->buttonRole(const_cast<QAbstractButton *>(b)) : QDialogButtonBox::InvalidRole;
        if (role == QDialogButtonBox::NoRole && !o->icon.isNull())
            o->icon = QIcon::fromTheme(QStringLiteral("dialog-close"), o->icon);
        return role == QDialogButtonBox::RejectRole || role == QDialogButtonBox::NoRole;
    }
    // Round buttons stay Breeze's.
    static bool ownButton(const QStyleOptionButton *b, const QWidget *w)
    {
        const QObject *o = w ? static_cast<const QObject *>(w) : b->styleObject;
        return !(o && o->property("_kde_round_button").toBool());
    }
    // The one button a window wants you to press: filled. Where Apply is filled (below), OK stays plain.
    static bool isPrimary(const QStyleOptionButton *b, const QWidget *w)
    {
        if (!(b->features & QStyleOptionButton::DefaultButton) || (b->features & QStyleOptionButton::Flat))
            return false;
        const auto *box = w ? qobject_cast<const QDialogButtonBox *>(w->parentWidget()) : nullptr;
        return !(box && box->button(QDialogButtonBox::Apply));
    }
    // Settings: "highlight what I changed".
    static constexpr QColor changedColor = QColor(246, 116, 0);
    static bool changed(const QObject *o) { return o && o->property("_kde_highlight_neutral").toBool(); }
    static bool isDark(const QPalette &pal) { return pal.color(QPalette::Window).lightnessF() < 0.5; }

    // A text, search or number box. False when there's no room for a frame (a cell being edited): Breeze then fills it.
    static bool field(QPainter *p, const QStyleOption *opt)
    {
        if (opt->rect.height() < opt->fontMetrics.height() + 6)
            return false;
        const bool on = opt->state & State_Enabled, focus = on && (opt->state & State_HasFocus), hover = on && (opt->state & State_MouseOver);
        const QColor base = opt->palette.color(QPalette::Base), ink = opt->palette.color(QPalette::Text);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        const QRectF box = QRectF(opt->rect).adjusted(0.5, 0.5, -0.5, -0.5);
        // Dark: a soft raised grey instead of a black hole. Light: white. Typing: an accent edge with a faint glow inside it.
        const bool dark = isDark(opt->palette);
        const QColor accent = mix(opt->palette.color(QPalette::Highlight), dark ? Qt::white : Qt::black, dark ? 0.18 : 0);
        const QColor edge = changed(opt->styleObject) ? changedColor : focus ? accent : mix(base, ink, !on ? 0.10 : hover ? 0.36 : dark ? 0.24 : 0.18);
        p->setPen(Qt::NoPen);
        p->setBrush(dark ? mix(base, ink, !on ? 0.05 : hover && !focus ? 0.15 : 0.12) : base);
        p->drawRoundedRect(box, 8, 8);
        p->setBrush(Qt::NoBrush);
        if (focus) {
            QColor glow = accent;
            glow.setAlphaF(0.20);
            p->setPen(QPen(glow, 3));
            p->drawRoundedRect(box.adjusted(1.5, 1.5, -1.5, -1.5), 6.5, 6.5);
        }
        p->setPen(QPen(edge, focus ? 1.5 : 1));
        p->drawRoundedRect(box, 8, 8);
        p->restore();
        return true;
    }
    // A tick box or a radio button: empty like a text box, filled with the accent colour when chosen.
    static void mark(QPainter *p, const QStyleOption *opt, bool round)
    {
        const State st = opt->state;
        const bool on = st & State_Enabled, partial = st & State_NoChange, chosen = (st & State_On) || partial;
        const bool hover = on && (st & State_MouseOver), down = on && (st & State_Sunken);
        QPalette pal = opt->palette;
        pal.setCurrentColorGroup(QPalette::Active);   // greyed out = the same picture, fainter: the greyed accent vanishes on dark
        const qreal side = qMin(18, qMin(opt->rect.width(), opt->rect.height()));
        QRectF box(0, 0, side, side);
        box.moveCenter(QRectF(opt->rect).center());
        box.adjust(0.5, 0.5, -0.5, -0.5);
        const qreal r = round ? side / 2 : 4.5;
        const QColor base = pal.color(QPalette::Base), ink = pal.color(QPalette::Text), accent = pal.color(QPalette::Highlight);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        if (!on)
            p->setOpacity(p->opacity() * 0.45);
        QColor edge = chosen ? mix(accent, isDark(pal) ? Qt::white : Qt::black, 0.15) : hover ? accent : mix(base, ink, 0.40);
        if (changed(opt->styleObject))
            edge = changedColor;
        QLinearGradient fill(box.topLeft(), box.bottomLeft());
        fill.setColorAt(0, chosen ? mix(accent, Qt::white, hover ? 0.12 : 0.04) : down ? mix(base, accent, 0.25) : base);
        fill.setColorAt(1, chosen ? mix(accent, Qt::black, down ? 0.16 : 0.08) : down ? mix(base, accent, 0.25) : base);
        p->setPen(QPen(edge, 1));
        p->setBrush(fill);
        p->drawRoundedRect(box, r, r);
        const QColor sign = onAccent(pal);
        const QPointF c = box.center();
        const qreal u = side / 18;
        if (chosen && round) {
            p->setPen(Qt::NoPen);
            p->setBrush(sign);
            p->drawEllipse(c, 3.4 * u, 3.4 * u);
        } else if (chosen) {
            p->setPen(QPen(sign, 2 * u, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            if (partial)
                p->drawLine(c + QPointF(-3.5, 0) * u, c + QPointF(3.5, 0) * u);
            else
                p->drawPolyline(QPolygonF{c + QPointF(-4, 0.3) * u, c + QPointF(-1.3, 3) * u, c + QPointF(4, -2.8) * u});
        }
        p->restore();
    }
    // The part of a scroll bar you drag: a slim pill, wider and clearer under the pointer.
    static void scrollHandle(QPainter *p, const QStyleOptionSlider *s)
    {
        const bool on = s->state & State_Enabled, mine = s->activeSubControls & SC_ScrollBarSlider;
        const bool down = on && mine && (s->state & State_Sunken);
        const bool near = on && ((s->state & State_MouseOver) || (s->styleObject && s->styleObject->property("hover").toBool()));
        const QColor ink = s->palette.color(QPalette::WindowText), accent = s->palette.color(QPalette::Active, QPalette::Highlight);
        const qreal thick = near || down ? 8 : 5;
        QRectF pill(s->rect);
        if (s->state & State_Horizontal)
            pill = QRectF(pill.left() + 2, pill.center().y() - thick / 2, pill.width() - 4, thick);
        else
            pill = QRectF(pill.center().x() - thick / 2, pill.top() + 2, thick, pill.height() - 4);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        p->setPen(Qt::NoPen);
        p->setBrush(down ? accent : QColor(ink.red(), ink.green(), ink.blue(), near && mine ? 150 : near ? 115 : 80));
        p->drawRoundedRect(pill, thick / 2, thick / 2);
        p->restore();
    }
    static bool level(const QStyleOptionTab *t)
    {
        return t->shape == QTabBar::RoundedNorth || t->shape == QTabBar::RoundedSouth;   // not the ones on the side
    }
    // A tab: no box; the open one on a soft patch with an accent line under its name.
    static void tab(QPainter *p, const QStyleOptionTab *t, bool dragged)
    {
        const bool on = t->state & State_Enabled, open = t->state & State_Selected, hover = on && (t->state & State_MouseOver);
        const QColor ink = t->palette.color(QPalette::WindowText), accent = t->palette.color(on ? QPalette::Active : QPalette::Disabled, QPalette::Highlight);
        const QRectF r = QRectF(t->rect).adjusted(1, 2, -1, -2);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        p->setPen(Qt::NoPen);
        if (dragged) {   // over the other tabs: nothing shows through
            p->setBrush(t->palette.color(QPalette::Window));
            p->drawRoundedRect(r, 6, 6);
        }
        if (open || hover) {
            p->setBrush(QColor(ink.red(), ink.green(), ink.blue(), open ? 24 : 14));
            p->drawRoundedRect(r, 6, 6);
        }
        if (open) {
            p->setBrush(accent);
            p->drawRoundedRect(QRectF(r.left() + 10, t->shape == QTabBar::RoundedSouth ? r.top() : r.bottom() - 2, r.width() - 20, 2), 1, 1);
        }
        if (on && (t->state & State_HasFocus) && (t->state & State_KeyboardFocusChange)) {
            p->setBrush(Qt::NoBrush);
            p->setPen(QPen(accent, 1.5));
            p->drawRoundedRect(r.adjusted(0.75, 0.75, -0.75, -0.75), 6, 6);
        }
        p->restore();
    }
    // A row of a plain list (not a table or a tree, whose cells join up, and not one a program coloured itself).
    static bool wholeRow(const QStyleOptionViewItem *v, const QWidget *w)
    {
        w = w ? w : v->widget;
        return v->viewItemPosition == QStyleOptionViewItem::OnlyOne && v->backgroundBrush.style() == Qt::NoBrush
            && !(v->features & QStyleOptionViewItem::Alternate) && !(w && (w->inherits("QTableView") || w->inherits("QTreeView")));
    }
    static void row(QPainter *p, const QStyleOptionViewItem *v)
    {
        const bool on = v->state & State_Enabled, chosen = v->state & State_Selected, hover = on && (v->state & State_MouseOver);
        if (!chosen && !hover)
            return;
        QColor c = v->palette.color(!on ? QPalette::Disabled : v->state & State_Active ? QPalette::Active : QPalette::Inactive, QPalette::Highlight);
        if (chosen && hover)
            c = c.lighter(108);
        else if (!chosen)
            c.setAlphaF(v->palette.color(QPalette::Text).lightnessF() > 0.5 ? 0.28 : 0.16);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        p->setPen(Qt::NoPen);
        p->setBrush(c);
        p->drawRoundedRect(QRectF(v->rect).adjusted(2, 1, -2, -1), 6, 6);
        p->restore();
    }
    // The arrow of a drop-down: a fine one on a soft round patch; it points up while the list is open.
    static void chevron(QPainter *p, const QStyleOptionComboBox *c, const QRect &rect)
    {
        const bool on = c->state & State_Enabled, open = c->state & State_On, hover = on && (c->state & State_MouseOver);
        const QColor ink = c->palette.color(on ? QPalette::Active : QPalette::Disabled, c->editable ? QPalette::Text : QPalette::ButtonText);
        const QPointF m = QRectF(rect).center() + QPointF(c->direction == Qt::RightToLeft ? 1 : -1, c->editable ? 0 : -0.5);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        p->setPen(Qt::NoPen);
        p->setBrush(QColor(ink.red(), ink.green(), ink.blue(), !on ? 8 : hover || open ? 34 : 18));
        p->drawRoundedRect(QRectF(m - QPointF(9, 9), QSizeF(18, 18)), 5, 5);
        const qreal up = open ? -1 : 1;
        p->setPen(QPen(QColor(ink.red(), ink.green(), ink.blue(), hover || open || !on ? ink.alpha() : 200), 1.5, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        p->setBrush(Qt::NoBrush);
        p->drawPolyline(QPolygonF{m + QPointF(-3.6, -1.7 * up), m + QPointF(0, 1.9 * up), m + QPointF(3.6, -1.7 * up)});
        p->restore();
    }
    // A slider: a rounded track that gets brighter towards a white knob; the knob glows under the pointer.
    static void slider(QPainter *p, const QStyleOptionSlider *s, const QRect &groove, const QRect &handle)
    {
        const bool on = s->state & State_Enabled, flat = s->orientation == Qt::Horizontal;
        const bool down = on && (s->state & State_Sunken), hover = on && (s->state & State_MouseOver);
        QPalette pal = s->palette;
        pal.setCurrentColorGroup(QPalette::Active);
        const bool dark = isDark(pal);
        const QColor accent = pal.color(QPalette::Highlight), ink = pal.color(QPalette::WindowText);
        const QPointF c = QRectF(handle).center();
        const QRectF track = flat ? QRectF(groove.left(), c.y() - 3, groove.width(), 6) : QRectF(c.x() - 3, groove.top(), 6, groove.height());
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        if (!on)
            p->setOpacity(p->opacity() * 0.5);
        if (s->subControls & SC_SliderGroove) {
            p->setPen(QPen(QColor(ink.red(), ink.green(), ink.blue(), 26), 1));
            p->setBrush(QColor(ink.red(), ink.green(), ink.blue(), dark ? 34 : 28));
            p->drawRoundedRect(track.adjusted(0.5, 0.5, -0.5, -0.5), 2.5, 2.5);
            QRectF done(track);
            QPointF from;
            if (flat && s->upsideDown) {   // also right-to-left
                done.setLeft(c.x());
                from = done.topRight();
            } else if (flat) {
                done.setRight(c.x());
                from = done.topLeft();
            } else if (s->upsideDown) {
                done.setTop(c.y());
                from = done.bottomLeft();
            } else {
                done.setBottom(c.y());
                from = done.topLeft();
            }
            QLinearGradient fill(from, flat ? QPointF(c.x(), from.y()) : QPointF(from.x(), c.y()));
            fill.setColorAt(0, mix(accent, Qt::black, 0.16));
            fill.setColorAt(1, mix(accent, Qt::white, dark ? 0.16 : 0.06));
            p->setPen(Qt::NoPen);
            p->setBrush(fill);
            p->drawRoundedRect(done, 3, 3);
        }
        if (s->subControls & SC_SliderHandle) {
            const qreal full = qMin(handle.width(), handle.height()) / 2.0, r = qMin(8.0, full - 2);
            p->setPen(Qt::NoPen);
            if (hover || down) {
                p->setBrush(QColor(accent.red(), accent.green(), accent.blue(), down ? 120 : 80));
                p->drawEllipse(c, full, full);
            }
            for (const qreal grow : {1.4, 0.7}) {   // a soft shadow below
                p->setBrush(QColor(0, 0, 0, dark ? 60 : 34));
                p->drawEllipse(c + QPointF(0, 0.8), r + grow - 0.4, r + grow - 0.4);
            }
            QLinearGradient pearl(c - QPointF(0, r), c + QPointF(0, r));
            pearl.setColorAt(0, Qt::white);
            pearl.setColorAt(1, QColor(228, 228, 234));
            p->setBrush(pearl);
            p->drawEllipse(c, r, r);
            QLinearGradient core(c - QPointF(0, 4), c + QPointF(0, 4));
            core.setColorAt(0, mix(accent, Qt::white, 0.10));
            core.setColorAt(1, mix(accent, Qt::black, 0.10));
            p->setBrush(core);
            const qreal dot = r * (down ? 0.36 : hover ? 0.58 : 0.46);
            p->drawEllipse(c, dot, dot);
            if ((s->state & State_HasFocus) && (s->state & State_KeyboardFocusChange)) {
                p->setPen(QPen(accent, 2));
                p->setBrush(Qt::NoBrush);
                p->drawEllipse(c, full - 1, full - 1);
            }
        }
        p->restore();
    }

    // A progress bar: the slider's track, rounded at both ends however little is done.
    static void progress(QPainter *p, const QStyleOptionProgressBar *b, const QRect &groove, const QRect &done)
    {
        QPalette pal = b->palette;
        pal.setCurrentColorGroup(QPalette::Active);
        const bool chosen = b->state & State_Selected;   // in a selected row
        const QColor ink = pal.color(chosen ? QPalette::HighlightedText : QPalette::WindowText);
        const qreal r = qMin(groove.width(), groove.height()) / 2.0;
        QPainterPath track;
        track.addRoundedRect(groove, r, r);
        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        if (!(b->state & State_Enabled))
            p->setOpacity(p->opacity() * 0.5);
        p->fillPath(track, QColor(ink.red(), ink.green(), ink.blue(), 56));
        if (!done.isEmpty()) {
            QPainterPath fill;
            fill.addRoundedRect(done, r, r);
            p->fillPath(fill & track, chosen ? ink : pal.color(QPalette::Highlight));
        }
        p->restore();
    }

    // A button or a closed drop-down: a soft fill, lit from above, inside a hairline.
    static void button(QPainter *p, const QRect &rect, const QPalette &pal, State st, bool primary, bool flat, const QObject *o, bool open = false)
    {
        const bool on = st & State_Enabled, down = on && (st & (State_Sunken)), hover = on && (st & State_MouseOver) && !down;
        const bool checked = st & State_On;
        if (flat && !hover && !down && !checked && !(st & State_KeyboardFocusChange && st & State_HasFocus))
            return;
        const QColor accent = pal.color(QPalette::Highlight), ink = pal.color(QPalette::ButtonText);
        QColor base = pal.color(QPalette::Button);
        const bool dark = isDark(pal);
        const bool filled = on && (primary || base == accent);   // base == accent: an Apply button with changes waiting
        QColor top, bottom, edge;
        if (filled) {
            base = primary ? accent : base;
            // close to the accent itself: white text has to stay readable on it
            top = down ? mix(base, Qt::black, 0.12) : mix(base, Qt::white, hover ? 0.10 : 0.03);
            bottom = mix(base, Qt::black, down ? 0.16 : hover ? 0.02 : 0.10);
            edge = mix(base, dark ? Qt::white : Qt::black, dark ? 0.16 : 0.14);
        } else {
            if (checked)
                base = mix(base, accent, dark ? 0.42 : 0.18);
            const qreal lift = !on ? 0.02 : down ? 0.02 : hover ? 0.13 : 0.075;
            top = dark ? mix(base, Qt::white, lift) : hover ? mix(base, accent, 0.07) : down ? mix(base, accent, 0.14) : base;
            bottom = dark ? mix(base, Qt::white, lift * 0.62) : mix(top, Qt::black, 0.022);
            edge = checked ? mix(base, accent, 0.6) : mix(base, ink, !on ? 0.09 : hover ? 0.30 : 0.18);
        }
        if (open)
            edge = mix(base, accent, 0.85);   // its list is showing
        if (flat && !checked)
            edge = Qt::transparent;   // three dots, toolbar buttons: a soft patch
        if (changed(o))
            edge = changedColor;

        p->save();
        p->setRenderHint(QPainter::Antialiasing);
        const qreal r = 6;
        const QRectF box = QRectF(rect).adjusted(0.5, 0.5, -0.5, -1.5);
        if (on && !down && !flat) {   // rests on the window: one soft line of shadow below
            p->setPen(Qt::NoPen);
            p->setBrush(QColor(0, 0, 0, dark ? 70 : 28));
            p->drawRoundedRect(box.translated(0, 1), r, r);
        }
        QLinearGradient fill(box.topLeft(), box.bottomLeft());
        fill.setColorAt(0, top);
        fill.setColorAt(1, bottom);
        p->setPen(QPen(edge, 1));
        p->setBrush(fill);
        p->drawRoundedRect(box, r, r);
        if (on && !down && (dark || filled)) {   // the light catching the top edge
            QLinearGradient light(box.topLeft(), box.topLeft() + QPointF(0, r));
            light.setColorAt(0, QColor(255, 255, 255, filled ? 70 : 26));
            light.setColorAt(1, QColor(255, 255, 255, 0));
            p->setPen(QPen(light, 1));
            p->setBrush(Qt::NoBrush);
            p->drawRoundedRect(box.adjusted(1, 1, -1, -1), r - 1, r - 1);
        }
        if (on && (st & State_HasFocus) && (st & State_KeyboardFocusChange)) {   // reached with the keyboard
            p->setPen(QPen(filled ? onAccent(pal) : pal.color(QPalette::Link), 2));
            p->setBrush(Qt::NoBrush);
            p->drawRoundedRect(filled ? box.adjusted(2.5, 2.5, -2.5, -2.5) : box.adjusted(0.5, 0.5, -0.5, -0.5), filled ? r - 2 : r, filled ? r - 2 : r);
        }
        p->restore();
    }
    // Files' file view (its items are painted on a graphics view inside KItemListContainer).
    static bool inFileView(const QWidget *w)
    {
        for (int i = 0; w && i < 3; ++i, w = w->parentWidget())
            if (w->inherits("KItemListContainer"))
                return true;
        return false;
    }
    static bool isApplyButton(QWidget *w)
    {
        auto *b = qobject_cast<QPushButton *>(w);
        auto *box = b ? qobject_cast<QDialogButtonBox *>(b->parentWidget()) : nullptr;
        return box && box->buttonRole(b) == QDialogButtonBox::ApplyRole;
    }
    // Enabled: accent fill (+ two soft pulses when it just became available). Disabled: the plain button.
    static void showApply(QPushButton *b, bool pulse)
    {
        if (!b->isEnabled()) {
            b->setPalette(QPalette());
            b->setFont(QFont());
            return;
        }
        QFont f = b->font();
        f.setWeight(QFont::DemiBold);
        b->setFont(f);
        const QColor accent = QApplication::palette().color(QPalette::Highlight);
        const auto paint = [b, accent](const QColor &c) {
            QPalette p = b->palette();
            p.setColor(QPalette::Button, c);
            p.setColor(QPalette::ButtonText, QApplication::palette().color(QPalette::HighlightedText));
            b->setPalette(p);
        };
        paint(accent);
        if (!pulse)
            return;
        auto *a = new QVariantAnimation(b);
        a->setStartValue(accent.lighter(150));
        a->setEndValue(accent);
        a->setDuration(450);
        a->setLoopCount(2);
        a->setEasingCurve(QEasingCurve::OutCubic);
        QObject::connect(a, &QVariantAnimation::valueChanged, b, [paint](const QVariant &v) { paint(v.value<QColor>()); });
        a->start(QAbstractAnimation::DeleteWhenStopped);
    }

    // Scroll bars are sliders too, but they must keep scrolling.
    static bool isValueSlider(QWidget *w)
    {
        return qobject_cast<QAbstractSlider *>(w) && !w->inherits("QScrollBar") && !w->inherits("QDial");
    }
};

class FennekStylePlugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "fennekstyle.json")
public:
    QStyle *create(const QString &key) override
    {
        return key.compare(QLatin1String("Fennek"), Qt::CaseInsensitive) == 0 ? new FennekStyle : nullptr;
    }
};

#include "fennekstyle.moc"
