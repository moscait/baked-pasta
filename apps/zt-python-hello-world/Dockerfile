FROM docker.io/library/python:3.13-slim@sha256:8ecf205d1da0963036b80808e1d91b2a92c6eb305ecf9e663b5b4934e33d0f1f

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py ./

RUN groupadd --gid 1001 app \
    && useradd --uid 1001 --gid 1001 --no-create-home --shell /sbin/nologin app \
    && chown -R 1001:1001 /app

USER 1001:1001

# No EXPOSE: the app binds directly to the OpenZiti overlay with no listening underlay port.

CMD ["python", "app.py"]
