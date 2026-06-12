"""
Application configuration loaded from environment variables.
"""
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    """ML Service configuration."""

    # InsightFace model
    MODEL_NAME: str = "buffalo_l"
    DET_SIZE: int = 640
    SIMILARITY_THRESHOLD: float = 0.8

    # Server
    HOST: str = "0.0.0.0"
    PORT: int = 8000
    LOG_LEVEL: str = "info"

    # Limits
    MAX_IMAGE_SIZE_MB: int = 10
    MIN_FACE_QUALITY: float = 0.3
    MAX_FACES_ALLOWED: int = 1

    class Config:
        env_file = ".env"
        env_file_encoding = "utf-8"


settings = Settings()
