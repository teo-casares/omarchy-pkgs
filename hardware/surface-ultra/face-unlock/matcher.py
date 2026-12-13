"""Offline matching primitives for @ikegam's Surface Laptop Ultra IR driver.

The caller owns capture, authentication, identity binding and storage.
No device access, file access or PAM entry point is provided here.
"""

import numpy as np

WIDTH, HEIGHT = 592, 600
FRAME_SIZE = WIDTH * HEIGHT


def _unit(feature):
    vector = np.asarray(feature, dtype="<f4").reshape(-1)
    if vector.size != 128 or not np.isfinite(vector).all():
        raise ValueError("invalid feature")
    norm = float(np.linalg.norm(vector))
    if not 1e-6 < norm < 1e6:
        raise ValueError("invalid norm")
    return vector / norm


def _samples(features):
    if len(features) != 4:
        raise ValueError("expected four features")
    return np.stack([_unit(feature) for feature in features])


def encode(features):
    """Build a sensitive 512-byte template. Never log the return value."""
    vectors = _samples(features)
    if float((vectors @ vectors.T).min()) < 0.70:
        raise ValueError("inconsistent features")
    return _unit(vectors.mean(axis=0)).astype("<f4").tobytes()


def match(template, features):
    """Compare a previously enrolled template with four fresh features."""
    if not isinstance(template, bytes) or len(template) != 512:
        return False
    reference = np.frombuffer(template, dtype="<f4")
    if not np.isfinite(reference).all():
        return False
    if not 0.999 < float(np.linalg.norm(reference)) < 1.001:
        return False
    try:
        scores = [float(feature @ reference) for feature in _samples(features)]
    except (ValueError, TypeError, OverflowError):
        return False
    return min(scores) >= 0.65 and sum(scores) / len(scores) >= 0.70


def _only_face(detections):
    if (detections is None or detections.shape != (1, 15)
            or not np.isfinite(detections).all()):
        raise ValueError("expected one face")
    x, y, w, h = detections[0][:4]
    if (detections[0][-1] < 0.88 or w < 88 or h < 92 or x < 0 or y < 0
            or x + w > WIDTH or y + h > HEIGHT):
        raise ValueError("face outside accepted region")
    return detections[0]


def extract(stream, detector, recognizer):
    """Use trusted, preloaded OpenCV YuNet and SFace models on a GREY burst."""
    import cv2 as cv

    if not isinstance(stream, bytes) or len(stream) != FRAME_SIZE * 30:
        raise ValueError("incomplete burst")
    frames = [stream[i * FRAME_SIZE:(i + 1) * FRAME_SIZE] for i in (11, 17, 23, 29)]
    if len(set(frames)) != 4:
        raise ValueError("repeated frame")
    clahe = cv.createCLAHE(clipLimit=2, tileGridSize=(8, 8))
    features = []
    for data in frames:
        raw = np.frombuffer(data, dtype=np.uint8).reshape(HEIGHT, WIDTH)
        image = cv.cvtColor(clahe.apply(raw), cv.COLOR_GRAY2BGR)
        face = _only_face(detector.detect(image)[1])
        crop = recognizer.alignCrop(image, face)
        features.append(_unit(recognizer.feature(crop)).copy())
    return features
