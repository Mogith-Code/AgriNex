FROM python:3.13-slim
WORKDIR /srv
ENV PYTHONUNBUFFERED=1
COPY requirements.txt requirements-ml.txt ./
# Build with --build-arg ML=1 when MODEL_SOURCE=trained is used.
ARG ML=0
RUN pip install --no-cache-dir -r requirements.txt \
 && if [ "$ML" = 1 ]; then apt-get update && apt-get install -y --no-install-recommends libgomp1 && pip install --no-cache-dir -r requirements-ml.txt; fi
COPY app ./app
RUN useradd --no-create-home api
USER api
CMD ["sh", "-c", "exec uvicorn app.main:create_app --factory --host 0.0.0.0 --port ${PORT:-8080}"]
