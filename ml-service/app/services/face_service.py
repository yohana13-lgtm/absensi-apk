"""
Face recognition service — singleton wrapper around InsightFace.
Handles model loading, face embedding extraction, and similarity comparison.
"""
import logging
import threading
from typing import Optional

import numpy as np

from app.config import settings

logger = logging.getLogger(__name__)


class FaceService:
    """
    Thread-safe singleton for InsightFace face analysis.
    Model is loaded once and reused across requests.
    """

    _instance: Optional["FaceService"] = None
    _lock = threading.Lock()

    def __new__(cls) -> "FaceService":
        if cls._instance is None:
            with cls._lock:
                if cls._instance is None:
                    cls._instance = super().__new__(cls)
                    cls._instance._initialized = False
        return cls._instance

    def initialize(self) -> None:
        """Load the InsightFace model. Called once at startup."""
        if self._initialized:
            return

        # Import here to avoid slow import at module level
        from insightface.app import FaceAnalysis

        logger.info(
            f"Loading InsightFace model '{settings.MODEL_NAME}' "
            f"(det_size={settings.DET_SIZE})..."
        )

        self._app = FaceAnalysis(
            name=settings.MODEL_NAME,
            providers=["CPUExecutionProvider"],
        )
        self._app.prepare(
            ctx_id=0,
            det_size=(settings.DET_SIZE, settings.DET_SIZE),
        )

        self._initialized = True
        logger.info("InsightFace model loaded successfully")

    def detect_faces(self, image: np.ndarray) -> list:
        """
        Detect all faces in an image.

        Args:
            image: BGR numpy array (H, W, 3).

        Returns:
            List of InsightFace Face objects.
        """
        if not self._initialized:
            raise RuntimeError("FaceService not initialized. Call initialize() first.")

        faces = self._app.get(image)
        logger.info(f"Detected {len(faces)} face(s)")
        return faces

    def get_embedding(self, image: np.ndarray) -> dict:
        """
        Extract face embedding from a single-face image.

        Args:
            image: BGR numpy array (H, W, 3).

        Returns:
            dict with keys: embedding, face_count, quality_score, bbox

        Raises:
            ValueError: If no face or multiple faces are detected.
        """
        faces = self.detect_faces(image)
        face_count = len(faces)

        if face_count == 0:
            raise ValueError("no_face_detected")

        if face_count > settings.MAX_FACES_ALLOWED:
            raise ValueError(
                f"multiple_faces_detected: found {face_count} faces, "
                f"expected {settings.MAX_FACES_ALLOWED}"
            )

        face = faces[0]
        embedding = face.normed_embedding  # Already L2-normalized (512-dim)

        # Face quality score (det_score from detection model)
        quality_score = float(face.det_score) if hasattr(face, "det_score") else 0.0

        # Bounding box
        bbox = face.bbox.astype(int).tolist()

        return {
            "embedding": embedding.tolist(),
            "face_count": face_count,
            "quality_score": round(quality_score, 4),
            "bbox": bbox,
        }

    def compare_embeddings(
        self,
        probe_embedding: list[float],
        gallery_embeddings: list[list[float]],
    ) -> dict:
        """
        Compare a probe face embedding against a gallery of stored embeddings
        using cosine similarity.

        Args:
            probe_embedding: The new face embedding (512-dim).
            gallery_embeddings: List of stored embeddings to compare against.

        Returns:
            dict with keys: matched, best_score, best_index, all_scores
        """
        if not gallery_embeddings:
            return {
                "matched": False,
                "best_score": 0.0,
                "best_index": -1,
                "all_scores": [],
            }

        probe = np.array(probe_embedding, dtype=np.float32)
        probe = probe / (np.linalg.norm(probe) + 1e-8)  # Re-normalize for safety

        scores = []
        for stored in gallery_embeddings:
            gallery = np.array(stored, dtype=np.float32)
            gallery = gallery / (np.linalg.norm(gallery) + 1e-8)
            # Cosine similarity (dot product of normalized vectors)
            score = float(np.dot(probe, gallery))
            scores.append(round(score, 6))

        best_index = int(np.argmax(scores))
        best_score = scores[best_index]
        matched = best_score >= settings.SIMILARITY_THRESHOLD

        logger.info(
            f"Comparison: best_score={best_score:.4f}, "
            f"threshold={settings.SIMILARITY_THRESHOLD}, "
            f"matched={matched}"
        )

        return {
            "matched": matched,
            "best_score": best_score,
            "best_index": best_index,
            "all_scores": scores,
        }


# Module-level singleton access
face_service = FaceService()
