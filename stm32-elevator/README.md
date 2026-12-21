# STM32 3층 엘리베이터

NUCLEO-F411RE · C / HAL · Python / PyQt5 · 2인 팀 프로젝트

승강용과 출입문용 스텝모터를 하나씩 사용했다. PC에서 층을 선택하고 START를 누르면 문을 먼저 닫고 승강을 시작한다.

[제어 코드](ap_main.c) · [모터 동작](operation.c) · [스텝모터 구동](StepMotor.c) · [보드 설정](20261105_1_mini_project.ioc) · [소스 묶음](stm32-elevator.zip)

## 출발 조건

공개한 GUI 연동 버전에서 START 명령을 받으면 `operation_door_close()`를 호출한다. TIM3 인터럽트에서 도어 모터를 5초간 구동한 뒤 `doorCloseReady`를 1로 바꾼다. 이때 모터가 정지했고 타임아웃이 없으면 `READY`에서 `BUSY`로 넘어간다.

이 버전은 구동 시간이 지나면 문이 닫힌 것으로 간주한다. 실제 문이 걸린 경우까지 감지할 수 없다는 한계가 있다. 층 도착은 차광센서 입력으로 판단한다.

## 차광센서 입력 점검

브레드보드 접촉이 불안정해 센서 신호가 일정하게 들어오지 않았다. 디버거에서 입력값을 바꿔 층 도착 조건을 재현하고 승강 제어 로직의 반응을 확인했다.

## PC에서 상태 확인

[PC 화면](elevator_gui.py) · [패킷 파서](protocol.py) · [STM32 수신 처리](uart_protocol.c) · [명령어 정의](uart_protocol.h)

USART2를 115200 bps로 연결한다. PC가 200 ms마다 상태 요청 `AA 01 43 44`를 보내면 STM32는 현재 층, 이동 방향, 센서와 문 상태 등을 12바이트 데이터로 돌려준다.

압축을 푼 뒤 `elevator_gui` 폴더에서 아래 명령을 실행하고 보드의 가상 COM 포트를 선택한다.

```sh
python -m pip install -r requirements.txt
python elevator_gui.py
```

ZIP에는 GUI와 연동한 `Src` 폴더, `.ioc` 설정, Python 소스가 들어 있다. STM32CubeIDE에서 빌드하려면 해당 보드의 HAL과 시작 코드 등 프로젝트 기본 파일이 필요하다.
