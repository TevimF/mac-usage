import os
import tempfile
import unittest
from contextlib import contextmanager
from datetime import datetime, timedelta
from types import SimpleNamespace
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from main import Panel, QApplication
from metrics import Monitor, rates
from PySide6.QtCore import QEventLoop, QSettings, QTimer
from session import battery_blocks, deadline


class MetricsTests(unittest.TestCase):
    def test_clock(self):
        now = datetime(2026, 12, 31, 14, 30, 15)
        self.assertEqual(deadline(now, 15, 0), datetime(2026, 12, 31, 15, 0))
        self.assertEqual(deadline(now, 14, 30), datetime(2027, 1, 1, 14, 30))
        self.assertEqual(deadline(now, 0, 0), datetime(2027, 1, 1))

    def test_battery(self):
        battery = SimpleNamespace(percent=20, power_plugged=True)
        self.assertFalse(battery_blocks(20, battery))
        self.assertFalse(battery_blocks(1, None))
        battery.power_plugged = False
        self.assertTrue(battery_blocks(20, battery))
        self.assertFalse(battery_blocks(10, battery))
        self.assertFalse(battery_blocks(0, battery))
        self.assertTrue(battery_blocks(1, battery))

    def test_rates(self):
        self.assertIsNone(rates(None, (1, 2), 1))
        self.assertIsNone(rates((1, 2), None, 1))
        self.assertIsNone(rates((1, 2), (3, 4), 0))
        self.assertEqual(rates((10, 3), (5, 13), 2), (0, 5))

    def test_alert(self):
        monitor = Monitor()
        with (
            patch("metrics.time") as clock,
            patch("metrics.ps.cpu_percent", side_effect=[91, 95, 99, 90]),
            patch.object(monitor, "processes") as processes,
        ):
            clock.monotonic.side_effect = [100, 109, 110, 111]
            self.assertEqual(
                [monitor.read(False).critical for _ in range(4)],
                [False, False, True, False],
            )
            processes.assert_not_called()

    def test_host(self):
        monitor = Monitor()
        monitor.read(False)
        sample = monitor.read(True)
        self.assertGreater(sample.ram.total, 0)
        self.assertGreater(sample.disk.total, 0)
        self.assertTrue(sample.processes)
        self.assertTrue(0 <= sample.cpu <= 100)


class PanelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])
        cls.storage = tempfile.TemporaryDirectory()

    @classmethod
    def tearDownClass(cls):
        cls.storage.cleanup()

    def test_panel(self):
        panel = Panel(
            QSettings(os.path.join(self.storage.name, "test.ini"), QSettings.IniFormat)
        )
        self.addCleanup(panel.shutdown)
        loop = QEventLoop()
        panel.reader.ready.connect(loop.quit)
        QTimer.singleShot(10000, loop.quit)
        panel.show()
        loop.exec()
        self.assertTrue(panel.processes, panel.tray.toolTip())
        self.assertIn("GiB", panel.values[0].text())
        sample = Monitor().read(False)
        with patch.object(panel.tray, "setIcon") as set_icon:
            panel.tray_key = None
            panel.render(sample)
            panel.render(sample)
            set_icon.assert_called_once()
        panel.processes = [("example", 10, 1048576)]
        panel.sort.setCurrentIndex(1)
        self.assertIn("MiB", panel.rows[0][1].text())
        panel.hide()
        panel.schedule()
        self.assertEqual(panel.timer.interval(), 5000)
        panel.reveal()
        self.assertTrue(panel.isVisible())

        active = []

        @contextmanager
        def presenting(on_fail):
            active.append(True)
            try:
                yield
            finally:
                active.pop()

        with patch("main.keep.presenting", presenting):
            panel.awake.setCurrentIndex(1)
            self.assertTrue(active)
            self.assertTrue(panel.countdown.isActive())
            panel.hide()
            self.assertFalse(panel.countdown.isActive())
            self.assertTrue(panel.expiry.isActive())
            self.assertTrue(active)
            panel.reveal()
            self.assertTrue(panel.countdown.isActive())
            self.assertEqual(panel.expiry.interval(), 900000)
            self.assertGreater(panel.cup.fraction, 0.99)
            with patch.object(panel.expiry, "remainingTime", return_value=450000):
                panel.update_cup()
                self.assertEqual(panel.cup.fraction, 0.5)
                self.assertEqual(panel.awake_label.text(), "0:07:30")
            with patch.object(panel.expiry, "remainingTime", return_value=1000):
                panel.update_cup()
                self.assertEqual(panel.cup.liquid_height, 3)
            end = panel.end
            panel.extra.click()
            self.assertEqual(panel.total_ms, 1800000)
            self.assertEqual(panel.end.timestamp() - end.timestamp(), 900)
            with patch("main.keep.running", wraps=presenting) as running:
                panel.computer.setChecked(True)
                running.assert_called_once()
                self.assertEqual(panel.end.timestamp() - end.timestamp(), 900)
                panel.computer.setChecked(False)
            target = datetime.now() + timedelta(hours=1)
            panel.start_until(target)
            self.assertEqual(panel.end, target)
            self.assertEqual(panel.awake.currentIndex(), 7)
            panel.battery = SimpleNamespace(percent=20, power_plugged=False)
            panel.protection.setCurrentIndex(3)
            self.assertFalse(active)
            self.assertFalse(panel.expiry.isActive())
            self.assertEqual(panel.awake.currentIndex(), 0)
            panel.awake.setCurrentIndex(1)
            self.assertFalse(active)
            panel.protection.setCurrentIndex(0)
            panel.awake.setCurrentIndex(6)
            self.assertEqual(panel.cup.fraction, 1)
            self.assertFalse(panel.countdown.isActive())
            panel.awake.setCurrentIndex(5)
            panel.expiry.timeout.emit()
            self.assertEqual(panel.cup.fraction, 0)
            self.assertEqual(panel.cup.liquid_height, 0)
            self.assertFalse(active)
        panel.tray.hide()
        panel.hide()


if __name__ == "__main__":
    unittest.main()
