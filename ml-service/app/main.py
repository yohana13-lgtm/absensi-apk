"""
FastAPI application entry point for the Face Recognition ML service.
"""
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.routes import enroll, verify
from app.schemas.responses import HealthResponse
from app.services.face_service import face_service

# ── Logging ───────────────────────────────────────────────────
logging.basicConfig(
    level=getattr(logging, settings.LOG_LEVEL.upper(), logging.INFO),
    format="%(asctime)s | %(levelname)-8s | %(name)s | %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)


# ── Lifespan (model preloading) ──────────────────────────────
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Load the InsightFace model at startup, release at shutdown."""
    logger.info("Starting ML service — loading face recognition model...")
    face_service.initialize()
    logger.info("ML service ready")
    yield
    logger.info("ML service shutting down")


# ── FastAPI App ──────────────────────────────────────────────
app = FastAPI(
    title="Absensi ML Service",
    description=(
        "Face recognition microservice using InsightFace. "
        "Provides face embedding extraction and similarity comparison."
    ),
    version="1.0.0",
    lifespan=lifespan,
)

# ── CORS ─────────────────────────────────────────────────────
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Restrict in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Routes ───────────────────────────────────────────────────
app.include_router(enroll.router, tags=["Enrollment"])
app.include_router(verify.router, tags=["Verification"])


# ── Health Check ─────────────────────────────────────────────
@app.get("/health", response_model=HealthResponse, tags=["Health"])
async def health_check() -> HealthResponse:
    """Check if the ML service and model are operational."""
    return HealthResponse(
        status="healthy",
        model_loaded=face_service._initialized,
        model_name=settings.MODEL_NAME,
    )


# ── Run directly ─────────────────────────────────────────────
if __name__ == "__main__":
    import uvicorn

    uvicorn.run(
        "app.main:app",
        host=settings.HOST,
        port=settings.PORT,
        log_level=settings.LOG_LEVEL,
        reload=False,
    )
