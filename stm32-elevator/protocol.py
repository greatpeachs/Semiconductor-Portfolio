"""
STM32 엘리베이터 UART 프로토콜 (펌웨어 uart_protocol.h 와 같은 내용)

패킷: [0xAA][LEN][CMD][PAYLOAD ...][CHK]
  LEN = 1 + payload 길이
  CHK = (LEN + CMD + payload 합) & 0xFF
응답 CMD = 요청 CMD + 0x80

Qt 없이도 import 할 수 있게 분리해 두었습니다 (테스트/다른 프로그램에서 재사용).
"""
from dataclasses import dataclass

PKT_START = 0xAA
PKT_MAX_LEN = 16

# PC -> STM32
CMD_LED0_SET = 0x10
CMD_LED1_SET = 0x11
CMD_LED2_SET = 0x12
CMD_LED3_SET = 0x13
CMD_LED_STATUS_REQ = 0x14
CMD_TEMP_HUMID_REQ = 0x20
CMD_DISTANCE_REQ = 0x30
CMD_CALL_FLOOR = 0x40      # payload: [층 1~3]
CMD_START = 0x41           # payload: 없음
CMD_EMERGENCY = 0x42       # payload: [1=진입, 0=해제]
CMD_STATUS_REQ = 0x43      # payload: 없음

# STM32 -> PC
CMD_LED_RSP = 0x90
CMD_LED_STATUS_RSP = 0x94
CMD_TEMP_HUMID_RSP = 0xA0
CMD_DISTANCE_RSP = 0xB0
CMD_CALL_FLOOR_RSP = 0xC0
CMD_START_RSP = 0xC1
CMD_EMERGENCY_RSP = 0xC2
CMD_STATUS_RSP = 0xC3

RSP_OK = 0x00
RSP_ERR = 0x01

CMD_NAMES = {
    CMD_LED0_SET: "LED0 설정", CMD_LED1_SET: "LED1 설정",
    CMD_LED2_SET: "LED2 설정", CMD_LED3_SET: "LED3 설정",
    CMD_LED_STATUS_REQ: "LED 상태 요청", CMD_TEMP_HUMID_REQ: "온습도 요청",
    CMD_DISTANCE_REQ: "거리 요청",
    CMD_CALL_FLOOR: "층 호출", CMD_START: "START", CMD_EMERGENCY: "이머전시",
    CMD_STATUS_REQ: "상태 요청",
    CMD_LED_RSP: "LED 응답", CMD_LED_STATUS_RSP: "LED 상태 응답",
    CMD_TEMP_HUMID_RSP: "온습도 응답", CMD_DISTANCE_RSP: "거리 응답",
    CMD_CALL_FLOOR_RSP: "층 호출 응답", CMD_START_RSP: "START 응답",
    CMD_EMERGENCY_RSP: "이머전시 응답", CMD_STATUS_RSP: "상태 응답",
}

STATE_STOP, STATE_READY, STATE_BUSY, STATE_EMERGENCY = 0, 1, 2, 3
STATE_NAMES = {STATE_STOP: "정지", STATE_READY: "대기 (START 대기)",
               STATE_BUSY: "이동 중", STATE_EMERGENCY: "비상"}
DIR_UP, DIR_DOWN = 0, 1
DOOR_MOVE_NAMES = {0: "멈춤", 1: "여는 중", 2: "닫는 중"}


def build_packet(cmd: int, payload: bytes = b"") -> bytes:
    payload = bytes(payload)
    length = 1 + len(payload)
    if length >= PKT_MAX_LEN:
        raise ValueError("payload 가 너무 깁니다")
    chk = (length + cmd + sum(payload)) & 0xFF
    return bytes([PKT_START, length, cmd]) + payload + bytes([chk])


class PacketParser:
    """바이트 스트림을 넣으면 완성된 (cmd, payload) 목록을 돌려줌."""

    def __init__(self):
        self.reset()
        self.errors = 0

    def reset(self):
        self._state = 0          # 0:START 1:LEN 2:DATA 3:CHK
        self._len = 0
        self._buf = bytearray()

    def feed(self, data: bytes):
        packets = []
        for b in data:
            if self._state == 0:
                if b == PKT_START:
                    self._state = 1
            elif self._state == 1:
                if b == 0 or b > PKT_MAX_LEN:
                    self.errors += 1
                    self.reset()
                else:
                    self._len = b
                    self._buf = bytearray()
                    self._state = 2
            elif self._state == 2:
                self._buf.append(b)
                if len(self._buf) >= self._len:
                    self._state = 3
            else:
                chk = (self._len + sum(self._buf)) & 0xFF
                if chk == b:
                    packets.append((self._buf[0], bytes(self._buf[1:])))
                else:
                    self.errors += 1
                self.reset()
        return packets


@dataclass
class ElevatorStatus:
    state: int
    cur_floor: int        # 마지막으로 감지된 층
    target_floor: int
    direction: int        # 0:UP 1:DOWN
    sensor_mask: int      # bit0:1층 bit1:2층 bit2:3층
    door_move: int        # 0:멈춤 1:여는 중 2:닫는 중
    door_closed: int      # 1: 닫힘 확인
    temp: int
    humid: int
    hour: int
    minute: int
    second: int

    @classmethod
    def from_payload(cls, p: bytes):
        if len(p) < 12:
            raise ValueError("상태 payload 길이 부족: %d" % len(p))
        return cls(*p[:12])

    def sensor(self, floor: int) -> bool:
        return bool(self.sensor_mask & (1 << (floor - 1)))

    @property
    def state_name(self):
        return STATE_NAMES.get(self.state, "알 수 없음(%d)" % self.state)

    @property
    def door_name(self):
        if self.door_move in (1, 2):
            return DOOR_MOVE_NAMES[self.door_move]
        return "닫힘" if self.door_closed else "열림"


def hexstr(data: bytes) -> str:
    return " ".join("%02X" % b for b in data)
