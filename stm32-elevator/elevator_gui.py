"""
STM32 엘리베이터 모니터/제어 GUI

실행:  pip install -r requirements.txt
       python elevator_gui.py

- Nucleo USB 를 꽂으면 생기는 "STMicroelectronics STLink Virtual COM Port" 를 선택하고 [연결]
- 연결되면 0.2초마다 상태를 요청해서 화면을 갱신합니다.
- 키보드: 1/2/3 = 층 호출, Space = START, E = 이머전시 진입/해제
"""
import sys
import time

try:
    from PyQt5 import QtCore, QtGui, QtWidgets
    Signal = QtCore.pyqtSignal
except ImportError:  # PyQt5 가 없으면 PySide6 로
    from PySide6 import QtCore, QtGui, QtWidgets
    Signal = QtCore.Signal

import serial
import serial.tools.list_ports

import protocol as P

BAUDRATE = 115200
POLL_MS = 200            # 상태 요청 주기
LINK_TIMEOUT_S = 1.0     # 이 시간 동안 상태 응답이 없으면 "응답 없음"


# ---------------------------------------------------------------- 시리얼 연결
class SerialLink(QtCore.QObject):
    packet = Signal(int, bytes)       # (cmd, payload)
    tx = Signal(bytes)
    rx = Signal(bytes)
    error = Signal(str)
    closed = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self.ser = None
        self.parser = P.PacketParser()
        self.timer = QtCore.QTimer(self)
        self.timer.timeout.connect(self._poll)

    @property
    def is_open(self):
        return self.ser is not None and self.ser.is_open

    def open(self, port):
        self.close()
        self.ser = serial.Serial(port, BAUDRATE, timeout=0, write_timeout=0.2)
        self.ser.reset_input_buffer()
        self.parser.reset()
        self.timer.start(10)

    def close(self):
        self.timer.stop()
        if self.ser is not None:
            try:
                self.ser.close()
            except Exception:
                pass
            self.ser = None
            self.closed.emit()

    def send(self, cmd, payload=b""):
        if not self.is_open:
            return False
        data = P.build_packet(cmd, payload)
        try:
            self.ser.write(data)
        except Exception as e:
            self.error.emit("송신 실패: %s" % e)
            self.close()
            return False
        self.tx.emit(data)
        return True

    def _poll(self):
        try:
            n = self.ser.in_waiting
            data = self.ser.read(n) if n else b""
        except Exception as e:
            self.error.emit("수신 실패 (케이블이 빠졌나요?): %s" % e)
            self.close()
            return
        if data:
            self.rx.emit(data)
            for cmd, payload in self.parser.feed(data):
                self.packet.emit(cmd, payload)


# ---------------------------------------------------------------- 엘리베이터 그림
class ShaftWidget(QtWidgets.QWidget):
    FLOORS = 3

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setMinimumSize(230, 420)
        self.status = None
        self.online = False
        self.offline_text = "연결 안 됨"
        self._shown_pos = 1.0     # 그려지는 카 위치 (층 단위, 부드럽게 따라감)
        self._goal_pos = 1.0
        self._blink = False
        anim = QtCore.QTimer(self)
        anim.timeout.connect(self._animate)
        anim.start(30)
        blink = QtCore.QTimer(self)
        blink.timeout.connect(self._toggle_blink)
        blink.start(400)

    def set_status(self, st, online, offline_text="연결 안 됨"):
        self.status = st
        self.online = online
        self.offline_text = offline_text
        if st is not None:
            self._goal_pos = self._estimate_pos(st)
        self.update()

    @staticmethod
    def _estimate_pos(st):
        """층 센서만으로 위치 추정: 센서에 걸려 있으면 그 층, 이동 중이면 다음 층 쪽으로 반 칸."""
        for f in (1, 2, 3):
            if st.sensor_mask == (1 << (f - 1)):
                return float(f)
        base = st.cur_floor if 1 <= st.cur_floor <= 3 else 1
        if st.state == P.STATE_BUSY:
            step = 0.5 if st.direction == P.DIR_UP else -0.5
            return max(1.0, min(3.0, base + step))
        return float(base)

    def _animate(self):
        diff = self._goal_pos - self._shown_pos
        if abs(diff) > 0.002:
            self._shown_pos += diff * 0.15
            self.update()

    def _toggle_blink(self):
        self._blink = not self._blink
        if self.status is not None and self.status.state in (P.STATE_EMERGENCY, P.STATE_READY):
            self.update()

    def paintEvent(self, event):
        qp = QtGui.QPainter(self)
        qp.setRenderHint(QtGui.QPainter.Antialiasing)
        w, h = self.width(), self.height()
        top, bottom = 16, h - 16
        fh = (bottom - top) / self.FLOORS
        shaft = QtCore.QRectF(70, top, w - 120, bottom - top)
        st = self.status

        # 승강로
        qp.setPen(QtGui.QPen(QtGui.QColor("#555"), 2))
        qp.setBrush(QtGui.QColor("#f2f2f2"))
        qp.drawRect(shaft)

        font = qp.font()
        font.setPointSize(13)
        font.setBold(True)
        qp.setFont(font)
        for f in range(1, self.FLOORS + 1):
            y0 = top + (self.FLOORS - f) * fh
            # 층 경계선
            if f < self.FLOORS:
                qp.setPen(QtGui.QPen(QtGui.QColor("#bbb"), 1, QtCore.Qt.DashLine))
                qp.drawLine(QtCore.QPointF(shaft.left(), y0 + fh), QtCore.QPointF(shaft.right(), y0 + fh))
            # 층 이름 (목표 층은 강조)
            is_target = st is not None and st.target_floor == f and st.state in (P.STATE_READY, P.STATE_BUSY)
            label = QtCore.QRectF(4, y0, 60, fh)
            if is_target:
                qp.setPen(QtCore.Qt.NoPen)
                qp.setBrush(QtGui.QColor("#ffd54f"))
                qp.drawRoundedRect(QtCore.QRectF(10, y0 + fh / 2 - 16, 50, 32), 6, 6)
            qp.setPen(QtGui.QColor("#222"))
            qp.drawText(label, QtCore.Qt.AlignCenter, "%dF" % f)
            # 차광센서 표시
            on = st is not None and st.sensor(f)
            qp.setPen(QtGui.QPen(QtGui.QColor("#333"), 1))
            qp.setBrush(QtGui.QColor("#43a047") if on else QtGui.QColor("#cfcfcf"))
            qp.drawEllipse(QtCore.QPointF(shaft.right() + 22, y0 + fh / 2), 9, 9)

        # 카
        car_h = fh * 0.72
        car_w = shaft.width() - 24
        cy = top + (self.FLOORS - self._shown_pos) * fh + fh / 2
        car = QtCore.QRectF(shaft.left() + 12, cy - car_h / 2, car_w, car_h)
        emergency = st is not None and st.state == P.STATE_EMERGENCY
        border = QtGui.QColor("#e53935") if emergency else QtGui.QColor("#37474f")
        qp.setPen(QtGui.QPen(border, 4 if emergency else 2))
        qp.setBrush(QtGui.QColor("#90a4ae") if self.online else QtGui.QColor("#cfd8dc"))
        qp.drawRect(car)

        # 도어 (닫힘 = 틈 없음, 움직이는 중 = 반, 열림 = 크게)
        gap_ratio = 0.0
        if st is not None:
            if st.door_move in (1, 2):
                gap_ratio = 0.35
            elif not st.door_closed:
                gap_ratio = 0.7
        inner = car.adjusted(6, 6, -6, -6)
        half = inner.width() / 2
        panel_w = half * (1 - gap_ratio)
        qp.setPen(QtGui.QPen(QtGui.QColor("#455a64"), 1))
        qp.setBrush(QtGui.QColor("#cfd8dc"))
        qp.drawRect(QtCore.QRectF(inner.left(), inner.top(), panel_w, inner.height()))
        qp.drawRect(QtCore.QRectF(inner.right() - panel_w, inner.top(), panel_w, inner.height()))

        # 이동 방향 / 비상 표시
        if st is not None:
            text = ""
            if st.state == P.STATE_BUSY:
                text = "▲" if st.direction == P.DIR_UP else "▼"
            elif emergency and self._blink:
                text = "비상"
            if text:
                font.setPointSize(18 if len(text) == 1 else 14)
                qp.setFont(font)
                qp.setPen(QtGui.QColor("#e53935") if emergency else QtGui.QColor("#1565c0"))
                qp.drawText(car, QtCore.Qt.AlignCenter, text)
        if not self.online:
            font.setPointSize(11)
            qp.setFont(font)
            qp.setPen(QtGui.QColor("#888"))
            qp.drawText(shaft, QtCore.Qt.AlignCenter, self.offline_text)
        qp.end()


# ---------------------------------------------------------------- 메인 창
class MainWindow(QtWidgets.QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("STM32 엘리베이터 컨트롤러")
        self.link = SerialLink(self)
        self.status = None
        self.last_status_time = 0.0

        self.link.packet.connect(self.on_packet)
        self.link.tx.connect(lambda d: self.log_packet("TX", d))
        self.link.error.connect(self.on_link_error)
        self.link.closed.connect(self.on_link_closed)

        central = QtWidgets.QWidget()
        self.setCentralWidget(central)
        root = QtWidgets.QVBoxLayout(central)

        # --- 연결 줄
        conn = QtWidgets.QHBoxLayout()
        self.port_combo = QtWidgets.QComboBox()
        self.port_combo.setMinimumWidth(320)
        self.refresh_btn = QtWidgets.QPushButton("새로고침")
        self.connect_btn = QtWidgets.QPushButton("연결")
        self.link_label = QtWidgets.QLabel("● 연결 안 됨")
        self.link_label.setStyleSheet("color:#888; font-weight:bold;")
        conn.addWidget(QtWidgets.QLabel("포트"))
        conn.addWidget(self.port_combo, 1)
        conn.addWidget(self.refresh_btn)
        conn.addWidget(self.connect_btn)
        conn.addSpacing(12)
        conn.addWidget(self.link_label)
        root.addLayout(conn)

        body = QtWidgets.QHBoxLayout()
        root.addLayout(body, 1)

        # --- 왼쪽: 승강로 그림
        self.shaft = ShaftWidget()
        body.addWidget(self.shaft, 0)

        # --- 가운데: 조작 패널
        panel = QtWidgets.QGroupBox("조작")
        pv = QtWidgets.QVBoxLayout(panel)
        self.floor_btns = {}
        for f in (3, 2, 1):
            b = QtWidgets.QPushButton("%dF" % f)
            b.setMinimumSize(110, 60)
            b.setStyleSheet(self._btn_style("#1976d2"))
            b.setFocusPolicy(QtCore.Qt.NoFocus)
            b.clicked.connect(lambda _=False, fl=f: self.call_floor(fl))
            pv.addWidget(b)
            self.floor_btns[f] = b
        pv.addSpacing(10)
        self.start_btn = QtWidgets.QPushButton("START")
        self.start_btn.setMinimumHeight(56)
        self.start_btn.setStyleSheet(self._btn_style("#2e7d32"))
        self.start_btn.setFocusPolicy(QtCore.Qt.NoFocus)
        self.start_btn.clicked.connect(self.send_start)
        pv.addWidget(self.start_btn)
        pv.addSpacing(10)
        self.emerg_btn = QtWidgets.QPushButton("비상 정지")
        self.emerg_btn.setMinimumHeight(64)
        self.emerg_btn.setStyleSheet(self._btn_style("#c62828"))
        self.emerg_btn.setFocusPolicy(QtCore.Qt.NoFocus)
        self.emerg_btn.clicked.connect(self.toggle_emergency)
        pv.addWidget(self.emerg_btn)
        pv.addStretch(1)
        body.addWidget(panel, 0)

        # --- 오른쪽: 상태 표시
        info = QtWidgets.QGroupBox("상태")
        form = QtWidgets.QFormLayout(info)
        self.v = {}
        for key, title in [("state", "동작 상태"), ("cur", "현재 층"), ("target", "목표 층"),
                           ("dir", "방향"), ("sensor", "층 센서"), ("door", "도어"),
                           ("th", "온도 / 습도"), ("clock", "보드 시간")]:
            lab = QtWidgets.QLabel("-")
            lab.setStyleSheet("font-size:15px;")
            form.addRow(title, lab)
            self.v[key] = lab
        self.v["state"].setStyleSheet("font-size:18px; font-weight:bold;")
        body.addWidget(info, 1)

        # --- 아래: 통신 로그
        logbox = QtWidgets.QGroupBox("통신 로그")
        lv = QtWidgets.QVBoxLayout(logbox)
        opt = QtWidgets.QHBoxLayout()
        self.show_poll = QtWidgets.QCheckBox("상태 요청/응답도 표시")
        clear_btn = QtWidgets.QPushButton("지우기")
        opt.addWidget(self.show_poll)
        opt.addStretch(1)
        opt.addWidget(clear_btn)
        lv.addLayout(opt)
        self.log = QtWidgets.QPlainTextEdit()
        self.log.setReadOnly(True)
        self.log.setMaximumBlockCount(500)
        self.log.setFont(QtGui.QFontDatabase.systemFont(QtGui.QFontDatabase.FixedFont))
        self.log.setMinimumHeight(140)
        lv.addWidget(self.log)
        clear_btn.clicked.connect(self.log.clear)
        root.addWidget(logbox)

        self.statusBar().showMessage("포트를 고르고 [연결]을 누르세요.")

        self.refresh_btn.clicked.connect(self.refresh_ports)
        self.connect_btn.clicked.connect(self.toggle_connect)

        self.poll_timer = QtCore.QTimer(self)
        self.poll_timer.timeout.connect(self.poll)

        for key, fn in [("1", lambda: self.call_floor(1)), ("2", lambda: self.call_floor(2)),
                        ("3", lambda: self.call_floor(3)), ("Space", self.send_start),
                        ("E", self.toggle_emergency)]:
            sc = QtWidgets.QShortcut(QtGui.QKeySequence(key), self) if hasattr(QtWidgets, "QShortcut") \
                else QtGui.QShortcut(QtGui.QKeySequence(key), self)
            sc.activated.connect(fn)

        self.refresh_ports()
        self.update_view()

    @staticmethod
    def _btn_style(color):
        return ("QPushButton{background:%s; color:white; font-size:18px; font-weight:bold;"
                " border-radius:8px; padding:6px;}"
                "QPushButton:disabled{background:#bdbdbd; color:#eee;}"
                "QPushButton:pressed{background:#333;}" % color)

    # ---------------- 연결
    def refresh_ports(self):
        current = self.port_combo.currentData()
        self.port_combo.clear()
        best = -1
        for i, p in enumerate(sorted(serial.tools.list_ports.comports(), key=lambda x: x.device)):
            self.port_combo.addItem("%s  -  %s" % (p.device, p.description), p.device)
            text = (p.description or "") + " " + (p.manufacturer or "")
            if best < 0 and ("STLink" in text or "STMicro" in text or "ST-Link" in text):
                best = i
        if current is not None:
            idx = self.port_combo.findData(current)
            if idx >= 0:
                best = idx
        if best >= 0:
            self.port_combo.setCurrentIndex(best)
        if self.port_combo.count() == 0:
            self.statusBar().showMessage("COM 포트가 없습니다. 보드 USB 를 꽂고 [새로고침]을 누르세요.")

    def toggle_connect(self):
        if self.link.is_open:
            self.link.close()
            return
        port = self.port_combo.currentData()
        if not port:
            self.statusBar().showMessage("선택된 포트가 없습니다.")
            return
        try:
            self.link.open(port)
        except Exception as e:
            QtWidgets.QMessageBox.warning(self, "연결 실패",
                                          "%s 를 열 수 없습니다.\n\n%s\n\n"
                                          "다른 프로그램(시리얼 모니터 등)이 포트를 쓰고 있지 않은지 확인하세요." % (port, e))
            return
        self.connect_btn.setText("연결 끊기")
        self.port_combo.setEnabled(False)
        self.refresh_btn.setEnabled(False)
        self.statusBar().showMessage("%s 연결됨 (%d bps)" % (port, BAUDRATE))
        self.last_status_time = 0.0
        self.poll()
        self.poll_timer.start(POLL_MS)
        self.update_view()

    def on_link_closed(self):
        self.poll_timer.stop()
        self.connect_btn.setText("연결")
        self.port_combo.setEnabled(True)
        self.refresh_btn.setEnabled(True)
        self.status = None
        self.statusBar().showMessage("연결이 끊어졌습니다.")
        self.update_link_label()
        self.update_view()

    def on_link_error(self, msg):
        self.statusBar().showMessage(msg)
        self.log.appendPlainText("[오류] " + msg)

    # ---------------- 명령
    def poll(self):
        self.link.send(P.CMD_STATUS_REQ)
        self.update_link_label()

    def call_floor(self, floor):
        if self.floor_btns[floor].isEnabled():
            self.link.send(P.CMD_CALL_FLOOR, bytes([floor]))

    def send_start(self):
        if self.start_btn.isEnabled():
            self.link.send(P.CMD_START)

    def toggle_emergency(self):
        if not self.emerg_btn.isEnabled():
            return
        enter = not (self.status is not None and self.status.state == P.STATE_EMERGENCY)
        self.link.send(P.CMD_EMERGENCY, bytes([1 if enter else 0]))

    # ---------------- 수신
    def on_packet(self, cmd, payload):
        raw = bytes([P.PKT_START, len(payload) + 1, cmd]) + payload
        raw += bytes([(len(payload) + 1 + cmd + sum(payload)) & 0xFF])
        self.log_packet("RX", raw, cmd, payload)
        if cmd == P.CMD_STATUS_RSP:
            try:
                self.status = P.ElevatorStatus.from_payload(payload)
            except ValueError as e:
                self.on_link_error(str(e))
                return
            self.last_status_time = time.monotonic()
            self.update_view()
        elif cmd in (P.CMD_CALL_FLOOR_RSP, P.CMD_START_RSP, P.CMD_EMERGENCY_RSP):
            ok = len(payload) >= 1 and payload[0] == P.RSP_OK
            name = P.CMD_NAMES.get(cmd, "").replace(" 응답", "")
            if ok:
                self.statusBar().showMessage("%s 완료" % name, 2000)
            elif cmd == P.CMD_CALL_FLOOR_RSP:
                self.statusBar().showMessage("층 호출 거부: 이동 중이거나 비상 상태입니다.", 3000)
            else:
                self.statusBar().showMessage("%s 실패" % name, 3000)

    def log_packet(self, direction, data, cmd=None, payload=None):
        if cmd is None and len(data) >= 3:
            cmd = data[2]
        if cmd in (P.CMD_STATUS_REQ, P.CMD_STATUS_RSP) and not self.show_poll.isChecked():
            return
        name = P.CMD_NAMES.get(cmd, "0x%02X" % cmd if cmd is not None else "?")
        extra = ""
        if cmd in (P.CMD_CALL_FLOOR_RSP, P.CMD_START_RSP, P.CMD_EMERGENCY_RSP) and payload:
            extra = "  → OK" if payload[0] == P.RSP_OK else "  → ERR"
        elif cmd == P.CMD_CALL_FLOOR and len(data) >= 5:
            extra = "  (%dF)" % data[3]
        elif cmd == P.CMD_EMERGENCY and len(data) >= 5:
            extra = "  (진입)" if data[3] == 1 else "  (해제)"
        self.log.appendPlainText("%s %s  %-30s %s%s" % (time.strftime("%H:%M:%S"), direction,
                                                       P.hexstr(data), name, extra))

    # ---------------- 화면 갱신
    def link_ok(self):
        return self.link.is_open and (time.monotonic() - self.last_status_time) < LINK_TIMEOUT_S

    def update_link_label(self):
        if not self.link.is_open:
            text, color = "● 연결 안 됨", "#888"
        elif self.link_ok():
            text, color = "● 통신 정상", "#2e7d32"
        elif self.last_status_time == 0.0:
            text, color = "● 보드 응답 기다리는 중...", "#f57f17"
        else:
            text, color = "● 응답 없음 (보드 전원/펌웨어 확인)", "#e53935"
        self.link_label.setText(text)
        self.link_label.setStyleSheet("color:%s; font-weight:bold;" % color)
        if self.link.is_open and not self.link_ok():
            self.update_view()

    def update_view(self):
        online = self.link_ok()
        st = self.status if online else None
        self.shaft.set_status(st, online, "응답 없음" if self.link.is_open else "연결 안 됨")

        state = st.state if st else None
        for f, b in self.floor_btns.items():
            b.setEnabled(online and state in (P.STATE_STOP, P.STATE_READY))
            selected = st is not None and st.target_floor == f and state in (P.STATE_READY, P.STATE_BUSY)
            b.setStyleSheet(self._btn_style("#f9a825" if selected else "#1976d2"))
        self.start_btn.setEnabled(online and state == P.STATE_READY)
        self.emerg_btn.setEnabled(online)
        if state == P.STATE_EMERGENCY:
            self.emerg_btn.setText("비상 해제")
            self.emerg_btn.setStyleSheet(self._btn_style("#6d4c41"))
        else:
            self.emerg_btn.setText("비상 정지")
            self.emerg_btn.setStyleSheet(self._btn_style("#c62828"))

        if st is None:
            for lab in self.v.values():
                lab.setText("-")
            self.v["state"].setStyleSheet("font-size:18px; font-weight:bold; color:#888;")
            return
        colors = {P.STATE_STOP: "#37474f", P.STATE_READY: "#f57f17",
                  P.STATE_BUSY: "#1565c0", P.STATE_EMERGENCY: "#c62828"}
        self.v["state"].setText(st.state_name)
        self.v["state"].setStyleSheet("font-size:18px; font-weight:bold; color:%s;" % colors.get(st.state, "#000"))
        self.v["cur"].setText("%dF" % st.cur_floor)
        self.v["target"].setText("%dF" % st.target_floor if st.state in (P.STATE_READY, P.STATE_BUSY) else "-")
        self.v["dir"].setText(("▲ 상승" if st.direction == P.DIR_UP else "▼ 하강")
                              if st.state in (P.STATE_READY, P.STATE_BUSY) else "-")
        self.v["sensor"].setText("  ".join("%dF %s" % (f, "●" if st.sensor(f) else "○") for f in (1, 2, 3)))
        self.v["door"].setText(st.door_name)
        self.v["th"].setText("%d ℃ / %d %%" % (st.temp, st.humid))
        self.v["clock"].setText("%02d:%02d:%02d" % (st.hour, st.minute, st.second))

    def closeEvent(self, event):
        self.link.close()
        super().closeEvent(event)


def main():
    app = QtWidgets.QApplication(sys.argv)
    win = MainWindow()
    win.resize(980, 720)
    win.show()
    run = app.exec if hasattr(app, "exec") else app.exec_
    sys.exit(run())


if __name__ == "__main__":
    main()
