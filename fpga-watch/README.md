# Basys3 디지털 시계와 스톱워치

시계와 스톱워치의 카운터를 따로 두고 4자리 FND 표시 회로를 공유했다. SW1으로 표시할 카운터를 선택한다.

[전체 소스 ZIP](basys3-clock-stopwatch.zip) · [통합 RTL](digital_clock_top.v) · [시계 테스트벤치](tb_watch_top.v) · [Vivado 기록](vivado-report.txt)

| 모드 | 조작 방법 |
| --- | --- |
| 스톱워치 (SW1=0) | 왼쪽 버튼으로 시작·정지, 오른쪽 버튼으로 초기화한다. SW0으로 시·분과 초·백분의 일 초 표시를 전환한다. |
| 시계 (SW1=1) | SW2를 내리면 좌우 버튼으로 자리를 선택하고 상하 버튼으로 값을 바꾼다. SW2를 올리면 시계가 동작한다. |

## 시뮬레이션과 보드 설정

- 시계 단독 테스트는 `tb_watch_top`을 시뮬레이션 최상위 모듈로 지정한다. [clock_datapath.v](clock_datapath.v)의 tick_gen_1은 시뮬레이션 시간을 줄이기 위해 F_COUNT가 50으로 설정돼 있다.
- Basys3의 100 MHz 클록에서 1초마다 카운트하려면 F_COUNT를 100_000_000으로 바꾼다. 통합 설계의 최상위 모듈은 digital_clock_top이고 핀 배치는 [XDC](Basys-3-Master.xdc)에 있다.
- 첨부한 Vivado 기록은 소스 최종 수정 전에 실행한 합성·구현 결과다. 이 버전은 버튼과 스위치로 조작하며 UART 확장 코드는 포함하지 않았다.
