"""
Pydantic response schemas for the ML service API.
"""
from typing import Optional

from pydantic import BaseModel, Field


class EnrollResponse(BaseModel):
    """Response for /enroll endpoint."""

    success: bool
    embedding: list[float] = Field(
        default_factory=list,
        description="512-dimensional face embedding vector",
    )
    face_count: int = Field(default=0, description="Number of faces detected")
    quality_score: float = Field(
        default=0.0, description="Face detection quality score (0-1)"
    )
    bbox: list[int] = Field(
        default_factory=list,
        description="Bounding box [x1, y1, x2, y2]",
    )
    error: Optional[str] = Field(default=None, description="Error message if failed")


class VerifyRequest(BaseModel):
    """Embedded request data for /verify endpoint."""

    embeddings: list[list[float]] = Field(
        ..., description="List of stored embeddings to compare against"
    )


class VerifyResponse(BaseModel):
    """Response for /verify endpoint."""

    success: bool
    matched: bool = False
    best_score: float = 0.0
    best_index: int = -1
    all_scores: list[float] = Field(default_factory=list)
    face_count: int = 0
    quality_score: float = 0.0
    error: Optional[str] = None


class HealthResponse(BaseModel):
    """Response for health check."""

    status: str
    model_loaded: bool
    model_name: str
