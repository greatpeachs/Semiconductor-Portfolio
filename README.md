# 김도현 | 디지털 RTL 설계·검증

## RTL 설계 및 UVM 검증

| 프로젝트 | 맡은 작업 | 결과 |
| --- | --- | --- |
| [RV32I 멀티사이클 CPU](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/rv32i-verification) | R형·I형 연산 19종 검증, 시프트 오류 분석 | 시프트 이동량 수정 후 예상값과 일치 |
| [16비트 FIFO](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/fifo-uvm) | RTL 설계, UVM 시퀀스·스코어보드 작성 | Full·Empty 동작 확인 · [실행 로그](fifo-uvm/result.png) |
| [FPGA 시계·스톱워치](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/fpga-watch) | 시간 제어와 공용 표시 회로 구현 | 4자리 표시, 0.01초 단위 스톱워치 |

### RV32I에서 1과 33만큼 시프트한 결과가 같아야 하는 이유

팀에서 R형·I형 연산 명령어의 UVM 검증을 맡았다. 스코어보드에서 불일치가 발생한 입력을 Verdi 파형과 대조해 ALU가 이동량으로 레지스터 값 전체를 사용하는 것을 확인했다.

예를 들어 SRL로 0x20을 오른쪽으로 옮길 때 1과 33은 하위 5비트가 같아 결과가 모두 0x10이어야 한다. SLL·SRL·SRA의 이동량을 `rs2[4:0]`으로 제한한 뒤 경계값과 무작위 입력으로 다시 검증했다.

[수정 전후 RTL과 검증 로그 보기](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/rv32i-verification)

### FIFO가 가득 찼을 때 읽기와 쓰기를 동시에 요청하면

아래 파형에서 FIFO가 가득 찬 시점에 Push와 Pop이 함께 들어온다. 이 설계에서는 이전 상태를 기준으로 쓰기를 차단해 저장 개수가 8에서 7로 줄어든다.

[![Full 상태에서 Push와 Pop을 동시에 요청한 시뮬레이션 파형](fifo-uvm/full.png)](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/fifo-uvm)

[테스트벤치](tb_fifo_uvm_basic.sv) · [UVM 구성도](fifo-uvm/uvm.png) · [경계 조건과 데이터 순서 검증](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/fifo-uvm)

## 회로 설계 및 임베디드 시스템

- [지문 인식 센서 IC](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/sensor-ic) — LDO·바이어스 회로 설계, 레이아웃 통합과 DRC/LVS
- [STM32 엘리베이터](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/stm32-elevator) — 3층 승강·출입문 제어와 차광센서 입력 점검

## AI 프로젝트

- [Raspberry Pi 가위바위보](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/rps) — CNN으로 좌우 손동작 분류와 5회 투표 판정
- [Face Fortune 검증 도구](https://github.com/greatpeachs/Semiconductor-Portfolio/tree/main/face-fortune) — 코드·모델 파일 정적 검사와 평가 근거 기록

