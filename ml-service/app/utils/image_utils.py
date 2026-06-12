"""
Image utility functions for decoding, validating, and preprocessing uploaded images.
"""
import io
import logging

import cv2
import numpy as np
from PIL import Image

logger = logging.getLogger(__name__)

# Supported image formats
SUPPORTED_FORMATS = {"JPEG", "JPG", "PNG", "BMP", "WEBP"}
MAX_DIMENSION = 4096
MIN_DIMENSION = 64


def decode_image_bytes(image_bytes: bytes) -> np.ndarray:
    """
    Decode raw image bytes into a BGR numpy array (OpenCV format).

    Args:
        image_bytes: Raw bytes from uploaded file.

    Returns:
        np.ndarray in BGR format (H, W, 3).

    Raises:
        ValueError: If image is corrupted, unsupported, or invalid dimensions.
    """
    if not image_bytes or len(image_bytes) < 100:
        raise ValueError("Image data is empty or too small")

    # Validate with PIL first (safer format detection)
    try:
        pil_image = Image.open(io.BytesIO(image_bytes))
        pil_image.verify()
        # Re-open after verify (verify closes the file)
        pil_image = Image.open(io.BytesIO(image_bytes))
    except Exception as e:
        logger.warning(f"PIL image validation failed: {e}")
        raise ValueError(f"Invalid or corrupted image: {e}")

    # Check format
    img_format = pil_image.format
    if img_format and img_format.upper() not in SUPPORTED_FORMATS:
        raise ValueError(
            f"Unsupported image format: {img_format}. "
            f"Supported: {', '.join(SUPPORTED_FORMATS)}"
        )

    # Check dimensions
    width, height = pil_image.size
    if width < MIN_DIMENSION or height < MIN_DIMENSION:
        raise ValueError(
            f"Image too small: {width}x{height}. "
            f"Minimum: {MIN_DIMENSION}x{MIN_DIMENSION}"
        )
    if width > MAX_DIMENSION or height > MAX_DIMENSION:
        raise ValueError(
            f"Image too large: {width}x{height}. "
            f"Maximum: {MAX_DIMENSION}x{MAX_DIMENSION}"
        )

    # Decode with OpenCV for InsightFace compatibility
    np_arr = np.frombuffer(image_bytes, np.uint8)
    img = cv2.imdecode(np_arr, cv2.IMREAD_COLOR)

    if img is None:
        raise ValueError("Failed to decode image with OpenCV")

    if len(img.shape) != 3 or img.shape[2] != 3:
        raise ValueError(
            f"Invalid image shape: {img.shape}. Expected (H, W, 3)"
        )

    logger.info(f"Image decoded: {img.shape[1]}x{img.shape[0]}, format={img_format}")
    return img


def validate_image_size(content_length: int, max_mb: int = 10) -> None:
    """
    Validate the image file size.

    Args:
        content_length: Size in bytes.
        max_mb: Maximum allowed size in megabytes.

    Raises:
        ValueError: If file exceeds the size limit.
    """
    max_bytes = max_mb * 1024 * 1024
    if content_length > max_bytes:
        raise ValueError(
            f"Image size ({content_length / 1024 / 1024:.1f} MB) "
            f"exceeds limit ({max_mb} MB)"
        )
