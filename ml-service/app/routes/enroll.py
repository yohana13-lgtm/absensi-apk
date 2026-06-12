"""
Enrollment route — extract face embedding from an uploaded image.
"""
import logging

from fastapi import APIRouter, File, HTTPException, UploadFile, status

from app.config import settings
from app.schemas.responses import EnrollResponse
from app.services.face_service import face_service
from app.utils.image_utils import decode_image_bytes, validate_image_size

logger = logging.getLogger(__name__)
router = APIRouter()


@router.post(
    "/enroll",
    response_model=EnrollResponse,
    summary="Extract face embedding for enrollment",
    description=(
        "Upload a single face image. Returns a 512-dimensional embedding vector "
        "along with quality score and bounding box. Rejects images with no face "
        "or multiple faces."
    ),
)
async def enroll_face(
    image: UploadFile = File(..., description="Face image (JPEG/PNG)"),
) -> EnrollResponse:
    """
    Extract face embedding from an uploaded image for user enrollment.

    Flow:
    1. Validate file size
    2. Read and decode image bytes
    3. Detect face and extract embedding
    4. Return embedding with quality metrics
    """
    # ── Step 1: Validate file size ──
    if image.size and image.size > 0:
        try:
            validate_image_size(image.size, settings.MAX_IMAGE_SIZE_MB)
        except ValueError as e:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(e))

    # ── Step 2: Read and decode image ──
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
    except Exception as e:
        logger.error(f"Unexpected error reading image: {e}")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to process image",
        )
    finally:
        await image.close()

    # ── Step 3: Extract embedding ──
    try:
        result = face_service.get_embedding(img_array)
    except ValueError as e:
        error_msg = str(e)
        logger.warning(f"Face extraction failed: {error_msg}")

        if "no_face_detected" in error_msg:
            return EnrollResponse(
                success=False,
                error="no_face_detected",
                face_count=0,
            )
        elif "multiple_faces" in error_msg:
            return EnrollResponse(
                success=False,
                error="multiple_faces_detected",
                face_count=int(error_msg.split("found ")[1].split(" ")[0])
                if "found" in error_msg
                else 2,
            )
        else:
            return EnrollResponse(success=False, error=error_msg)
    except Exception as e:
        logger.error(f"Embedding extraction error: {e}", exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Face processing failed. Please try again.",
        )

    # ── Step 4: Quality check warning ──
    if result["quality_score"] < settings.MIN_FACE_QUALITY:
        logger.warning(
            f"Low quality face detected: {result['quality_score']:.3f} "
            f"(min: {settings.MIN_FACE_QUALITY})"
        )

    return EnrollResponse(
        success=True,
        embedding=result["embedding"],
        face_count=result["face_count"],
        quality_score=result["quality_score"],
        bbox=result["bbox"],
    )
