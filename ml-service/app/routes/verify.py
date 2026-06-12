"""
Verification route — compare a face image against stored embeddings.
"""
import json
import logging

from fastapi import APIRouter, File, Form, HTTPException, UploadFile, status

from app.config import settings
from app.schemas.responses import VerifyResponse
from app.services.face_service import face_service
from app.utils.image_utils import decode_image_bytes, validate_image_size

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/verify",
    response_model=VerifyResponse,
    summary="Verify a face against stored embeddings",
    description=(
        "Upload a face image and provide stored embeddings as JSON. "
        "Returns similarity scores and match result based on configured threshold."
    ),
)
async def verify_face(
    image: UploadFile = File(..., description="Face image to verify (JPEG/PNG)"),
    embeddings: str = Form(
        ...,
        description="JSON array of stored embeddings (each is a 512-dim float array)",
    ),
) -> VerifyResponse:
    """
    Verify a face against stored embeddings.

    Flow:
    1. Validate and decode image
    2. Parse stored embeddings from JSON
    3. Extract new face embedding
    4. Compute cosine similarity against all stored embeddings
    5. Return match result with scores
    """
    # ── Step 1: Validate and decode image ──
    try:
        image_bytes = await image.read()
        if not image_bytes:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Empty image file",
            )
        validate_image_size(len(image_bytes), settings.MAX_IMAGE_SIZE_MB)
        img_array = decode_image_bytes(image_bytes)
    except ValueError as e:
        logger.warning(f"Image decode failed: {e}")
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Unexpected error reading image: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to process image",
        )
    finally:
        await image.close()

    # ── Step 2: Parse stored embeddings ──
    try:
        stored_embeddings = json.loads(embeddings)
        if not isinstance(stored_embeddings, list):
            raise ValueError("embeddings must be a JSON array")
        if len(stored_embeddings) == 0:
            raise ValueError("embeddings array is empty")
        # Validate each embedding is a list of floats with correct dimension
        for i, emb in enumerate(stored_embeddings):
            if not isinstance(emb, list) or len(emb) != 512:
                raise ValueError(
                    f"Embedding at index {i} has invalid dimension: "
                    f"expected 512, got {len(emb) if isinstance(emb, list) else 'non-list'}"
                )
    except json.JSONDecodeError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid JSON in embeddings field: {e}",
        )
    except ValueError as e:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))

    # ── Step 3: Extract probe embedding ──
    try:
        result = face_service.get_embedding(img_array)
    except ValueError as e:
        error_msg = str(e)
        logger.warning(f"Face extraction failed during verify: {error_msg}")

        if "no_face_detected" in error_msg:
            return VerifyResponse(
                success=False,
                error="no_face_detected",
                face_count=0,
            )
        elif "multiple_faces" in error_msg:
            return VerifyResponse(
                success=False,
                error="multiple_faces_detected",
            )
        else:
            return VerifyResponse(success=False, error=error_msg)
    except Exception as e:
        logger.error(f"Face extraction error: {e}", exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Face processing failed",
        )

    # ── Step 4: Compare embeddings ──
    comparison = face_service.compare_embeddings(
        probe_embedding=result["embedding"],
        gallery_embeddings=stored_embeddings,
    )

    # ── Step 5: Return result ──
    return VerifyResponse(
        success=True,
        matched=comparison["matched"],
        best_score=comparison["best_score"],
        best_index=comparison["best_index"],
        all_scores=comparison["all_scores"],
        face_count=result["face_count"],
        quality_score=result["quality_score"],
    )
