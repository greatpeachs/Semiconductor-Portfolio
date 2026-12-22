# Raspberry Pi 5에서 실행하는 CNN 가위바위보

[Python 코드](RPS_Game.py) · [MobileNetV2 모델](RPS_MobileNetV2_v3.tflite) · [설치 목록](requirements.txt)

한 화면에 두 사람이 손을 내면 왼쪽과 오른쪽 영역에서 각각 가위·바위·보를 분류한다.

## 승패를 정하는 과정

1. 카메라 프레임을 좌우로 나눠 두 손을 별도 입력으로 처리한다.
2. 각 영역의 중앙을 정사각형으로 잘라 RGB로 변환하고 모델 입력 크기에 맞춘다. 0.12초 간격으로 각 손을 5번 분류한다.
3. 한 손에서 같은 결과가 3회 이상 나와야 인정한다. 가위 2회, 바위 2회, 보 1회처럼 과반이 없으면 판정을 보류한다.
4. 판정 시점의 화면을 고정해 손 모양과 결과를 함께 보여준다.

한 프레임에서 손 모양을 잘못 읽었을 때 바로 승패가 바뀌는 문제를 줄이기 위해 투표 방식을 사용했다.

## 실행 방법

Raspberry Pi 5에서 USB 카메라와 화면을 연결하고 위 세 파일을 같은 폴더에 저장한다. Python 3.11 환경에서 해당 폴더로 이동해 실행한다.

```bash
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r requirements.txt
python3 -u RPS_Game.py
```

카메라가 열리지 않으면 RPS_Game.py의 CAMERA_INDEX 기본값 1을 실제 장치 번호에 맞춘다. 스페이스바로 시작하고 C로 라운드 취소, R로 점수 초기화, Q로 종료한다.
