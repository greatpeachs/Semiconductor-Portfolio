
from ai_edge_litert.interpreter import Interpreter
from pathlib import Path
from collections import Counter
import numpy as np
import cv2
import time


# Settings
BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / 'RPS_MobileNetV2_v3.tflite'

CAMERA_INDEX = 1
SAMPLE_COUNT = 5
SAMPLE_INTERVAL = 0.12
COUNTDOWN_SECONDS = 3

LABELS = {
    0: 'scissors',
    1: 'rock',
    2: 'paper'
}


# Load model
print('Loading AI Model...', flush=True)

if not MODEL_PATH.is_file():
    raise FileNotFoundError(f'Model not found: {MODEL_PATH}')

interpreter = Interpreter(model_path=str(MODEL_PATH))
interpreter.allocate_tensors()

input_details = interpreter.get_input_details()
output_details = interpreter.get_output_details()

input_dtype = input_details[0]['dtype']
input_height = int(input_details[0]['shape'][1])
input_width = int(input_details[0]['shape'][2])

print('Model Ready', flush=True)


def center_crop(frame):
    h, w = frame.shape[:2]
    size = min(h, w)

    x = (w - size) // 2
    y = (h - size) // 2

    return frame[y:y + size, x:x + size]


def predict(frame):

    img = center_crop(frame)
    img = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    img = cv2.resize(img, (input_width, input_height))
    img = np.expand_dims(img, axis=0)
    img = img.astype(input_dtype)

    interpreter.set_tensor(
        input_details[0]['index'],
        img
    )

    interpreter.invoke()

    output = interpreter.get_tensor(
        output_details[0]['index']
    )[0]
    print(
    {
        LABELS[i]: round(float(value), 3)
        for i, value in enumerate(output)
    },
    flush=True
)
    return LABELS[int(np.argmax(output))]


def majority_vote(predictions):

    if len(predictions) != SAMPLE_COUNT:
        return None

    result, count = Counter(predictions).most_common(1)[0]

    if count >= 3:
        return result

    return None


def checkWinner(left, right):

    if left == right:
        return 'DRAW'

    if (
        (left == 'rock' and right == 'scissors') or
        (left == 'scissors' and right == 'paper') or
        (left == 'paper' and right == 'rock')
    ):
        return 'LEFT WIN'

    return 'RIGHT WIN'


def center_text(frame, text, y, scale, color, thickness=2):

    h, w = frame.shape[:2]
    font = cv2.FONT_HERSHEY_SIMPLEX

    (text_width, _), _ = cv2.getTextSize(
        text, font, scale, thickness
    )

    x = (w - text_width) // 2

    cv2.putText(
        frame, text, (x, y),
        font, scale, color, thickness, cv2.LINE_AA
    )


# Open camera
print('Opening Camera...', flush=True)

cap = cv2.VideoCapture(CAMERA_INDEX, cv2.CAP_V4L2)

if not cap.isOpened():
    raise SystemExit('Camera Open Failed')

cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)


# Game variables
state = 'READY'

left_score = 0
right_score = 0

# Save score before each round
round_start_score = (0, 0)

left_votes = []
right_votes = []

left_result = None
right_result = None

winner = ''
status_message = 'PRESS SPACE TO START'

countdown_start = 0.0
last_sample_time = 0.0

frozen_frame = None



def clear_round():
    global left_votes, right_votes
    global left_result, right_result
    global frozen_frame, winner

    left_votes = []
    right_votes = []

    left_result = None
    right_result = None

    frozen_frame = None
    winner = ''


print('--------------------------')
print('RPS GAME READY')
print('SPACE : Start / Next Round')
print('C     : Cancel Current Round')
print('R     : Reset All Scores')
print('Q     : Quit')
print('--------------------------')


try:
    cv2.namedWindow('RPS GAME', cv2.WINDOW_NORMAL)
    cv2.resizeWindow('RPS GAME', 800, 600)

    while cap.isOpened():

        ret, frame = cap.read()

        if not ret:
            print('Frame Read Failed')
            break

        now = time.monotonic()

        h, w = frame.shape[:2]
        mid = w // 2

        # Countdown
        if state == 'COUNTDOWN':

            elapsed = now - countdown_start

            if elapsed >= COUNTDOWN_SECONDS:

                state = 'COLLECTING'

                left_votes = []
                right_votes = []

                last_sample_time = now - SAMPLE_INTERVAL

        # Collect 5 predictions
        if state == 'COLLECTING':

            if now - last_sample_time >= SAMPLE_INTERVAL:

                left_frame = frame[:, :mid]
                right_frame = frame[:, mid:]

                left_prediction = predict(left_frame)
                right_prediction = predict(right_frame)

                left_votes.append(left_prediction)
                right_votes.append(right_prediction)

                last_sample_time = time.monotonic()

                print(
                    f'Sample {len(left_votes)}/{SAMPLE_COUNT} '
                    f'LEFT={left_prediction} '
                    f'RIGHT={right_prediction}',
                    flush=True
                )

                if len(left_votes) >= SAMPLE_COUNT:

                    left_result = majority_vote(left_votes)
                    right_result = majority_vote(right_votes)

                    
                    frozen_frame = frame.copy()

                    # Save images for debugging
                    debug_left = center_crop(frozen_frame[:, :mid])
                    debug_right = center_crop(frozen_frame[:, mid:])

                    cv2.imwrite(
                        str(BASE_DIR / 'debug_left.jpg'),
                        debug_left
                    )

                    cv2.imwrite(
                        str(BASE_DIR / 'debug_right.jpg'),
                        debug_right
                    )

                    print('LEFT VOTES :', left_votes, flush=True)
                    print('RIGHT VOTES:', right_votes, flush=True)
                    print('Debug Images Saved', flush=True)


                    if left_result is None or right_result is None:

                        winner = 'RETRY - UNSTABLE'

                    else:

                        winner = checkWinner(
                            left_result,
                            right_result
                        )

                        if winner == 'LEFT WIN':
                            left_score += 1

                        elif winner == 'RIGHT WIN':
                            right_score += 1

                    state = 'RESULT'

                    print('--------------------------')
                    print('LEFT  :', left_result)
                    print('RIGHT :', right_result)
                    print('RESULT:', winner)
                    print(f'SCORE : {left_score} : {right_score}')
                    print('SPACE: ACCEPT / NEXT')
                    print('C: CANCEL THIS ROUND')
                    print('--------------------------')

        # Select frame to display
        if state == 'RESULT' and frozen_frame is not None:
            display = frozen_frame.copy()
        else:
            display = frame.copy()

        # Center line
        cv2.line(
            display,
            (mid, 95),
            (mid, h - 110),
            (255, 255, 255),
            2
        )

        # Header
        cv2.rectangle(
            display,
            (0, 0),
            (w, 95),
            (25, 25, 25),
            -1
        )

        center_text(
            display, 'RPS GAME', 32,
            0.85, (255, 255, 255)
        )

        center_text(
            display,
            f'LEFT {left_score} : {right_score} RIGHT',
            75, 0.8, (0, 255, 255)
        )

        # Footer
        cv2.rectangle(
            display,
            (0, h - 110),
            (w, h),
            (25, 25, 25),
            -1
        )

        if state == 'READY':

            center_text(
                display,
                status_message,
                h // 2,
                0.65,
                (0, 255, 0)
            )

            center_text(
                display,
                'SPACE: START   R: RESET   Q: QUIT',
                h - 45,
                0.49,
                (255, 255, 255)
            )

        elif state == 'COUNTDOWN':

            elapsed = now - countdown_start

            remaining = max(
                1,
                COUNTDOWN_SECONDS - int(elapsed)
            )

            center_text(
                display,
                str(remaining),
                h // 2 + 20,
                3.0,
                (0, 255, 255),
                5
            )

            center_text(
                display,
                'GET READY!   C: CANCEL',
                h - 45,
                0.65,
                (255, 255, 255)
            )

        elif state == 'COLLECTING':

            center_text(
                display,
                'AI JUDGING...',
                h // 2,
                0.9,
                (0, 255, 255)
            )

            center_text(
                display,
                f'SAMPLE {len(left_votes)}/{SAMPLE_COUNT}',
                h - 60,
                0.7,
                (255, 255, 255)
            )

            center_text(
                display,
                'C: CANCEL',
                h - 25,
                0.5,
                (255, 255, 255)
            )

        elif state == 'RESULT':

            left_text = (
                left_result.upper()
                if left_result is not None
                else 'UNSTABLE'
            )

            right_text = (
                right_result.upper()
                if right_result is not None
                else 'UNSTABLE'
            )

            cv2.putText(
                display,
                'LEFT: ' + left_text,
                (15, 135),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.65,
                (0, 255, 0),
                2
            )

            cv2.putText(
                display,
                'RIGHT: ' + right_text,
                (mid + 15, 135),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.65,
                (0, 255, 0),
                2
            )

            if winner in ('LEFT WIN', 'RIGHT WIN'):
                result_color = (0, 255, 0)
            elif winner == 'DRAW':
                result_color = (0, 255, 255)
            else:
                result_color = (0, 165, 255)

            center_text(
                display,
                winner,
                h - 75,
                0.85,
                result_color
            )

            center_text(
                display,
                'SPACE: NEXT   C: CANCEL   R: RESET',
                h - 30,
                0.48,
                (255, 255, 255)
            )

        cv2.imshow('RPS GAME', display)

        key = cv2.waitKey(1) & 0xFF

        # Quit
        if key in (ord('q'), 27):
            break

        # Cancel only the current round
        elif key == ord('c'):

            if state in ('COUNTDOWN', 'COLLECTING', 'RESULT'):

                # Restore score from before this round
                left_score, right_score = round_start_score

                clear_round()

                state = 'READY'
                status_message = 'ROUND CANCELLED - PRESS SPACE'

                print('Current Round Cancelled', flush=True)
                print(
                    f'Score Restored: {left_score} : {right_score}',
                    flush=True
                )

        # Reset all scores
        elif key == ord('r'):

            left_score = 0
            right_score = 0
            round_start_score = (0, 0)

            clear_round()

            state = 'READY'
            status_message = 'SCORE RESET - PRESS SPACE'

            print('All Scores Reset', flush=True)

        # Start a new round
        elif key == 32:

            if state in ('READY', 'RESULT'):

                # Keep score before the new round starts
                round_start_score = (left_score, right_score)

                clear_round()

                state = 'COUNTDOWN'
                countdown_start = time.monotonic()

                print('New Round Started', flush=True)

finally:

    cap.release()
    cv2.destroyAllWindows()

    print('Game Finished', flush=True)
    print(
        f'Final Score: LEFT {left_score} : {right_score} RIGHT',
        flush=True
    )
