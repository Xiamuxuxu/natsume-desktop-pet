"""Local speech worker. Read one JSON vocabulary line, then signed 16-bit mono PCM."""
import contextlib
import json
import re
import sys
from collections import deque
from pathlib import Path

import numpy as np
import webrtcvad
from funasr_onnx import ContextualParaformer
from funasr_onnx.utils.postprocess_utils import sentence_postprocess

RATE = 16000
FRAME_MS = 20
FRAME_BYTES = RATE * FRAME_MS // 1000 * 2


def vocabulary_embedding(model, directory, hints):
    # The dictionary shipped with this model maps English words to subword tokens.
    # For instance codex is co@@ de@@ x, not five separate letters.
    words = [re.findall(r"[a-z]+|[\u3400-\u9fff0-9]", hint.lower()) for hint in hints]
    wanted = {word for phrase in words for word in phrase if word.isascii()}
    splits = {}
    with (directory / "seg_dict").open(encoding="utf-8") as source:
        for line in source:
            fields = line.split()
            if fields and fields[0] in wanted:
                splits[fields[0]] = fields[1:]
    rows = []
    for phrase in words:
        tokens = [token for word in phrase for token in splits.get(word, [word])]
        if 0 < len(tokens) <= 10 and all(token in model.vocab for token in tokens):
            ids = [model.vocab[token] for token in tokens]
            if ids not in rows:
                rows.append(ids)
    rows.append([1])  # Neutral context, required by the exported hotword encoder.
    padded = np.zeros((len(rows), 10), dtype=np.int32)
    ends = np.array([len(row) - 1 for row in rows], dtype=np.int32)
    for i, row in enumerate(rows):
        padded[i, :len(row)] = row
    embedding, = model.eb_infer(padded, ends)
    return embedding[ends, np.arange(len(rows))][None, :, :]


def segments(stream):
    detector = webrtcvad.Vad(2)
    before = deque(maxlen=12)
    frames = []
    quiet = offset = 0
    while True:
        frame = stream.read(FRAME_BYTES)
        if len(frame) != FRAME_BYTES:
            if frames:
                yield start, offset, b"".join(frames)
            return
        voice = detector.is_speech(frame, RATE)
        if not frames:
            before.append((frame, voice))
            if sum(flag for _, flag in before) >= 3:
                frames = [data for data, _ in before]
                start = offset + 1 - len(frames)
                quiet = 0
                before.clear()
        else:
            frames.append(frame)
            quiet = 0 if voice else quiet + 1
            if quiet >= 35 or len(frames) >= 750:
                yield start, offset + 1, b"".join(frames)
                frames = []
        offset += 1


def emit(**fields):
    print(json.dumps(fields, ensure_ascii=False), flush=True)


def main():
    directory = Path(sys.argv[1])
    stream = sys.stdin.buffer
    hints = json.loads(stream.readline())
    with contextlib.redirect_stdout(sys.stderr):
        model = ContextualParaformer(str(directory), quantize=True, intra_op_num_threads=3)
        bias = vocabulary_embedding(model, directory, hints)
    emit(ready=True)
    for start, end, pcm in segments(stream):
        waveform = np.frombuffer(pcm, dtype="<i2").astype(np.float32) / 32768
        features, lengths = model.extract_feat([waveform])
        scores, valid, *_ = model.bb_infer(features, lengths, bias)
        tokens, = model.decode(scores, valid)
        text, _ = sentence_postprocess(tokens)
        if text.strip():
            emit(text=text, start=start * FRAME_MS / 1000, end=end * FRAME_MS / 1000)


if __name__ == "__main__":
    main()
