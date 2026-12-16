FROM python:3.12-slim
WORKDIR /app
COPY install-private.sh /tmp/
RUN --mount=type=secret,id=index_token,env=INDEX_TOKEN sh /tmp/install-private.sh && rm /tmp/install-private.sh
COPY app/requirements.txt .
COPY app/wheels/ wheels/
RUN pip install --no-cache-dir --no-index --find-links wheels -r requirements.txt && rm -r wheels
COPY app/app.py .
RUN useradd --system --no-create-home --uid 10001 app
USER 10001
ENV PORT=8000
EXPOSE 8000
CMD ["gunicorn", "app:app"]
