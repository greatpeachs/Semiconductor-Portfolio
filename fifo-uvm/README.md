# 16비트 FIFO 설계와 UVM 검증

SystemVerilog · UVM · Synopsys VCS  
데이터 폭 16비트 / 깊이 8 / Active-high reset

[테스트벤치](../tb_fifo_uvm_basic.sv) · [UVM 구성도](uvm.png) · [실행 로그](result.png)

## Full에서 Push와 Pop이 겹칠 때

이 FIFO는 클록 직전의 상태로 읽기와 쓰기를 각각 허용한다. Full에서 두 요청이 동시에 들어오면 읽기만 처리하므로 저장 개수는 8에서 7로 줄어든다.

| 요청 전 저장 개수 | 쓰기 | 읽기 | 요청 후 저장 개수 |
| --- | --- | --- | --- |
| 0 | 허용 | 차단 | 1 |
| 1~7 | 허용 | 허용 | 그대로 |
| 8 | 차단 | 허용 | 7 |

![Full 상태에서 count가 8에서 7로 감소하는 파형](full.png)

[Empty 파형](empty.png)에서는 빈 상태에서 Pop만 요청해도 읽기 포인터가 움직이지 않는다.

## 데이터 순서 확인

![일반 Push와 Pop 파형](order.png)

입력한 네 값이 `F15B → A9BD → 61FB → 0CA8` 순서로 출력된다. 스코어보드는 자체 저장 개수로 요청의 수락 여부를 계산하고, 읽기가 허용되면 참조 버퍼의 값과 출력을 비교한다.

## 발표 당시 시뮬레이션 결과

| PASS | FAIL | UVM_ERROR | 기능 커버리지 |
| ---: | ---: | ---: | ---: |
| 155 | 0 | 0 | 100% |

커버리지 범위는 Push, Pop, 두 신호의 네 가지 조합, Full, Empty다. 공개한 테스트벤치 실행에는 별도 설계 파일 `fifo.sv`와 UVM·FSDB 지원 환경이 필요하다.
