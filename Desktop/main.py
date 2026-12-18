import sys
from contextlib import ExitStack
from datetime import datetime

import psutil
from metrics import Monitor
from PySide6.QtCore import (
    QLocale,
    QObject,
    QPointF,
    QRectF,
    QSettings,
    Qt,
    QThread,
    QTime,
    QTimer,
    Signal,
    Slot,
)
from PySide6.QtGui import (
    QColor,
    QIcon,
    QPainter,
    QPainterPath,
    QPen,
    QPixmap,
    QPolygonF,
)
from PySide6.QtWidgets import (
    QApplication,
    QCheckBox,
    QComboBox,
    QDialog,
    QDialogButtonBox,
    QGridLayout,
    QHBoxLayout,
    QLabel,
    QMenu,
    QMessageBox,
    QPushButton,
    QSystemTrayIcon,
    QTimeEdit,
    QVBoxLayout,
    QWidget,
)
from session import battery_blocks, deadline
from wakepy import ActivationError, keep

TITLE = "System Monitor"
ACCENT = "#65e1ca"
RED = "#ff8278"
GIB = 1024**3


def tr_text(pt, en):
    return pt if QLocale.system().language() == QLocale.Language.Portuguese else en


def speed(value):
    if value < 1024**2:
        return f"{value / 1024:.0f} KiB/s"
    return f"{value / 1024**2:.1f} MiB/s"


def icon(cpu, critical):
    pixmap = QPixmap(64, 64)
    pixmap.fill(Qt.transparent)
    painter = QPainter(pixmap)
    painter.setBrush(QColor(RED if critical else ACCENT))
    painter.setPen(Qt.NoPen)
    painter.drawRoundedRect(0, 0, 64, 64, 13, 13)
    painter.setPen(QColor("#101923"))
    font = painter.font()
    font.setBold(True)
    font.setPixelSize(31 if cpu >= 99.5 else 44)
    painter.setFont(font)
    painter.drawText(pixmap.rect(), Qt.AlignCenter, f"{cpu:.0f}")
    painter.end()
    return QIcon(pixmap)


class Cup(QWidget):
    fraction = 0.0

    @property
    def liquid_height(self):
        return max(3, round(12 * self.fraction)) if self.fraction > 0 else 0

    def __init__(self):
        super().__init__()
        self.setFixedSize(30, 30)

    def paintEvent(self, event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        painter.setPen(QPen(QColor("#dbe4ed"), 1.8))
        painter.drawArc(QRectF(18, 8, 9, 9), -90 * 16, 180 * 16)
        body = QPainterPath()
        body.moveTo(4, 6)
        body.lineTo(22, 6)
        body.lineTo(22, 15)
        body.quadTo(22, 22, 15, 22)
        body.lineTo(11, 22)
        body.quadTo(4, 22, 4, 15)
        body.closeSubpath()
        painter.drawPath(body)
        painter.drawLine(2, 26, 24, 26)
        painter.setClipPath(body)
        level = self.liquid_height
        painter.fillRect(QRectF(6, 20 - level, 14, level), QColor("#d9a05b"))
        painter.end()


class Chart(QWidget):
    history = ()
    critical = False

    def paintEvent(self, event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        painter.fillRect(self.rect(), QColor("#1c2835"))
        for level in (25, 50, 75):
            y = int(level * self.height() / 100)
            painter.setPen(QColor("#2a3846"))
            painter.drawLine(0, y, self.width(), y)
        end = self.history[-1][0] if self.history else 0
        points = QPolygonF(
            [
                QPointF(
                    self.width() * (1 - (end - timestamp) / 60),
                    2 + (self.height() - 4) * (1 - value / 100),
                )
                for timestamp, value in self.history
            ]
        )
        painter.setPen(QPen(QColor(RED if self.critical else ACCENT), 2.5))
        painter.drawPolyline(points)
        painter.end()


class Reader(QObject):
    ready = Signal(object)
    monitor = None

    @Slot(bool)
    def read(self, visible):
        try:
            if self.monitor is None:
                self.monitor = Monitor()
            self.ready.emit(self.monitor.read(visible))
        except (OSError, psutil.Error) as error:
            self.ready.emit(error)


class Panel(QWidget):
    request = Signal(bool)

    def __init__(self, settings=None):
        super().__init__()
        self.settings = settings or QSettings("The Lobby", TITLE)
        self.setWindowTitle(TITLE)
        self.setMinimumWidth(370)
        self.setWindowIcon(icon(0, False))
        self.setStyleSheet("""
            QWidget { background:#111a25; color:#edf5fc; font-size:14px; }
            QLabel#title { font-size:20px; font-weight:bold; }
            QLabel#muted { color:#a4bbcf; }
            QPushButton, QComboBox { padding:6px 9px; border-radius:5px; background:#253447; }
            QPushButton:hover, QComboBox:hover { background:#354b63; }
            QCheckBox::indicator { width:14px; height:14px; border:1px solid #a4bbcf; border-radius:4px; }
            QCheckBox::indicator:checked { background:#65e1ca; border:2px solid #253447; }
            QComboBox QAbstractItemView { selection-background-color:#354b63; }
        """)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(20, 16, 20, 16)
        layout.setSpacing(12)
        header = QHBoxLayout()
        layout.addLayout(header)
        self.cpu = QLabel("CPU   —")
        self.cpu.setObjectName("title")
        header.addWidget(self.cpu, 1)
        self.interval = self.choice(header, "interval", ["1 s", "2 s", "5 s"], 1)
        self.interval.currentIndexChanged.connect(self.schedule)
        self.chart = Chart()
        self.chart.setFixedHeight(78)
        layout.addWidget(self.chart)
        grid = QGridLayout()
        grid.setVerticalSpacing(9)
        layout.addLayout(grid)
        self.values = []
        for row, title in enumerate(
            [
                "RAM",
                "Swap",
                tr_text("Disco", "Disk"),
                tr_text("Leitura / escrita", "Read / write"),
                tr_text("Rede ↓ / ↑", "Network ↓ / ↑"),
                tr_text("Bateria", "Battery"),
                tr_text("Temperatura", "Temperature"),
            ]
        ):
            label = QLabel(title)
            label.setObjectName("muted")
            grid.addWidget(label, row, 0)
            value = QLabel("—")
            value.setAlignment(Qt.AlignRight | Qt.AlignVCenter)
            grid.addWidget(value, row, 1)
            self.values.append(value)

        heading = QHBoxLayout()
        layout.addLayout(heading)
        heading.addWidget(QLabel(tr_text("Maiores consumos", "Top processes")), 1)
        self.sort = self.choice(heading, "sort", ["CPU", "RAM"], 0)
        self.sort.currentIndexChanged.connect(self.show_rows)
        self.rows = []
        self.processes = []
        for _ in range(4):
            line = QHBoxLayout()
            layout.addLayout(line)
            name, usage = QLabel(), QLabel()
            name.setTextFormat(Qt.PlainText)
            name.setObjectName("muted")
            line.addWidget(name, 1)
            line.addWidget(usage)
            self.rows.append((name, usage))
        footer = QHBoxLayout()
        layout.addLayout(footer)
        self.cup = Cup()
        footer.addWidget(self.cup)
        self.awake_label = QLabel()
        footer.addWidget(self.awake_label, 1)
        self.awake = QComboBox()
        self.awake.setAccessibleName(tr_text("Manter tela ativa", "Keep awake"))
        self.awake.addItems(
            [
                tr_text("Desligado", "Off"),
                "15 min",
                "30 min",
                "1 h",
                "2 h",
                "4 h",
                tr_text("Sem limite", "Indefinite"),
            ]
        )
        footer.addWidget(self.awake)
        self.extra = QPushButton("+15 min")
        self.extra.clicked.connect(self.extend)
        footer.addWidget(self.extra)
        self.until_button = QPushButton(tr_text("Até…", "Until…"))
        self.until_button.clicked.connect(self.choose_time)
        footer.addWidget(self.until_button)
        options = QHBoxLayout()
        layout.addLayout(options)
        self.computer = QCheckBox(
            tr_text("Permitir apagar a tela", "Allow display sleep")
        )
        self.computer.setChecked(self.settings.value("computerOnly", False, type=bool))
        self.computer.toggled.connect(self.change_mode)
        options.addWidget(self.computer, 1)
        self.battery = None
        self.protection = self.choice(
            options,
            "protection",
            [
                tr_text("Sem proteção", "No protection"),
                tr_text("Fora da tomada", "On battery"),
                tr_text("Bateria ≤ 10%", "Battery ≤ 10%"),
                tr_text("Bateria ≤ 20%", "Battery ≤ 20%"),
                tr_text("Bateria ≤ 30%", "Battery ≤ 30%"),
            ],
            0,
        )
        self.protection.setToolTip(
            tr_text("Encerrar sessão na bateria", "Stop session on battery")
        )
        self.protection.hide()
        self.protection.currentIndexChanged.connect(self.check_power)
        self.notice = QLabel()
        self.notice.hide()
        layout.addWidget(self.notice)
        self.end = None
        self.total_ms = 0
        self.inhibitor = ExitStack()
        self.expiry = QTimer(self, singleShot=True)
        self.expiry.setTimerType(Qt.PreciseTimer)
        self.countdown = QTimer(self, interval=1000)
        self.countdown.timeout.connect(self.update_cup)
        self.update_cup()
        self.expiry.timeout.connect(lambda: self.awake.setCurrentIndex(0))
        self.awake.currentIndexChanged.connect(self.keep_awake)
        quit_text = tr_text("Sair", "Quit")
        quit_button = QPushButton(quit_text)
        quit_button.clicked.connect(QApplication.quit)
        footer.addWidget(quit_button)

        self.tray_key = None
        self.tray = QSystemTrayIcon(self.windowIcon(), self)
        self.menu = QMenu(self)
        self.menu.addAction(TITLE, self.reveal)
        self.menu.addAction(quit_text, QApplication.quit)
        self.tray.setContextMenu(self.menu)
        self.tray.activated.connect(self.activate)
        self.tray.show()
        self.timer = QTimer(self, singleShot=True)
        self.timer.timeout.connect(self.refresh)
        self.busy = False
        self.thread = QThread(self)
        self.reader = Reader()
        self.reader.moveToThread(self.thread)
        self.request.connect(self.reader.read)
        self.reader.ready.connect(self.render)
        self.thread.finished.connect(self.reader.deleteLater)
        self.thread.start()
        QApplication.instance().aboutToQuit.connect(self.shutdown)

    def choice(self, layout, key, options, default):
        box = QComboBox()
        box.addItems(options)
        index = self.settings.value(key, default, type=int)
        box.setCurrentIndex(index if 0 <= index < len(options) else default)
        box.currentIndexChanged.connect(
            lambda value: self.settings.setValue(key, value)
        )
        layout.addWidget(box)
        return box

    def check_power(self):
        limit = [0, 1, 10, 20, 30][self.protection.currentIndex()]
        blocked = battery_blocks(limit, self.battery)
        if blocked:
            self.awake.setCurrentIndex(0)
            self.notice.setText(
                tr_text("Proteção da bateria ativa", "Battery protection active")
            )
        self.notice.setVisible(blocked)
        return blocked

    def change_mode(self, computer_only):
        self.settings.setValue("computerOnly", computer_only)
        if self.awake.currentIndex():
            self.inhibitor.close()
            self.acquire()
        self.update_cup()

    def acquire(self):
        mode = keep.running if self.computer.isChecked() else keep.presenting
        try:
            self.inhibitor.enter_context(mode(on_fail="error"))
            return True
        except (ActivationError, OSError) as error:
            self.awake.setCurrentIndex(0)
            QMessageBox.warning(self, TITLE, str(error))
            return False

    def choose_time(self):
        dialog = QDialog(self)
        dialog.setWindowTitle(tr_text("Manter ativo até", "Keep awake until"))
        layout = QVBoxLayout(dialog)
        field = QTimeEdit(QTime.currentTime().addSecs(3600))
        field.setDisplayFormat("HH:mm")
        layout.addWidget(field)
        preview = QLabel()
        layout.addWidget(preview)
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        buttons.accepted.connect(dialog.accept)
        buttons.rejected.connect(dialog.reject)
        layout.addWidget(buttons)

        def update():
            now = datetime.now()
            selected = field.time()
            dialog.target = deadline(now, selected.hour(), selected.minute())
            day = (
                tr_text("Hoje", "Today")
                if dialog.target.date() == now.date()
                else tr_text("Amanhã", "Tomorrow")
            )
            preview.setText(f"{day} · {dialog.target:%H:%M}")

        field.timeChanged.connect(update)
        update()
        if dialog.exec() == QDialog.Accepted:
            self.start_until(dialog.target)
        dialog.deleteLater()

    def display_target(self, target):
        self.awake.blockSignals(True)
        if self.awake.count() == 7:
            self.awake.addItem("")
        self.awake.setItemText(7, target.strftime("%H:%M"))
        self.awake.setCurrentIndex(7)
        self.awake.blockSignals(False)

    def start_until(self, target):
        ms = round((target.timestamp() - datetime.now().timestamp()) * 1000)
        if ms <= 0 or self.check_power():
            return
        if not self.awake.currentIndex() and not self.acquire():
            return
        self.display_target(target)
        self.arm(target, ms)

    def keep_awake(self, index):
        if index == 7:
            return
        if self.awake.count() > 7:
            self.awake.removeItem(7)
        self.expiry.stop()
        self.countdown.stop()
        self.end = None
        self.inhibitor.close()
        if not index:
            self.update_cup()
            return
        if self.check_power() or not self.acquire():
            return
        minutes = [0, 15, 30, 60, 120, 240, 0][index]
        if minutes:
            ms = minutes * 60000
            self.arm(datetime.fromtimestamp(datetime.now().timestamp() + ms / 1000), ms)
        else:
            self.update_cup()

    def arm(self, target, ms):
        self.end = target
        self.total_ms = ms
        self.expiry.start(ms)
        if self.panel_visible():
            self.countdown.start()
        self.update_cup()

    def extend(self):
        if not self.expiry.isActive():
            return
        remaining = self.expiry.remainingTime() + 900000
        self.total_ms += 900000
        self.end = datetime.fromtimestamp(self.end.timestamp() + 900)
        self.expiry.start(remaining)
        self.display_target(self.end)
        self.update_cup()

    def update_cup(self):
        self.extra.setVisible(self.expiry.isActive())
        text = (
            tr_text("Computador", "Computer")
            if self.computer.isChecked()
            else tr_text("Tela ativa", "Keep awake")
        )
        self.awake_label.setToolTip(
            self.end.strftime("%d/%m %H:%M") if self.end else ""
        )
        fraction = 1.0 if self.awake.currentIndex() else 0.0
        if self.expiry.isActive():
            remaining = max(0, self.expiry.remainingTime())
            fraction = min(1.0, remaining / self.total_ms)
            minutes, seconds = divmod((remaining + 999) // 1000, 60)
            text = f"{minutes // 60}:{minutes % 60:02}:{seconds:02}"
        height = self.cup.liquid_height
        self.cup.fraction = fraction
        if self.cup.liquid_height != height:
            self.cup.update()
        self.awake_label.setText(text)

    def shutdown(self):
        self.timer.stop()
        self.thread.quit()
        self.thread.wait()
        if self.reader.monitor:
            self.reader.monitor.close()
        self.inhibitor.close()

    def reveal(self):
        self.showNormal()
        self.raise_()
        self.activateWindow()

    def activate(self, reason):
        if reason == QSystemTrayIcon.Trigger:
            if self.isVisible() and not self.isMinimized():
                self.hide()
            else:
                self.reveal()

    def closeEvent(self, event):
        if QSystemTrayIcon.isSystemTrayAvailable():
            event.ignore()
            self.hide()
        else:
            event.accept()

    def panel_visible(self):
        return self.isVisible() and not self.isMinimized()

    def hideEvent(self, event):
        self.countdown.stop()
        self.timer.start(5000)
        super().hideEvent(event)

    def showEvent(self, event):
        super().showEvent(event)
        if self.expiry.isActive() and self.panel_visible():
            self.update_cup()
            self.countdown.start()
        self.refresh()

    def schedule(self):
        seconds = (1, 2, 5)[self.interval.currentIndex()] if self.panel_visible() else 5
        self.timer.start(seconds * 1000)

    def refresh(self):
        if not self.busy:
            self.busy = True
            self.request.emit(self.panel_visible())

    @Slot(object)
    def render(self, sample):
        self.busy = False
        self.schedule()
        if isinstance(sample, Exception):
            self.cpu.setText("CPU   —")
            self.tray.setToolTip(str(sample))
            return
        self.battery = sample.battery
        self.protection.setVisible(self.battery is not None)
        self.check_power()
        if self.end and datetime.now().timestamp() >= self.end.timestamp():
            self.awake.setCurrentIndex(0)
        key = (round(sample.cpu), sample.critical)
        if key != self.tray_key:
            self.tray.setIcon(icon(*key))
            self.tray_key = key
        tooltip = f"{TITLE}   CPU {sample.cpu:.0f}%   RAM {sample.ram.percent:.0f}%"
        if self.tray.toolTip() != tooltip:
            self.tray.setToolTip(tooltip)
        if not self.panel_visible():
            return
        gpu = f"    GPU {sample.gpu:.0f}%" if sample.gpu is not None else ""
        self.cpu.setText(f"CPU {sample.cpu:.0f}%{gpu}")
        self.cpu.setStyleSheet(f"color:{RED if sample.critical else ACCENT}")
        self.chart.history = sample.history
        self.chart.critical = sample.critical
        self.chart.update()
        for label, metric in zip(self.values, (sample.ram, sample.swap, sample.disk)):
            used = (
                metric.total - metric.available
                if metric is sample.ram
                else metric.used
                if metric
                else 0
            )
            label.setText(
                f"{used / GIB:.1f} / {metric.total / GIB:.1f} GiB" if metric else "—"
            )
        for label, pair in zip(self.values[3:], (sample.io, sample.network)):
            label.setText(" / ".join(map(speed, pair)) if pair else "—")
        battery = sample.battery
        self.values[5].setText(
            f"{battery.percent:.0f}%{'  ⚡' if battery.power_plugged else ''}"
            if battery
            else "—"
        )
        temp = sample.temperature
        self.values[6].setText(f"{temp:.0f} °C" if temp is not None else "—")
        self.processes = sample.processes
        self.show_rows()

    def show_rows(self):
        index = self.sort.currentIndex() + 1
        top = sorted(self.processes, key=lambda row: row[index], reverse=True)[:4]
        for i, (name, usage) in enumerate(self.rows):
            if i >= len(top):
                name.clear()
                usage.clear()
                continue
            title, cpu, memory = top[i]
            name.setText(name.fontMetrics().elidedText(title, Qt.ElideRight, 215))
            cpu_text = f"{cpu:.2f}%" if 0 < cpu < 1 else f"{cpu:.1f}%"
            usage.setText(cpu_text if index == 1 else f"{memory / 2**20:.0f} MiB")


if __name__ == "__main__":
    app = QApplication(sys.argv)
    panel = Panel()
    panel.show()
    sys.exit(app.exec())
