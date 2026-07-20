# Dockerfile for deploying on Hugging Face Spaces (Docker SDK).
# HF Spaces requirements this follows:
#   - container must listen on port 7860
#   - container must run as a non-root user (uid 1000, conventionally "user")
#   - $HOME must be writable for that user (pip installs, HF model cache, etc.)

FROM python:3.11-slim

# System deps some wheels occasionally need to build; PyMuPDF/torch ship
# manylinux wheels so this is mostly a safety net, not strictly required.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

# --- Non-root user required by Hugging Face Spaces ---
RUN useradd -m -u 1000 user
USER user
ENV HOME=/home/user \
    PATH=/home/user/.local/bin:$PATH

WORKDIR $HOME/app

# Install Python dependencies first (better Docker layer caching on rebuilds)
COPY --chown=user requirements.txt .
RUN pip install --no-cache-dir --user -r requirements.txt

# Copy the rest of the app
COPY --chown=user . .

# Pre-download the Sentence-BERT model at BUILD time, not at container
# startup — avoids a slow/blocking first request and keeps cold starts fast.
ENV HF_HOME=$HOME/.cache/huggingface
RUN python3 -c "from sentence_transformers import SentenceTransformer; SentenceTransformer('all-MiniLM-L6-v2')"

# Data dir for the SQLite DB / uploads / reports. Spaces' filesystem is
# ephemeral (same as Render free) — this just needs to exist and be
# writable; it resets whenever the Space sleeps or rebuilds.
ENV DATA_DIR=$HOME/app/data
RUN mkdir -p $DATA_DIR/instance $DATA_DIR/uploads $DATA_DIR/reports

# Hugging Face Spaces always expects port 7860 — not configurable.
EXPOSE 7860

CMD ["gunicorn", "app:app", "--bind", "0.0.0.0:7860", "--workers", "1", "--threads", "2", "--timeout", "300"]
