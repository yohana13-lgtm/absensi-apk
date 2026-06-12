FROM python:3.11-slim-bullseye

WORKDIR /app

# System dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender1 \
    && rm -rf /var/lib/apt/lists/*

# Upgrade pip
RUN pip install --no-cache-dir --upgrade pip

# Copy requirements
COPY requirements.txt .

# Install numpy & opencv dulu (pondasi)
RUN pip install --no-cache-dir \
    "numpy==2.2.5" \
    "opencv-python-headless==4.11.0.86"

# Install insightface terpisah dengan timeout lebih panjang
RUN pip install --no-cache-dir --timeout=300 "insightface==0.7.3"

# Install sisa dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Application code
COPY app/ ./app/

EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "1"]