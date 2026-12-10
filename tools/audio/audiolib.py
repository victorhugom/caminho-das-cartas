"""Utilitarios de analise/processamento de audio (Sprint 11). Somente ffmpeg + numpy; nunca altera os originais."""
import subprocess
import numpy as np

SR = 48000


def decode(path: str) -> np.ndarray:
    """MP3 -> float32 estereo 48 kHz, shape (n, 2)."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ar", str(SR), "-ac", "2", "-"],
        capture_output=True, check=True,
    ).stdout
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2).copy()


def db(x: float) -> float:
    return 20.0 * np.log10(max(float(x), 1e-9))


def true_peak_db(a: np.ndarray) -> float:
    """Pico verdadeiro aproximado (sobreamostragem 4x por FFT)."""
    best = 0.0
    for ch in range(a.shape[1]):
        x = a[:, ch]
        n = len(x)
        spec = np.fft.rfft(x)
        up = np.fft.irfft(np.concatenate([spec, np.zeros(len(spec) * 3)]), n * 4) * 4
        best = max(best, float(np.max(np.abs(up))))
    return db(best)


def sample_peak_db(a: np.ndarray) -> float:
    return db(np.max(np.abs(a)))


def active_rms_db(a: np.ndarray) -> float:
    """RMS da regiao ativa (amostras acima de -30 dB do pico): compara takes sem depender da cauda."""
    m = np.max(np.abs(a), axis=1)
    thr = np.max(m) * 10 ** (-30 / 20)
    sel = a[m >= thr]
    return db(np.sqrt(np.mean(sel ** 2))) if len(sel) else -120.0


def lead_silence_ms(a: np.ndarray, thr_db: float = -48.0) -> float:
    m = np.max(np.abs(a), axis=1)
    idx = np.nonzero(m > 10 ** (thr_db / 20))[0]
    return 1000.0 * (idx[0] if len(idx) else len(a)) / SR


def tail_ms(a: np.ndarray, thr_db: float = -50.0) -> float:
    """Tempo entre o pico principal e a ultima amostra acima do limiar (cauda audivel)."""
    m = np.max(np.abs(a), axis=1)
    idx = np.nonzero(m > 10 ** (thr_db / 20))[0]
    if not len(idx):
        return 0.0
    return 1000.0 * (idx[-1] - int(np.argmax(m))) / SR


def side_ratio_db(a: np.ndarray) -> float:
    mid = (a[:, 0] + a[:, 1]) / 2
    side = (a[:, 0] - a[:, 1]) / 2
    return db(np.sqrt(np.mean(side ** 2))) - db(np.sqrt(np.mean(mid ** 2)) + 1e-9)


def dc_offset(a: np.ndarray) -> float:
    return float(np.mean(a))
