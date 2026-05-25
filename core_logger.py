import os
import logging
from logging.handlers import RotatingFileHandler

def setup_logger(name, log_file):
    log_dir = "Logs"
    os.makedirs(log_dir, exist_ok=True)

    log_path = log_file
    if not os.path.isabs(log_path):
        log_path = os.path.join(log_dir, log_file)

    logger = logging.getLogger(name)
    logger.setLevel(logging.DEBUG)
    logger.propagate = False

    formatter = logging.Formatter(
        "%(asctime)s - %(name)s - %(levelname)s - %(message)s"
    )

    # Idempotent: don't attach duplicate handlers.
    for existing in logger.handlers:
        if isinstance(existing, RotatingFileHandler) and getattr(existing, "baseFilename", None) == os.path.abspath(log_path):
            return logger

    try:
        handler = RotatingFileHandler(
            log_path,
            maxBytes=5 * 1024 * 1024,
            backupCount=3,
            encoding="utf-8",
            delay=True,
        )
        handler.setFormatter(formatter)
        logger.addHandler(handler)
    except Exception:
        # Last-ditch fallback: never crash the app because logging can't open files.
        stream_handler = logging.StreamHandler()
        stream_handler.setFormatter(formatter)
        logger.addHandler(stream_handler)

    return logger
